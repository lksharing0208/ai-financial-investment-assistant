#!/usr/bin/env bash
# ==============================================================================
# ChatGPT × Gemini 双引擎「文件落盘 + 极简接力提示词」一键生成器
# 核心机制:
#   1. 将当前阶段的完整总结、源码证据或真实多仓 git diff 写入对应的标准文件:
#      .agents/handoff-packs/LATEST_<MODE>.md 及 .agents/handoff-packs/<task_id>/<stage>.md
#   2. 自动生成并输出【复制给另一模型的接力提示词】(写入 NEXT_PROMPT.md 并支持 --copy)，
#      提示词中明确要求另一模型直接读取上述文件并按对应 Skill 执行下一阶段任务。
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PY_BIN="$(command -v python3 2>/dev/null || command -v python 2>/dev/null || true)"

if [ -z "$PY_BIN" ]; then
  echo "ERROR: 未找到 python3 或 python，请先安装 Python 3。" >&2
  exit 1
fi

exec "$PY_BIN" - "$SCRIPT_DIR" "$@" <<'PYEOF'
import argparse
import datetime
import json
import os
import subprocess
import sys
from pathlib import Path

STAGE_META = {
    "explore": {
        "seq": "00",
        "current_engine": "Engine G (Gemini)",
        "next_engine": "Engine C (ChatGPT)",
        "next_cmd": "【双引擎:设计】",
        "next_skill": "req-clarify / design-outline / design-detail",
        "latest_file": "LATEST_EXPLORE.md",
        "next_file": "LATEST_DESIGN.md 与 LATEST_IMPLEMENT.md",
    },
    "design": {
        "seq": "02",
        "current_engine": "Engine C (ChatGPT)",
        "next_engine": "Engine G (Gemini)",
        "next_cmd": "【双引擎:审设计】或【双引擎:实现】",
        "next_skill": "design-review / code-implement",
        "latest_file": "LATEST_DESIGN.md",
        "next_file": "LATEST_DESIGN-REVIEW.md 或 LATEST_CODE-REVIEW.md",
    },
    "design-review": {
        "seq": "02b",
        "current_engine": "异构审查引擎 (Gemini / ChatGPT)",
        "next_engine": "Engine G (Gemini 实现) 或 Engine C (ChatGPT 修订设计)",
        "next_cmd": "【双引擎:实现】",
        "next_skill": "code-implement",
        "latest_file": "LATEST_DESIGN-REVIEW.md",
        "next_file": "LATEST_CODE-REVIEW.md",
    },
    "implement": {
        "seq": "03",
        "current_engine": "Engine C (ChatGPT 拆卡)",
        "next_engine": "Engine G (Gemini 唯一代码写者)",
        "next_cmd": "【双引擎:实现】",
        "next_skill": "code-implement",
        "latest_file": "LATEST_IMPLEMENT.md",
        "next_file": "LATEST_CODE-REVIEW.md",
    },
    "code-review": {
        "seq": "04",
        "current_engine": "Engine G (Gemini 唯一代码写者)",
        "next_engine": "Engine C (ChatGPT 独立红队代码盲审官)",
        "next_cmd": "【双引擎:审代码】",
        "next_skill": "code-review",
        "latest_file": "LATEST_CODE-REVIEW.md",
        "next_file": "LATEST_FIX.md",
    },
    "fix": {
        "seq": "05",
        "current_engine": "Engine C (ChatGPT 独立盲审官)",
        "next_engine": "Engine G (Gemini 修复与验证收口官)",
        "next_cmd": "【双引擎:收口】",
        "next_skill": "dual-engine / code-implement",
        "latest_file": "LATEST_FIX.md",
        "next_file": "LATEST_DELIVERY.md",
    },
    "delivery": {
        "seq": "06",
        "current_engine": "Engine G (Gemini)",
        "next_engine": "用户验收 / Engine C (复审)",
        "next_cmd": "【交付完成】",
        "next_skill": "dual-engine",
        "latest_file": "LATEST_DELIVERY.md",
        "next_file": "无（已闭环）",
    },
}


def run_cmd(cmd, cwd=None):
    try:
        res = subprocess.run(
            cmd,
            cwd=cwd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
        )
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except Exception as e:
        return 1, "", str(e)


def find_workspace_root(script_dir: Path) -> Path:
    candidates = [
        script_dir.parent.parent,
        script_dir.parent.parent.parent,
        Path.cwd(),
    ]
    for c in candidates:
        if (c / "ai-finance-backend").is_dir() or (c / "mcp-server-finance-data").is_dir():
            return c
        if (c / "ai-finance-investment-assistant").is_dir():
            return c / "ai-finance-investment-assistant"
    return Path.cwd()


def discover_repos(ws_root: Path, repo_filter=None):
    default_repos = [
        "mcp-server-finance-data",
        "ai-finance-backend",
        "ai-finance-frontend",
        "specs",
    ]
    found = []
    names = [r.strip() for r in repo_filter.split(",") if r.strip()] if repo_filter else default_repos

    for name in names:
        p = ws_root / name
        if p.is_dir() and (p / ".git").exists():
            found.append((name, p))

    if not found and (ws_root / ".git").exists():
        found.append((ws_root.name, ws_root))

    if not found:
        for child in sorted(ws_root.iterdir()):
            if child.is_dir() and (child / ".git").exists():
                found.append((child.name, child))
    return found


