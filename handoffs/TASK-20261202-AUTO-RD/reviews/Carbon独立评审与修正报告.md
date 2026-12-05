# AI 自动化研发流程（Track B）Carbon 独立评审与修正报告

- **任务 ID**：`TASK-20261202-AUTO-RD`
- **需求基准**：`ai-software-workbench/docs/AI自动化研发流程需求文档.md`、`docs/多模型路由与成本控制规范.md`、`docs/Codex-AGY 双终端全流程自动化研发演进方案.md`
- **被审产物**：GPT（`gpt-6.2-astra`）提交的 23 文件补丁（原 SHA-256：`c447e4bb4d68873c55dfc4a1774a24a7c3b6b231d907d679dd3cca1c618facdd`）及其实测日志 `artifacts/live/`
- **独立评审与修正模型**：Antigravity CLI · `Gemini 4 Carbon`（真实会话日志标识：`gemini-4-carbon-medium`）
- **原交付初审结论**：**REVISE**（检出 **4 项 P0、6 项 P1**；原同源模型 `gpt-6.1-sol` 复审漏检了跨客户端 CLI 行为、Orchestrator 组合身份、成本超标与 Track A 兼容安全缺陷）

---

## 一、 Carbon 独立审查发现清单（P0–P1）

### P0 阻断级缺陷（必须修复方可交付）

#### AW-01（P0）：`cli_bridge.py` 模型解析与身份取证在 `Orchestrator`、子代理与档位覆盖场景下必然崩溃
- **位置**：`runtime/tools/cli_bridge.py`（`models()`、`attestation()`、`invoke()`）
- **证据**：
  1. `models()` 硬编码精确后缀匹配 `("Orchestrator", "Orchestrator (Carbon)")` 等 4 个固定描述字符串；一旦 CLI 描述格式微调或按《多模型路由与成本控制规范》将 `Orchestrator` 作为 `Neon + Hydrogen` 组合策略使用，立即报 `missing or ambiguous AGY profile` 阻断。
  2. `attestation()` 强制要求 `len(set(evidence)) == 1`，而 `Orchestrator` 编排或子代理运行会在 `transcript.jsonl` 中留下多个模型记录；且 `invoke()` 强制断言 `actual == model` 与 `observed_effort == effort`，当请求基础模型名叠加 `--effort`（如 `gemini-4-carbon` + `--effort high` 实际落盘 `gemini-4-carbon-high`）或 `Orchestrator` slug 不带 `-high` 后缀时直接误判阻断。
- **修复方案**：支持弹性解析 `agy models`（含 `Orchestrator` 到 `Neon` 的受控回退并留痕）；`attestation()` 完整提取会话中全部 `MODEL/DONE` 真实模型集合 `runtime_model_ids` 与主模型，支持 `<family>-<effort>` 规范化核对，并将全部参与编码的模型纳入作者排除集，既防伪造又不误杀组合编排。

#### AW-02（P0）：`runner.py` 仲裁/救援模型混入编码作者集，自锁死 `CODE_BLIND_REVIEW`
- **位置**：`runtime/auto/runner.py`（`arbitrate()`、`review()`）、`runtime/auto/examples/*.json`
- **证据**：
  1. `arbitrate()` 将回答业务歧义（`ARBITER`）或跨家族诊断（`RESCUE`）的 `codex_model`（`gpt-6.2-astra`）直接并入 `state["authors"]`。
  2. 随后 `CODE_BLIND_REVIEW` 仅从 `[codex_model, *alternate_review_models]` 中排除 `state["authors"]`；样例配置硬编码不存在或未核验的 `gpt-6-astra`，若用户未配置可用备用 Codex 模型，只要研发阶段触发过 1 次歧义拍板或同错救援，独立代码盲审即报 `no independent code reviewer available` 永久死锁。
- **修复方案**：严格区分 `code_authors`（实际产出代码编辑或救援方案的模型）与 `policy_arbiters`（仅裁决需求细则、未编写代码的模型）；构建跨引擎独立盲审路由器：优先选择未参与编码/救援的独立 `Codex` 模型，若 Codex 池模型均已参与 `RESCUE`，自动回退至未参与本轮编码的异构 `AGY Carbon/Neon (High, --mode=plan)` 只读盲审，确保物理隔离与高可用闭环。

