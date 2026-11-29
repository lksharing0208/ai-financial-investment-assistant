---
name: design-review
description: Review high-level and detailed software designs against requirements, actual project architecture, security, data integrity, compatibility, operability, and production risks. Writes findings to .agents/handoff-packs/LATEST_DESIGN-REVIEW.md and outputs a relay prompt for the next model.
---

# 设计 Review（支持双引擎异构审查与文件落盘接力）

读取 `../../QUALITY_REVIEW.md`、`../../ENGINEERING_CONTEXT.md`、`../../DUAL_ENGINE.md`、通用硬约束和目标项目适配器。优先读取 `.agents/handoff-packs/LATEST_DESIGN.md`（及 `LATEST_EXPLORE.md`），对照需求、已确认决策、真实工程证据和项目规范审查概要/详设；无法判断审查对象时返回 `NEED_INPUT`。

重点检查职责/依赖、流程遗漏、接口兼容、字段/DDL、身份权限、多租户、事务、幂等并发、外部依赖、迁移回滚、配置安全和可观测性。区分确定问题与待核验事实。

Blocker/Major 必须列证据和影响；Blocker 或质量规范规定的人工决策→`requires_human: true` 并暂停。

## 双引擎文件落盘与接力要求

1. **写入文件**：将完整设计审查结论与分级 Findings 写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`。
2. **输出接力提示词**：
   - 若结论为 `PASS`：在回复末尾输出提示词，让 **Engine G (Gemini)** 直接读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 与 `LATEST_DESIGN.md` 执行 `【双引擎:实现】`（`code-implement`）。
   - 若结论为 `REVISE`：在回复末尾输出提示词，让 **Engine C (ChatGPT)** 直接读取 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` 修订 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `LATEST_IMPLEMENT.md`。
   - 若结论为 `WAITING_HUMAN`：同时写入 `.agents/handoff-packs/LATEST_GATE.md` 并输出给用户的 `【确认】` 恢复提示词。

**输出（同时写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`）：**
```text
## 任务 / 审查对象
## 结论
PASS|REVISE|WAITING_HUMAN|NEED_INPUT
## requires_human
true|false
## Findings
等级 / 文档位置 / 证据 / 场景 / 影响 / 建议 / 置信度
## 待确认事项
## 设计覆盖情况
## 已落盘文件
.agents/handoff-packs/LATEST_DESIGN-REVIEW.md
## 复制给下一模型的接力提示词
```markdown
【双引擎:<实现 | 设计修订>】
任务标识：<task_id>
请直接读取 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`（及 `.agents/handoff-packs/LATEST_IMPLEMENT.md`）：
- 若结论为 PASS：请作为 Engine G (Gemini) 按 `code-implement` 执行最小化代码实现，完成后将总结与多仓 diff 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出给 ChatGPT 的盲审提示词。
- 若结论为 REVISE：请作为 Engine C (ChatGPT) 按 Findings 逐条修订 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `LATEST_IMPLEMENT.md`，并在末尾输出交回给 Gemini 的提示词。
```
```