def get_repo_baseline(repo_name: str, repo_path: Path):
    _, branch, _ = run_cmd(["git", "rev-parse", "--abbrev-ref", "HEAD"], cwd=repo_path)
    _, head_sha, _ = run_cmd(["git", "rev-parse", "--short", "HEAD"], cwd=repo_path)
    _, main_sha, _ = run_cmd(["git", "rev-parse", "--short", "origin/main"], cwd=repo_path)
    if not main_sha:
        _, main_sha, _ = run_cmd(["git", "rev-parse", "--short", "main"], cwd=repo_path)
    _, status_out, _ = run_cmd(["git", "status", "-s"], cwd=repo_path)
    changed_count = len([ln for ln in status_out.splitlines() if ln.strip()])
    return {
        "repo": repo_name,
        "path": str(repo_path),
        "branch": branch or "UNKNOWN",
        "head_sha": head_sha or "UNKNOWN",
        "main_sha": main_sha or head_sha or "UNKNOWN",
        "dirty_files": changed_count,
        "status_short": status_out,
    }


def format_baselines_table(baselines):
    if not baselines:
        return "_未检测到 Git 仓库基线_"
    lines = [
        "| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |",
        "|---|---|---|---|---|",
    ]
    for b in baselines:
        lines.append(
            f"| `{b['repo']}` | `{b['branch']}` | `{b['head_sha']}` | `{b['main_sha']}` | {b['dirty_files']} |"
        )
    return "\n".join(lines)


def read_text_safe(path: Path, max_chars=25000) -> str:
    if not path or not path.exists() or not path.is_file():
        return ""
    text = path.read_text(encoding="utf-8", errors="replace")
    if len(text) > max_chars:
        return text[:max_chars] + f"\n\n... [已截断，原文件共 {len(text)} 字符，完整路径: {path}]"
    return text


def resolve_user_path(raw_path: str, ws_root: Path, script_dir: Path) -> Path:
    p = Path(raw_path)
    if p.is_absolute() and p.exists():
        return p
    for base in [Path.cwd(), ws_root, ws_root.parent, script_dir]:
        cand = base / raw_path
        if cand.exists():
            return cand
    return Path(raw_path)


def read_file_snippets(files_arg: str, ws_root: Path, script_dir: Path, max_lines=120) -> str:
    if not files_arg:
        return "_未指定额外源码文件快照（可在命令中通过 `--files path1:start-end,path2` 附加）_"
    out = []
    for raw in [f.strip() for f in files_arg.split(",") if f.strip()]:
        line_range = None
        path_part = raw
        if ":" in raw and not raw.endswith(":"):
            parts = raw.rsplit(":", 1)
            if parts[1].replace("-", "").replace("L", "").isdigit():
                path_part, line_range = parts[0], parts[1].replace("L", "")
        p = resolve_user_path(path_part, ws_root, script_dir)
        if not p.exists() or not p.is_file():
            out.append(f"### 文件: `{raw}`\n> 状态: `UNKNOWN`（本地未找到该文件，请核实路径）\n")
            continue
        lines = p.read_text(encoding="utf-8", errors="replace").splitlines()
        start_idx, end_idx = 1, min(len(lines), max_lines)
        if line_range:
            if "-" in line_range:
                s, e = line_range.split("-", 1)
                start_idx = max(1, int(s))
                end_idx = min(len(lines), int(e))
            else:
                start_idx = max(1, int(line_range))
                end_idx = min(len(lines), start_idx + max_lines - 1)
        snippet = "\n".join(
            f"{idx}: {lines[idx - 1]}" for idx in range(start_idx, end_idx + 1)
        )
        rel = os.path.relpath(p, ws_root) if str(p).startswith(str(ws_root)) else str(p)
        out.append(
            f"### 文件证据: `{rel}` (L{start_idx}-L{end_idx} / 共 {len(lines)} 行)\n```text\n{snippet}\n```\n"
        )
    return "\n".join(out)


def load_project_redlines(script_dir: Path, project_id: str) -> str:
    adapter_dir = script_dir / "project-adapters" / project_id
    if not (adapter_dir / "project-rules.md").exists() and not (adapter_dir / "README.md").exists():
        return "遵循 `.agents/shared-references/core-principles.md` 通用跨项目研发硬约束。"
    return (
        "- **职责边界**：`ai-finance-frontend` 只负责展示交互；`ai-finance-backend` 负责用户/工作空间/账户/持仓/交易风控与统一入口；`mcp-server-finance-data` 只负责行情、指标、市场状态与确定性研究数据。\n"
        "- **鉴权与网络隔离**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`，严禁直连 MCP 或泄露 MCP 内部密钥；Backend 服务端使用双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST。\n"
        "- **数据确定性与时点**：行情/指标/策略必带交易日、截止时间、来源、质量状态与规则版本；缺失或过期数据必须 fail-closed（如 `insufficient_data`），严禁静默填零或伪造结论。\n"
        "- **归属校验与风控**：用户/工作空间/账户/持仓归属必须由服务端上下文校验，严禁信任客户端传入的 `user_id`/`workspace_id`；不自动下单，不降低硬风控门禁。\n"
        "- **实施顺序**：跨仓改动按 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序推进。"
    )