#### AW-03（P0）：AGY 执行层破坏性 `settings.example.json`、缺失 `--disable-slash-commands` 及越界回滚机制缺失
- **位置**：`clients/antigravity/settings.example.json`、`runtime/tools/cli_bridge.py`、`runtime/auto/workspace.py`
- **证据**：
  1. PRD NFR-01.3 要求 `clients/antigravity/settings.example.json` 作为用户配置 `~/.gemini/antigravity-cli/settings.json` 的最小权限白名单模板（放行授权仓库读写与编译测试命令，拦截破坏性操作），但原实现写入 `"deny": ["command(*)", "mcp(*)", "read_file(*)", "write_file(*)", ...]`，用户一旦按文档复制即导致本地 AGY 完全瘫痪。
  2. `cli_bridge.py` 未传入 `--disable-slash-commands`，且在空目录禁止 `read_file(*)` 的同时注入要求读取源码的 `design-review` / `code-implementation` Skill，导致实测 `artifacts/live/refine-provider-blocked/state.json` 中 `DESIGN_REVIEW` 耗时 909.986 秒并以 `agy exit 3` 超时失败。
  3. 原实现仅支持把整文件内容塞入 JSON 字符串全量替换（单文件 >256KB 直接报错），未支持 AGY 在隔离 `worktrees/` 中使用 `--add-dir` 与 `--mode=accept-edits` 原生局部编辑及 FR-03 要求的“比对 `git diff --name-only` 与 `file_whitelist`，越界修改自动回滚或拦截”。
- **修复方案**：
  1. 修正 `clients/antigravity/settings.example.json` 为符合 NFR-01.3 的真实最小权限模板（启用沙箱、允许工作区读写与安全测试命令，显式拦截 `rm -rf`、`git push`、`git merge`、`alembic upgrade`、外网执行与未授权 MCP），并在 `runtime/auto/` 内独立维护无头会话隔离配置。
  2. 所有 `agy` 无头调用强制携带 `--disable-slash-commands`。
  3. 同时支持隔离 `worktree` 原生文件编辑与结构化 `edits[]` 双模式，新增 `reconcile_worktree_edits()` 实现越界文件自动回滚（`rollback`）或严格阻断（`block`）双策略、真实 `git diff` 非空校验（拦截 `NO_OP`）及暂存树密钥扫描。

#### AW-04（P0）：违反 NFR-03 成本红线（L1 任务高成本模型调用占比高达 75%–100%，远超 ≤25% 目标）
- **位置**：`runtime/config.py`、`runtime/roles.yaml`、`runtime/auto/runner.py`
- **证据**：原实现不论风险等级 L1/L2/L3，一律对所有任务强制执行 `Astra High`（设计）+ `Carbon High`（设计评审）+ `Astra High`（代码盲审），导致实测 1 行文本修改的 L1 任务高成本调用占比高达 `3/4 = 75%`（`refine` 轮达 `100%`），违背 PRD NFR-03（高成本档 `Carbon High` / `Astra High+` ≤ 25%）及《多模型路由与成本控制规范》第 四.1 节风险分级原则。
- **修复方案**：按风险分级（L1/L2/L3）对齐《多模型路由与成本控制规范》：
  - **L1（低风险单文件/单测/微调）**：`Astra Medium` 轻量设计 + `Neon Medium` 异构设计审查 + `Hydrogen Medium` 实施 + `Astra Medium` 独立代码盲审（高成本档 `Carbon High / Astra High+` 调用占比 **0%**，且保留 100% 跨家族物理盲审）。
  - **L2（常规多文件功能）**：`Astra Medium` 设计 + `Carbon High` 异构设计盲审 + `Orchestrator` 实施 + `Astra Medium` 独立代码审查（首次通过链高成本档占比恰好 **1/4 = 25.0%**，打回或核心升级再升档至 `Astra High`）。
  - **L3（核心业务/高风险）**：全量启用 `Astra High` 设计 + `Carbon High` 设计盲审 + `Neon High` 实施 + `Astra Extra High` 代码盲审，绝不因降本牺牲高风险门禁。
  - 同时修正 `state.metrics.high_cost_share` 精确按 PRD 定义统计 `Carbon (High+)` 与 `Astra (High / Extra High)` 占比。

---

### P1 重要工程与安全缺陷（一并闭环修复）

#### AW-05（P1）：`scripts/build_handoff.py` 未修复 F09/F10（覆盖活动任务指针、丢失租约/授权、Diff 缺内容级密钥扫描）且阻断 Track A 身份参数
- **位置**：`scripts/build_handoff.py`
- **证据**：原补丁在未传 `--auto-evidence` 时直接拒绝 `--runtime-model-id / --identity-verified / --verified-at`，导致 Track A 无法按 NFR-02 使用自动取证参数；且未修复回测审查 `r1.md` 指出的 F09（无条件覆盖其他非终态 `ACTIVE_TASK.json`、覆盖同任务已有 `writer_lease/authorization/review_policy/state_revision`）与 F10（`diffs/*.patch` 未做高置信私钥/Token/DSN 凭证扫描）。
- **修复方案**：支持 Track A 与 Track B 共用身份取证参数；在 `build_handoff.py` 增加非终态活动任务冲突拦截（需显式 `--force-repoint` 方可切换）、既有 `state.json` 关键治理字段合并保留与 `state_revision` 递增、`previous_state_sha` 链式记录，以及导出补丁前的内容级高置信凭证阻断扫描。

