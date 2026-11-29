---
name: dual-engine
description: Orchestrate ChatGPT and Gemini dual-engine collaborative development via file-bus handoffs. Summarize each completed stage into a designated file under .agents/handoff-packs/ and output a short relay prompt instructing the other model to read that file and execute the next stage.
---

# 双引擎文件总线编排与接力提示词生成（ChatGPT × Gemini）

读取 `../../DUAL_ENGINE.md`、`../../COORDINATOR.md`、`../../WORKFLOW.md`、`../../shared-references/core-principles.md` 及目标项目适配器。

## 1. 核心执行协议（读文件 ➔ 写文件 ➔ 出提示词）

每次执行双引擎任务时，严格遵循三步闭环：
1. **读上游文件**：优先读取提示词指定的 `.agents/handoff-packs/LATEST_<UPSTREAM>.md` 及 `<task_id>-state.json`。
2. **写本阶段文件**：完成本阶段分析或代码修改后，**必须将完整总结与证据写入对应的目标文件**（见下方映射表），可调用 `./.agents/gen-handoff-pack.sh <mode>` 自动生成并落盘。
3. **输出下一模型接力提示词**：在对话回复末尾，输出一个独立的 ` ```markdown ` 代码块，里面只写**发给另一模型的极简接力提示词**（明确指示另一模型读取刚刚写入的文件路径，并按指定 Skill 执行下一阶段任务）。

## 2. Gemini 与 ChatGPT 阶段分工与落盘文件映射

| 指令 / 阶段 | 执行模型 | 读取文件 | 必须写入的目标文件 | 末尾输出的接力提示词目标 |
|---|---|---|---|---|
| `【双引擎:勘探】` | **Gemini** (Engine G) | 本地多仓真实源码 | `.agents/handoff-packs/LATEST_EXPLORE.md` | 让 **ChatGPT** 读取 `LATEST_EXPLORE.md` 执行 `【双引擎:设计】` |
| `【双引擎:设计】` | **ChatGPT** (Engine C) | `.agents/handoff-packs/LATEST_EXPLORE.md` | `.agents/handoff-packs/LATEST_DESIGN.md` 与 `LATEST_IMPLEMENT.md` | 让 **Gemini** 读取 `LATEST_DESIGN.md` 执行 `【双引擎:审设计】` 或读取 `LATEST_IMPLEMENT.md` 执行 `【双引擎:实现】` |
| `【双引擎:审设计】` | **Gemini / ChatGPT** | `.agents/handoff-packs/LATEST_DESIGN.md` + 真实源码 | `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` | `PASS` 让 **Gemini** 读 `LATEST_IMPLEMENT.md` 实现；`REVISE` 让 **ChatGPT** 读 `LATEST_DESIGN-REVIEW.md` 修订设计 |
| `【双引擎:实现】` | **Gemini** (唯一写者) | `.agents/handoff-packs/LATEST_IMPLEMENT.md` + `LATEST_DESIGN.md` | `.agents/handoff-packs/LATEST_CODE-REVIEW.md` (含真实 `git diff`) | 让 **ChatGPT** 读取 `LATEST_CODE-REVIEW.md` 执行 `【双引擎:审代码】` 独立盲审 |
| `【双引擎:审代码】` | **ChatGPT** (独立盲审) | `.agents/handoff-packs/LATEST_CODE-REVIEW.md` + `QUALITY_REVIEW.md` | `.agents/handoff-packs/LATEST_FIX.md` | 让 **Gemini** 读取 `LATEST_FIX.md` 执行 `【双引擎:收口】` 修复与验证 |
| `【双引擎:收口】` | **Gemini** (唯一写者) | `.agents/handoff-packs/LATEST_FIX.md` | `.agents/handoff-packs/LATEST_DELIVERY.md` | 全部闭环输出交付清单；若需复审则更新 `LATEST_CODE-REVIEW.md` 输出提示词让 **ChatGPT** 复审 |

## 3. 标准输出结构

```text
## 双引擎阶段执行摘要
- 任务标识：<task_id>
- 当前执行引擎：Engine G (Gemini) | Engine C (ChatGPT)
- 当前阶段：<勘探 | 设计 | 审设计 | 实现 | 审代码 | 收口>
- 状态：READY | PASS | REVISE | COMPLETED | NEED_INPUT | NEED_DECISION | WAITING_HUMAN
- requires_human：true | false
- 已读取上游文件：`.agents/handoff-packs/...`
- 已写入本阶段文件：`.agents/handoff-packs/LATEST_<STAGE>.md`

## 本阶段核心结论（精简版，完整内容已写入上述文件）
<3~5 条核心结论或变更文件清单>

## 复制给另一模型的接力提示词
```markdown
【双引擎:<下一阶段>】
任务标识：<task_id>
请你作为 <Engine C (ChatGPT) | Engine G (Gemini)>，直接读取以下文件：
1. 本阶段产出文件：`.agents/handoff-packs/LATEST_<STAGE>.md`
2. 规范与约束：`.agents/DUAL_ENGINE.md`、`.agents/QUALITY_REVIEW.md`

执行要求：
1. 根据上述文件内容，加载 `<next-skill>` Skill 执行 <具体任务描述>。
2. 执行完成后，将完整总结与产出写入 `.agents/handoff-packs/LATEST_<NEXT_STAGE>.md`。
3. 最后在回复末尾输出接力提示词，让另一模型读取 `.agents/handoff-packs/LATEST_<NEXT_STAGE>.md` 继续执行下一阶段。
```
```