def collect_git_diffs(repos, base_ref=None, max_diff_chars=35000):
    sections = []
    total_changed_files = 0
    for name, path in repos:
        _, status_s, _ = run_cmd(["git", "status", "-s"], cwd=path)
        if base_ref:
            diff_cmd = ["git", "diff", base_ref, "--", ".", ":(exclude)*.lock", ":(exclude)package-lock.json", ":(exclude)pnpm-lock.yaml"]
            stat_cmd = ["git", "diff", "--stat", base_ref]
        else:
            diff_cmd = ["git", "diff", "HEAD", "--", ".", ":(exclude)*.lock", ":(exclude)package-lock.json", ":(exclude)pnpm-lock.yaml"]
            stat_cmd = ["git", "diff", "--stat", "HEAD"]

        _, stat_out, _ = run_cmd(stat_cmd, cwd=path)
        _, diff_out, _ = run_cmd(diff_cmd, cwd=path)

        note = "工作区当前未提交改动 (vs HEAD)" if not base_ref else f"对比基线 ({base_ref})"
        if not diff_out and not status_s and not base_ref:
            _, last_stat, _ = run_cmd(["git", "show", "--stat", "--oneline", "-1", "HEAD"], cwd=path)
            sections.append(
                f"### 仓库 `{name}`\n- 当前无未提交改动。最近一次提交：\n```text\n{last_stat}\n```\n*(如需审查最近一次已提交 Commit，请附加 `--base HEAD~1`)*\n"
            )
            continue

        changed_lines = [ln for ln in status_s.splitlines() if ln.strip()]
        total_changed_files += max(len(changed_lines), 1 if diff_out else 0)

        if len(diff_out) > max_diff_chars:
            diff_out = (
                diff_out[:max_diff_chars]
                + f"\n\n... [Diff 已截断，原 diff 共 {len(diff_out)} 字符；可按模块通过 --repo {name} 单独导出]"
            )

        sections.append(
            f"### 仓库 `{name}` ({note})\n"
            f"#### `git status -s`\n```text\n{status_s or '(无未跟踪/未提交状态)'}\n```\n"
            f"#### `git diff --stat`\n```text\n{stat_out or '(无 diff stat)'}\n```\n"
            f"#### `git diff`\n```diff\n{diff_out or '(无 tracked 文件 diff，请检查是否有新建 untracked 文件)'}\n```\n"
        )
    return total_changed_files, "\n".join(sections)


def copy_to_clipboard(text: str) -> bool:
    for cmd in [["pbcopy"], ["clip.exe"], ["xclip", "-selection", "clipboard"], ["xsel", "--clipboard", "--input"]]:
        try:
            p = subprocess.Popen(cmd, stdin=subprocess.PIPE, text=True, encoding="utf-8")
            p.communicate(input=text, timeout=5)
            if p.returncode == 0:
                return True
        except Exception:
            continue
    return False