#### AW-06（P1）：`policy.yaml` 与 `roles.yaml` 实为纯 JSON，`json.loads` 遇到 YAML 注释或键值语法即崩溃
- **位置**：`runtime/auto/policy.yaml`、`runtime/roles.yaml`、`runtime/config.py`
- **修复方案**：在 `runtime/config.py` 实现零外部强制依赖的 `load_structured()`（优先使用 `yaml.safe_load`，无 PyYAML 时回退内置标准 YAML 子集与带注释解析器），并将 `policy.yaml` 与 `roles.yaml` 改为带清晰注释的规范 YAML。

#### AW-07（P1）：确定性门禁在真实开发机开箱即阻断（示例配置占位符报错、macOS Seatbelt 拦截 Homebrew/venv、缺少跨平台本地隔离后端）
- **位置**：`runtime/auto/workspace.py`、`runtime/auto/examples/*.json`
- **修复方案**：扩展支持 `docker`（离线固定摘要镜像）、`macos-seatbelt`（放行只读 `/opt/homebrew`、`/usr/local` 及声明的只读虚拟环境/依赖目录，继续封禁 `$HOME` 凭证与网络）与 `local-isolated`（跨 Windows/macOS/Linux 的无凭证临时目录隔离执行 + 破坏性命令硬拦截）三种门禁后端；修正金融五仓（同时兼容当前总控仓内嵌子目录与平级克隆路径说明）与 AI 职达四域配置样例。

#### AW-08（P1）：`runner.py` 缺少自然语言直驱探索入口、`auto-decisions.md` 未创建时存在 `FileNotFoundError`、缺少包 `__init__.py`、交付简报章节顺序未严格对齐 FR-08
- **位置**：`runtime/__init__.py`、`runtime/auto/runner.py`、`runtime/auto/delivery_brief.py`、`runtime/auto/arbiter.py`
- **修复方案**：补齐 `runtime`、`runtime/auto`、`runtime/tools`、`runtime/auto/tests` 的 `__init__.py`；在 `runner.py` 支持 `--goal` 与 `--feedback` 参数（未提供 `--spec` 时自动调用只读勘探生成任务范围）；对 `auto-decisions.md` 读取增加安全兜底；按 FR-08 规范格式化四段式《交付与审阅简报》与结构化拍板记录。

#### AW-09（P1）：`/refine` 强制要求修改仓库集合与首轮完全一致，导致多仓项目局部微调直接报错
- **位置**：`runtime/auto/runner.py`、`runtime/auto/workspace.py`、`runtime/auto/handoff.py`
- **修复方案**：支持 `/refine` 仅修改子集仓库（未涉及仓库沿用上一轮提交 `previous_heads` 且不强求伪造变更），也支持从 `auto-track.config.json` 增量纳入新关联仓并冻结其当前基线。

#### AW-10（P1）：`templates/review-verdict.schema.json` 未声明 `ambiguity` 字段且开启 `additionalProperties: false`，导致评审阶段结构化歧义通道失效
- **位置**：`templates/review-verdict.schema.json`、`runtime/auto/runner.py`
- **修复方案**：在 `review-verdict.schema.json` 中正式声明可选字段 `"ambiguity": {"type": ["string", "null"]}`，与 `AMBIGUITY:` 前缀双通道兼容，确保评审遇到未决需求细则时能平滑移交 `Arbiter` 拍板。

---

## 二、 修正范围与交付清单

本次修正完整覆盖 `ai-software-workbench` Track B 全套模块并同步落地至本地工作台仓库与 `handoffs/TASK-20261202-AUTO-RD/` 证据包，同时在金融编排仓补齐无侵入的 `auto-track.config.json`（不触碰 `ACTIVE_TASK.json`，不自动合并或提交 `main`）：

1. `.codex/prompts/{plan,goal,refine}.md`
2. `clients/antigravity/settings.example.json` & `runtime/auto/agy-headless.settings.json`
3. `runtime/{__init__,config,roles.yaml}`
4. `runtime/tools/{__init__,cli_bridge}.py`
5. `runtime/auto/{__init__,policy.yaml,arbiter,workspace,state,handoff,delivery_brief,runner,README.md,requirements.txt}`
6. `runtime/auto/skills/auto-rd/SKILL.md`
7. `runtime/auto/examples/{finance,zhida}.auto-track.config.json`
8. `runtime/auto/tests/{__init__,test_track}.py`
9. `scripts/build_handoff.py`
10. `templates/{auto-plan,review-verdict}.schema.json`
