---
name: req-clarify
description: Clarify software requirements, scope, acceptance criteria, constraints, unknowns, and project/module ownership before design or implementation. Writes the summary to .agents/handoff-packs/LATEST_CLARIFY.md and outputs a relay prompt for the next stage.
---

# 需求澄清（支持双引擎文件落盘与提示词接力）

读取 `../../shared-references/core-principles.md`、`../../DUAL_ENGINE.md` 和 `../../PROJECT_ADAPTERS.md` 中对应项目适配器；若存在 `.agents/handoff-packs/LATEST_EXPLORE.md`，优先读取其中的真实工程勘探证据。只澄清，不写设计和代码。

明确目标、使用场景、范围内/外、验收标准、调用方、数据/权限影响、兼容约束、风险、假设和未知项。能从工作区或勘探文件核验的事实先核验，不重复询问。

缺少会影响方案或实现的必要信息→`NEED_INPUT`；目标冲突或需要取舍→`NEED_DECISION`。

## 双引擎文件落盘与接力要求

1. **写入文件**：完成澄清后，必须将下述完整结构化澄清内容写入 `.agents/handoff-packs/LATEST_CLARIFY.md`（若在同一轮连同概要/详设一起完成，则合并写入 `.agents/handoff-packs/LATEST_DESIGN.md`）。
2. **输出下一棒提示词**：
   - 若状态为 `READY`，在回复末尾输出提示词，让设计模型（Engine C - ChatGPT）或本地核验模型（Engine G - Gemini）读取 `.agents/handoff-packs/LATEST_CLARIFY.md` 与 `LATEST_EXPLORE.md` 继续执行 `design-outline` / `design-detail`。
   - 若状态为 `NEED_INPUT` 或 `NEED_DECISION`，同时写入 `.agents/handoff-packs/LATEST_GATE.md` 并输出提示用户回答的 `【确认】` 恢复模板。

**输出（同时写入 `.agents/handoff-packs/LATEST_CLARIFY.md`）：**
```text
## 任务
任务标识 / 项目 / 模块
## 目标与背景
## 范围内 / 范围外
## 调用方与影响面
## 验收标准
## 约束与风险
## 已确认事实 / 假设 / 未知项
## 状态
READY|NEED_INPUT|NEED_DECISION
## requires_human
true|false
## 待处理
无|具体问题
## 已落盘文件
.agents/handoff-packs/LATEST_CLARIFY.md
## 复制给下一阶段模型的接力提示词
```markdown
【双引擎:设计】
任务标识：<task_id>
请直接读取 `.agents/handoff-packs/LATEST_CLARIFY.md` 与 `.agents/handoff-packs/LATEST_EXPLORE.md`，按 `design-outline` 与 `design-detail` 规范完成概要设计与详细设计，将设计写入 `.agents/handoff-packs/LATEST_DESIGN.md`、将五段式任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`，并在末尾输出给 Gemini 的接力提示词。
```
```