def build_relay_prompt(args, latest_rel: str, task_archive_rel: str, state_rel: str) -> str:
    mode = args.mode
    task_id = args.task
    module = args.module
    goal = args.goal or "按阶段文件内容执行下一阶段任务"

    if args.engine:
        meta = STAGE_META[mode]
        return (f"{meta['next_cmd']} {task_id} · {meta['next_engine']}\n"
                f"读取 {task_archive_rel} 和 {state_rel}，核对任务号、当前阶段与真实源码。"
                f"按 {meta['next_skill']} 执行，输出 {meta['next_file']}。"
                "设计审查通过再实现，需要修订则交回执行引擎；代码作者不得自评独立审查通过。")
    if mode == "explore":
        return f"""【双引擎:设计】
任务标识：{task_id}
目标模块：{module}
请你作为 Engine C（ChatGPT 架构与设计规划师），直接读取以下文件：
1. 本阶段工程勘探总结文件：`{latest_rel}`（归档副本：`{task_archive_rel}`）
2. 任务状态与规范文件：`{state_rel}`、`.agents/DUAL_ENGINE.md`、`.agents/project-adapters/{args.project}/project-rules.md`

请根据上述文件内容按照以下提示词执行：
1. 严格基于 `{latest_rel}` 中的 CONFIRMED 真实源码证据（严禁臆造未出现的包路径、类名、字段或依赖），加载 `req-clarify`、`design-outline`、`design-detail` Skills 完成需求澄清与概要/详细设计（任务目标：{goal}）。
2. 执行完成后，将完整设计方案总结写入 `.agents/handoff-packs/LATEST_DESIGN.md`，并将拆分好的五段式低 Token 实现任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`。
3. 最后在回复末尾输出一段接力提示词，让 Gemini (Engine G) 直接读取 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 执行【双引擎:审设计】或【双引擎:实现】。"""

    if mode in ("design", "implement"):
        return f"""【双引擎:实现】
任务标识：{task_id}
目标模块：{module}
请你作为 Engine G（Gemini 唯一代码写者），直接读取以下文件：
1. 实现任务卡与设计总结文件：`{latest_rel}`（及 `.agents/handoff-packs/LATEST_DESIGN.md`）
2. 任务状态与规范文件：`{state_rel}`、`.agents/DUAL_ENGINE.md`

请根据上述文件内容按照以下提示词执行：
1. 先对照本地工作区真实源码核验文件中的路径、方法签名与边界（若需先做异构设计审查，请按 `design-review` 写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`）。
2. 核验无误后，加载 `code-implement` Skill，作为唯一代码写者在授权文件范围内完成最小化代码实现（任务目标：{goal}；跨仓按 mcp -> backend -> front -> specs 顺序）。
3. 代码实现完成后，严禁自评 PASS；必须运行 `./.agents/gen-handoff-pack.sh code-review --task "{task_id}" --module "{module}" --goal "{goal}" --copy`，将实现总结与多仓真实 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`。
4. 最后在回复末尾输出一段接力提示词，让 ChatGPT (Engine C) 直接读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 执行【双引擎:审代码】独立盲审。"""

    if mode == "design-review":
        return f"""【双引擎:审设计】
任务标识：{task_id}
目标模块：{module}
请你作为异构设计审查官，直接读取以下文件：
1. 待审设计文件：`{latest_rel}`（归档副本：`{task_archive_rel}`）
2. 质量审查标准：`.agents/QUALITY_REVIEW.md`、`.agents/project-adapters/{args.project}/project-rules.md`

请根据上述文件内容按照以下提示词执行：
1. 加载 `design-review` Skill，对照本地真实源码、调用链、迁移脚本与项目红线，审查该设计是否存在职责越界、路径/签名冲突、权限/事务/幂等/缺失值 fail-closed 遗漏。
2. 执行完成后，将审查结论（PASS/REVISE/WAITING_HUMAN）与分级 Findings 总结写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`。
3. 最后在回复末尾输出一段接力提示词：若为 PASS，让 Gemini 读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 执行【双引擎:实现】；若为 REVISE，让 ChatGPT 读取 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` 修订设计。"""

    if mode == "code-review":
        return f"""【双引擎:审代码】
任务标识：{task_id}
目标模块：{module}
请你作为 Engine C（ChatGPT 独立红队代码盲审官），直接读取以下文件：
1. 代码实现总结与多仓真实 git diff 文件：`{latest_rel}`（归档副本：`{task_archive_rel}`）
2. 设计与任务卡基准：`.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`
3. 生产级质量审查标准：`.agents/QUALITY_REVIEW.md`、`.agents/project-adapters/{args.project}/project-rules.md`

请根据上述文件内容按照以下提示词执行：
1. 加载 `code-review` Skill，以零偏见视角对 `{latest_rel}` 中的真实 `git diff` 执行独立静态盲审（严禁替实现者辩护，严禁直接修改业务源码），重点核查：业务逻辑正确性、三仓职责边界、服务端身份与双凭证鉴权、缺失数据 fail-closed、事务/幂等/并发、API 与迁移兼容性。
2. 按 `[Blocker/P0 | Major/P1 | Minor/P2 | Info/P3]` 输出带精确文件与行号证据的 Findings，并将完整审查报告与最小修复指令单写入 `.agents/handoff-packs/LATEST_FIX.md`。
3. 最后在回复末尾输出一段接力提示词，让 Gemini (Engine G) 直接读取 `.agents/handoff-packs/LATEST_FIX.md` 执行【双引擎:收口】完成问题修复、测试验证与三仓文档同步。"""

    if mode == "fix":
        return f"""【双引擎:收口】
任务标识：{task_id}
目标模块：{module}
请你作为 Engine G（Gemini 唯一代码写者与交付收口官），直接读取以下文件：
1. 独立代码盲审报告与修复指令文件：`{latest_rel}`（归档副本：`{task_archive_rel}`）
2. 任务状态文件：`{state_rel}`

请根据上述文件内容按照以下提示词执行：
1. 逐条定位并修复 `{latest_rel}` 中列出的所有 Blocker (P0)、Major (P1) 及应修 Minor (P2) 问题（若认为某条 Finding 与本地源码事实不符，必须贴出精确路径与行号证据说明原因）。
2. 按目标子仓库 `AGENTS.md` 执行相关测试/类型检查/构建（如实记录命令、退出码与结果；未执行的必须明确标注“未执行”）。
3. 按三仓库影响矩阵检查并同步受影响仓库文档（`mcp-server-finance-data` / `ai-finance-backend` / `ai-finance-frontend` / `specs`）。
4. 将逐条修复对照表、验证证据与最终交付总结写入 `.agents/handoff-packs/LATEST_DELIVERY.md`。若本次修复改动较大需复审，请重新运行 `./.agents/gen-handoff-pack.sh code-review --task "{task_id}" --copy` 更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出提示词让 ChatGPT 复审。"""

    return f"""【双引擎:交付确认】
任务标识：{task_id}
最终交付总结已写入 `{latest_rel}`（归档副本：`{task_archive_rel}`），请直接读取该文件核对变更清单、评审闭环记录、验证结果与文档同步状态。"""


