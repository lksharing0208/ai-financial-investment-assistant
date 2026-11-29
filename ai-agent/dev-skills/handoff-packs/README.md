# 双引擎文件总线与接力提示词目录 (`handoff-packs/`)

本目录是 **ChatGPT (Engine C) × Gemini (Engine G)** 双引擎协同的**本地文件总线（File Bus）**。
每次模型执行完任务后，先将完整总结写入下表对应的固定文件（同时归档至 `<task_id>/` 子目录），然后输出一段**极简接力提示词**让另一个模型直接读取该文件并按指令执行。

## 1. 阶段落盘文件与读取关系总表

| 固定文件路径 | 由谁写入 | 由谁读取并执行下一棒 | 触发的下一阶段 Skill |
|---|---|---|---|
| `.agents/handoff-packs/LATEST_EXPLORE.md` | **Gemini** (勘探完成) | **ChatGPT** 读取 | `req-clarify` / `design-outline` / `design-detail` |
| `.agents/handoff-packs/LATEST_CLARIFY.md` | **ChatGPT** (澄清完成) | **ChatGPT / 人工** 读取 | `design-outline` / `design-detail` |
| `.agents/handoff-packs/LATEST_DESIGN.md` | **ChatGPT** (详设完成) | **Gemini** 读取 | `design-review` 或 `code-implement` |
| `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` | **Gemini / ChatGPT** (审设计完成) | **Gemini** (PASS) 或 **ChatGPT** (REVISE) 读取 | `code-implement` 或修订设计 |
| `.agents/handoff-packs/LATEST_IMPLEMENT.md` | **ChatGPT** (拆任务卡完成) | **Gemini** 读取 | `code-implement` (唯一代码写者) |
| `.agents/handoff-packs/LATEST_CODE-REVIEW.md` | **Gemini** (改完代码 + 自动采集多仓 `git diff`) | **ChatGPT** 读取 | `code-review` (独立红队盲审) |
| `.agents/handoff-packs/LATEST_FIX.md` | **ChatGPT** (盲审 Findings 完成) | **Gemini** 读取 | `dual-engine` / `code-implement` (修复+验证+文档收口) |
| `.agents/handoff-packs/LATEST_DELIVERY.md` | **Gemini** (修复验证收口完成) | **用户 / ChatGPT** 读取 | 最终交付或复审 |
| `.agents/handoff-packs/LATEST_GATE.md` | **当前触发门禁的模型** | **用户决策后原模型** 读取 | `human-gate` 恢复 |
| `.agents/handoff-packs/NEXT_PROMPT.md` | **脚本 / 当前模型自动写入** | **用户直接复制给另一模型** | 最新一棒的极简接力提示词 |
| `.agents/handoff-packs/<task_id>-state.json` | **双引擎共享更新** | **双引擎共享读取** | 跨轮状态机与历史轨迹 |

## 2. 一键落盘并生成（自动复制）接力提示词命令

```bash
# 查看当前四仓 Git 基线、已写入的阶段文件与最新一条接力提示词
./.agents/gen-handoff-pack.sh status

# 1. Gemini 勘探落盘 -> 自动复制发给 ChatGPT 的【双引擎:设计】提示词
./.agents/gen-handoff-pack.sh explore --task TASK-01 --module mcp-server-finance-data --goal "业务目标" --files "路径1:1-50" --copy

# 2. Gemini 写完代码采集多仓 git diff 落盘 -> 自动复制发给 ChatGPT 的【双引擎:审代码】提示词
./.agents/gen-handoff-pack.sh code-review --task TASK-01 --module "mcp-server-finance-data,ai-finance-backend" --goal "改动目标" --notes "实现总结" --copy

# 3. ChatGPT 盲审结论落盘 -> 自动复制发给 Gemini 的【双引擎:收口】提示词
./.agents/gen-handoff-pack.sh fix --task TASK-01 --review ".agents/handoff-packs/LATEST_FIX.md" --copy
```
