---
name: human-gate
description: Pause engineering work for missing information, unresolved design choices, blockers, or production-risk decisions; write context to .agents/handoff-packs/LATEST_GATE.md and output a precise resume prompt.
---

# 人工门禁（支持双引擎文件落盘与一键恢复提示词）

读取 `../../HUMAN_GATE.md` 与 `../../DUAL_ENGINE.md`。满足暂停条件时立即停止后续阶段；不代替用户选择，也不把风险交由用户后继续带缺陷推进。

列出 `task_id`、项目/模块、暂停阶段、触发原因、已确认事实、最小问题、候选方案及影响、推荐方案和恢复指令。

## 双引擎文件落盘与恢复接力要求

1. **写入门禁文件**：必须将完整的暂停上下文、已确认事实与待决策选项写入 `.agents/handoff-packs/LATEST_GATE.md`（并更新 `<task_id>-state.json`）。
2. **输出给用户的恢复提示词模板**：在回复末尾输出一个 ` ```markdown ` 代码块，让用户填好决策后直接发给对应模型，模型收到后直接读取 `.agents/handoff-packs/LATEST_GATE.md` 从暂停节点无缝恢复。

**输出（同时写入 `.agents/handoff-packs/LATEST_GATE.md`）：**
```text
## 任务标识 / 项目 / 模块
## 状态
WAITING_HUMAN
## requires_human
true
## 暂停阶段与原因
## 已确认事实
## 待确认问题
## 选项与影响
## 推荐方案
## 已落盘门禁文件
.agents/handoff-packs/LATEST_GATE.md
## 人工决策后复制给模型的恢复提示词
```markdown
【确认】
任务标识：<task_id>
请直接读取 `.agents/handoff-packs/LATEST_GATE.md` 及上游阶段文件：
- 问题编号：1
- 人工决策：<请填写选项 A/B 或明确约束>
请将该决策更新至任务状态，从暂停阶段继续执行，完成后写入对应阶段的 `.agents/handoff-packs/LATEST_<STAGE>.md` 并输出下一模型接力提示词。
```
```