def update_task_state(packs_dir: Path, args, baselines, pack_path: Path, latest_path: Path, relay_prompt: str):
    state_file = packs_dir / f"{args.task}-state.json"
    now_str = datetime.datetime.now().strftime("%Y-%m-%dT%H:%M:%S")
    meta = STAGE_META.get(args.mode, {})
    state = {
        "task_id": args.task,
        "project": args.project,
        "module": args.module,
        "goal": args.goal,
        "current_stage": args.mode,
        "current_engine": meta.get("current_engine", ""),
        "next_engine": meta.get("next_engine", ""),
        "updated_at": now_str,
        "latest_stage_file": str(latest_path),
        "archive_stage_file": str(pack_path),
        "next_relay_prompt": relay_prompt,
        "repo_baselines": {b["repo"]: b["head_sha"] for b in baselines},
        "history": [],
    }
    if state_file.exists():
        try:
            old = json.loads(state_file.read_text(encoding="utf-8"))
            state["history"] = old.get("history", [])
            if not args.goal and old.get("goal"):
                state["goal"] = old["goal"]
        except Exception:
            pass
    if args.engine:
        state["execution_engine"] = args.engine
        state["review_engine"] = "gemini" if args.engine == "gpt" else "gpt"
    state["history"].append(
        {
            "timestamp": now_str,
            "mode": args.mode,
            "latest_file": latest_path.name,
            "archive_file": str(pack_path.relative_to(packs_dir)),
        }
    )
    state_file.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return state_file


def build_explore_pack(args, ws_root: Path, script_dir: Path, baselines, now_str: str) -> str:
    redlines = load_project_redlines(script_dir, args.project)
    snippets = read_file_snippets(args.files, ws_root, script_dir)
    notes_p = resolve_user_path(args.notes, ws_root, script_dir) if args.notes else None
    notes_text = read_text_safe(notes_p) if notes_p and notes_p.exists() and notes_p.is_file() else (args.notes or "无额外备注")

    return f"""# [Stage 0 工程勘探总结文件] EXPLORE_PACK (`LATEST_EXPLORE.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine G (Gemini 本地勘探)"}`
> **读取引擎**：`{STAGE_META[args.mode]["next_engine"] if args.engine else "Engine C (ChatGPT 需求澄清与方案设计)"}`
> **生成时间**：`{now_str}`

---

## 1. 任务元信息（目标与验收基准）

- **任务标识 (`task_id`)**：`{args.task}`
- **目标项目 (`project`)**：`{args.project}`
- **目标模块 (`module`)**：`{args.module}`
- **任务目标 (`goal`)**：{args.goal or '待补充具体业务目标'}
- **初步验收标准 (`acceptance`)**：{args.acceptance or '待在澄清/设计阶段明确可判定的验收条件'}
- **附加约束 (`constraints`)**：{args.constraints or '遵循下方项目核心红线与现有架构分层'}

---

## 2. 本地多仓真实基线（`CONFIRMED` 事实）

{format_baselines_table(baselines)}

---

## 3. 项目架构与核心红线（不可违背约束）

{redlines}

---

## 4. 本地真实源码与入口勘探证据

{snippets}

### 勘探总结与补充说明
{notes_text}
"""


def build_design_pack(args, ws_root: Path, script_dir: Path, baselines, now_str: str) -> str:
    redlines = load_project_redlines(script_dir, args.project)
    design_p = resolve_user_path(args.design, ws_root, script_dir) if args.design else None
    design_text = read_text_safe(design_p) if design_p and design_p.exists() and design_p.is_file() else (args.notes or "_请将详细设计内容写入本文件_")
    return f"""# [Stage 2 概要与详细设计总结文件] DESIGN_PACK (`LATEST_DESIGN.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine C (ChatGPT 架构与详设)"}`
> **读取引擎**：`{STAGE_META[args.mode]["next_engine"] if args.engine else "Engine G (Gemini 异构审设计 / 唯一代码写者)"}`
> **生成时间**：`{now_str}`

---

## 1. 任务与基线元信息

- **任务标识 (`task_id`)**：`{args.task}`
- **目标项目 (`project`)**：`{args.project}`
- **目标模块 (`module`)**：`{args.module}`
- **设计目标 (`goal`)**：{args.goal or '完成概要与详细设计'}

{format_baselines_table(baselines)}

---

## 2. 项目核心红线

{redlines}

---

## 3. 详细设计正文

{design_text}
"""


def build_design_review_pack(args, ws_root: Path, script_dir: Path, baselines, now_str: str) -> str:
    redlines = load_project_redlines(script_dir, args.project)
    design_path = resolve_user_path(args.design, ws_root, script_dir) if args.design else (script_dir / "handoff-packs" / "LATEST_DESIGN.md")
    design_content = read_text_safe(design_path, max_chars=25000) if design_path and design_path.exists() else (args.notes or "_未提供设计文档，请通过 `--design` 指定或先写入 `LATEST_DESIGN.md`_")
    snippets = read_file_snippets(args.files, ws_root, script_dir)

    return f"""# [Stage 3 异构设计审查文件] DESIGN_REVIEW_PACK (`LATEST_DESIGN-REVIEW.md`)

> **生成时间**：`{now_str}`
> **任务标识 (`task_id`)**：`{args.task}` | **模块**：`{args.module}`

---

## 1. 本地多仓基线与核心红线

{format_baselines_table(baselines)}

### 项目核心红线
{redlines}

---

## 2. 待审查设计 / 审查总结内容

{design_content}

---

## 3. 关联源码证据对照

{snippets}
"""


def build_implement_pack(args, ws_root: Path, script_dir: Path, baselines, now_str: str) -> str:
    redlines = load_project_redlines(script_dir, args.project)
    design_ref = args.design or ".agents/handoff-packs/LATEST_DESIGN.md"
    files_ref = args.files or "按模块地图与真实入口核验后最小化修改"

    return f"""# [Stage 2/4 低 Token 实现任务卡文件] IMPLEMENT_PACK (`LATEST_IMPLEMENT.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine C (ChatGPT 规划拆卡)"}`
> **读取引擎**：`{STAGE_META[args.mode]["next_engine"] if args.engine else "Engine G (Gemini 唯一代码写者)"}`
> **生成时间**：`{now_str}`

---

## 1. 五段式低 Token 任务卡（执行契约）

```text
任务：{args.goal or '按已确认详细设计完成目标模块最小化代码修改'}
参考：
- 设计依据：{design_ref}
- 目标模块：{args.module}
- 关联文件线索：{files_ref}
新增事实：{args.notes or '无'}
约束：{args.constraints or '严守单写者与最小化修改原则；遵循项目四层/三仓边界、服务端鉴权与缺失值 fail-closed；不覆盖工作区无关改动'}
验收：{args.acceptance or '满足详设全部契约与边界条件；无硬编码密钥；完成后将总结与真实 git diff 写入 LATEST_CODE-REVIEW.md'}
输出：状态 / 修改文件清单 / 设计符合性与差异 / 调用链影响 / 盲审文件路径与接力提示词
```

---

## 2. 当前工作区基线与核心红线

{format_baselines_table(baselines)}

{redlines}
"""


def build_code_review_pack(args, ws_root: Path, script_dir: Path, repos, baselines, now_str: str) -> str:
    redlines = load_project_redlines(script_dir, args.project)
    changed_count, diffs_md = collect_git_diffs(repos, base_ref=args.base)
    snippets = read_file_snippets(args.files, ws_root, script_dir) if args.files else "_如需补充未修改的上下游调用方源码，可通过 `--files path1,path2` 附加_"
    notes_p = resolve_user_path(args.notes, ws_root, script_dir) if args.notes else None
    notes_text = read_text_safe(notes_p) if notes_p and notes_p.exists() and notes_p.is_file() else (args.notes or "已完成代码修改，请对下方真实 git diff 进行独立红队盲审。")

    return f"""# [Stage 4 代码实现总结与独立盲审文件] CODE_REVIEW_PACK (`LATEST_CODE-REVIEW.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine G (Gemini 代码实现方)"}`
> **读取引擎**：`{STAGE_META[args.mode]["next_engine"] if args.engine else "Engine C (ChatGPT 独立红队代码盲审官)"}`
> **生成时间**：`{now_str}`
> **检测到变更文件数**：`{changed_count}`

---

## 1. 任务目标与实现总结（审查基准）

- **任务标识 (`task_id`)**：`{args.task}`
- **目标项目 (`project`)**：`{args.project}`
- **涉及模块 (`module`)**：`{args.module}`
- **本次改动目标 (`goal`)**：{args.goal or '审查下方 git diff 的业务正确性、安全性、数据一致性与契约兼容性'}
- **设计参考 (`design`)**：`{args.design or '.agents/handoff-packs/LATEST_DESIGN.md'}`
- **验收标准 (`acceptance`)**：{args.acceptance or '无 Blocker/Major (P0/P1) 缺陷；边界条件、异常路径、权限隔离与三仓契约完全对齐'}

### 实现方总结说明
{notes_text}

---

## 2. 多仓 Git 基线状态

{format_baselines_table(baselines)}

---

## 3. 项目专属审查红线（必查项）

{redlines}

---

## 4. 真实代码变更 (`git status` & `git diff`)

{diffs_md}

---

## 5. 关联上下游调用链补充证据

{snippets}
"""


def build_fix_pack(args, ws_root: Path, script_dir: Path, repos, baselines, now_str: str) -> str:
    review_path = resolve_user_path(args.review, ws_root, script_dir) if args.review else None
    review_content = read_text_safe(review_path, max_chars=25000) if review_path and review_path.exists() else (args.notes or "_请将独立审查引擎的代码盲审 Findings 写入本文件_")

    return f"""# [Stage 5 独立代码盲审报告与修复指令文件] FIX_VERIFY_PACK (`LATEST_FIX.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine C (ChatGPT 独立代码盲审官)"}`
> **读取引擎**：`{STAGE_META[args.mode]["next_engine"] if args.engine else "Engine G (Gemini 修复、验证与文档同步收口官)"}`
> **生成时间**：`{now_str}`

---

## 1. 任务与基线信息

- **任务标识 (`task_id`)**：`{args.task}`
- **目标项目 (`project`)**：`{args.project}`
- **目标模块 (`module`)**：`{args.module}`
- **收口目标 (`goal`)**：{args.goal or '闭环修复独立代码评审发现的所有 Blocker/Major (P0-P2) 问题，完成验证与三仓文档同步'}

{format_baselines_table(baselines)}

---

## 2. 独立代码盲审 Findings 与修复清单

{review_content}
"""


def build_delivery_pack(args, ws_root: Path, script_dir: Path, repos, baselines, now_str: str) -> str:
    notes_p = resolve_user_path(args.notes, ws_root, script_dir) if args.notes else None
    notes_text = read_text_safe(notes_p) if notes_p and notes_p.exists() and notes_p.is_file() else (args.notes or "已完成所有评审问题修复、验证记录与三仓文档同步。")
    return f"""# [Stage 6 最终生产交付总结文件] DELIVERY_PACK (`LATEST_DELIVERY.md`)

> **写入引擎**：`{STAGE_META[args.mode]["current_engine"] if args.engine else "Engine G (Gemini)"}`
> **生成时间**：`{now_str}`
> **任务标识 (`task_id`)**：`{args.task}` | **模块**：`{args.module}`

---

## 1. 交付基线状态

{format_baselines_table(baselines)}

---

## 2. 交付总结、评审闭环与验证记录

{notes_text}
"""


def main():
    script_dir = Path(sys.argv[1]).resolve()
    raw_args = sys.argv[2:]

    parser = argparse.ArgumentParser(
        prog="gen-handoff-pack.sh",
        description="双引擎阶段总结落盘 + 下一模型读取执行提示词生成器",
    )
    parser.add_argument(
        "mode",
        choices=["explore", "design", "design-review", "implement", "code-review", "fix", "delivery", "status"],
        help="阶段模式: explore(勘探落盘) | design(设计落盘) | design-review(审设计落盘) | implement(任务卡落盘) | code-review(实现+diff落盘) | fix(盲审结论落盘) | delivery(收口交付落盘) | status(查看状态)",
    )
    parser.add_argument("--task", default="TASK-DEFAULT", help="任务标识 (例如 TASK-20261123-01)")
    parser.add_argument("--engine", choices=("gpt", "gemini"), type=str.lower, help="任务执行引擎；省略时恢复同任务选择或使用默认分工")
    parser.add_argument("--project", default="ai-finance-investment-assistant", help="项目 ID")
    parser.add_argument("--module", default="all", help="目标模块或仓库名 (逗号分隔)")
    parser.add_argument("--repo", default="", help="指定扫描 Git 的仓库名 (逗号分隔，默认自动扫描四仓)")
    parser.add_argument("--goal", default="", help="一句话任务目标")
    parser.add_argument("--design", default="", help="设计文档路径")
    parser.add_argument("--review", default="", help="评审结论文件路径 (用于 fix 模式)")
    parser.add_argument("--files", default="", help="附加到文件中的真实源码证据路径 (支持 path:start-end，逗号分隔)")
    parser.add_argument("--constraints", default="", help="附加硬约束")
    parser.add_argument("--acceptance", default="", help="可判定的验收标准")
    parser.add_argument("--notes", default="", help="本阶段总结说明文本或文件路径")
    parser.add_argument("--base", default="", help="code-review 模式下的 git diff 基准 (默认对比 HEAD 工作区，可传 HEAD~1 或 origin/main)")
    parser.add_argument("--out", default="", help="自定义额外输出文件路径")
    parser.add_argument("--copy", action="store_true", help="将【发给另一模型的简短接力提示词】自动复制到系统剪贴板")
    parser.add_argument("--copy-full", action="store_true", help="将【完整落盘文件内容】复制到系统剪贴板 (适用于纯网页无本地文件读取权限场景)")
    parser.add_argument("--stdout", action="store_true", help="将完整落盘文件内容也打印到标准输出")

    args = parser.parse_args(raw_args)
    ws_root = find_workspace_root(script_dir)
    packs_dir = script_dir / "handoff-packs"
    packs_dir.mkdir(parents=True, exist_ok=True)

    state_path = packs_dir / f"{args.task}-state.json"
    if not args.engine and state_path.is_file():
        args.engine = json.loads(state_path.read_text(encoding="utf-8")).get("execution_engine")
    if args.engine and args.mode in STAGE_META:
        writer, reviewer = ("GPT", "Gemini") if args.engine == "gpt" else ("Gemini", "GPT")
        stage = STAGE_META[args.mode]
        stage["current_engine"] = reviewer if args.mode in ("design-review", "fix") else writer
        stage["next_engine"] = reviewer if args.mode in ("design", "code-review") else writer
        if args.mode == "design":
            stage.update(next_cmd="【双引擎:审设计】", next_skill="design-review", next_file="LATEST_DESIGN-REVIEW.md")
        if args.mode == "delivery":
            stage["next_engine"] = f"用户验收 / {reviewer}（必要时复审）"

    repos = discover_repos(ws_root, args.repo if args.repo else None)
    baselines = [get_repo_baseline(name, path) for name, path in repos]
    now_str = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    if args.mode == "status":
        print(f"=== 双引擎研发底座状态 (Workspace: {ws_root}) ===")
        print(format_baselines_table(baselines))
        print("\n=== 当前固定阶段文件 (handoff-packs/LATEST_*.md) ===")
        for p in sorted(packs_dir.glob("LATEST*.md")):
            mtime = datetime.datetime.fromtimestamp(p.stat().st_mtime).strftime("%Y-%m-%d %H:%M:%S")
            print(f"  - .agents/handoff-packs/{p.name} ({p.stat().st_size} bytes, 更新于 {mtime})")
        next_prompt_p = packs_dir / "NEXT_PROMPT.md"
        if next_prompt_p.exists():
            print("\n=== 最近一次生成的【下一模型接力提示词】(.agents/handoff-packs/NEXT_PROMPT.md) ===")
            print(next_prompt_p.read_text(encoding="utf-8"))
        return

    if args.mode == "explore":
        md = build_explore_pack(args, ws_root, script_dir, baselines, now_str)
    elif args.mode == "design":
        md = build_design_pack(args, ws_root, script_dir, baselines, now_str)
    elif args.mode == "design-review":
        md = build_design_review_pack(args, ws_root, script_dir, baselines, now_str)
    elif args.mode == "implement":
        md = build_implement_pack(args, ws_root, script_dir, baselines, now_str)
    elif args.mode == "code-review":
        md = build_code_review_pack(args, ws_root, script_dir, repos, baselines, now_str)
    elif args.mode == "fix":
        md = build_fix_pack(args, ws_root, script_dir, repos, baselines, now_str)
    elif args.mode == "delivery":
        md = build_delivery_pack(args, ws_root, script_dir, repos, baselines, now_str)
    else:
        raise ValueError(f"Unsupported mode: {args.mode}")

    safe_task = "".join(c if c.isalnum() or c in "-_" else "_" for c in args.task)
    task_dir = packs_dir / safe_task
    task_dir.mkdir(parents=True, exist_ok=True)

    meta = STAGE_META[args.mode]
    seq = meta["seq"]
    archive_path = task_dir / f"{seq}-{args.mode}.md"
    archive_path.write_text(md, encoding="utf-8")

    if args.out:
        custom_out = Path(args.out).resolve()
        custom_out.parent.mkdir(parents=True, exist_ok=True)
        custom_out.write_text(md, encoding="utf-8")

    latest_mode_path = packs_dir / meta["latest_file"]
    latest_path = packs_dir / "LATEST.md"
    latest_mode_path.write_text(md, encoding="utf-8")
    latest_path.write_text(md, encoding="utf-8")

    latest_rel = f".agents/handoff-packs/{latest_mode_path.name}"
    task_archive_rel = f".agents/handoff-packs/{safe_task}/{archive_path.name}"
    state_rel = f".agents/handoff-packs/{safe_task}-state.json"

    relay_prompt = build_relay_prompt(args, latest_rel, task_archive_rel, state_rel)
    next_prompt_path = packs_dir / "NEXT_PROMPT.md"
    next_prompt_path.write_text(relay_prompt + "\n", encoding="utf-8")

    state_file = update_task_state(packs_dir, args, baselines, archive_path, latest_mode_path, relay_prompt)

    copied_msg = "未请求复制 (可加 --copy 自动复制接力提示词)"
    if args.copy_full:
        ok = copy_to_clipboard(md)
        copied_msg = "已复制【完整落盘文件内容】到剪贴板" if ok else "剪贴板复制失败"
    elif args.copy:
        ok = copy_to_clipboard(relay_prompt)
        copied_msg = "已自动复制【下方接力提示词】到剪贴板 (直接去另一模型 Cmd+V 即可)" if ok else "剪贴板复制失败"

    if args.stdout:
        print(md)
        print("\n" + "=" * 68 + "\n")

    print("================================================================")
    print(f"[1. 本阶段总结已写入文件] 模式: {args.mode.upper()} | 任务: {args.task}")
    print(f"  - 固定读取路径: {latest_rel}")
    print(f"  - 任务归档路径: {task_archive_rel}")
    print(f"  - 状态机文件  : {state_rel}")
    print(f"  - 剪贴板状态  : {copied_msg}")
    print("================================================================")
    print(f"[2. 请将以下提示词复制给 {meta['next_engine']}] (已同步保存在 .agents/handoff-packs/NEXT_PROMPT.md):\n")
    print("```markdown")
    print(relay_prompt)
    print("```")


if __name__ == "__main__":
    main()
PYEOF
