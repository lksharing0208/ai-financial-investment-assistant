---
name: design-outline
description: Produce a technology-aware high-level software design covering module responsibilities, architecture, flows, boundaries, interfaces, data ownership, and risks. Writes the summary to .agents/handoff-packs/LATEST_DESIGN.md and outputs a relay prompt for the next model.
---

# 概要设计（支持双引擎文件落盘与提示词接力）

读取 `../../shared-references/core-principles.md`、`../../DUAL_ENGINE.md`、`../../PROJECT_ADAPTERS.md` 和目标项目适配器；优先读取 `.agents/handoff-packs/LATEST_EXPLORE.md`（及 `LATEST_CLARIFY.md`）中的真实工程入口与相邻实现证据。不写代码，不臆造依赖、包路径或当前系统能力。

聚焦模块职责、依赖方向、主要流程、API/数据边界、权限、事务、集成点、失败处理、兼容性、部署配置影响和风险。区分现有能力与拟新增设计。

跨模块方案需说明调用方向和责任归属；关键技术选型或安全/数据边界不确定时标记 `NEED_DECISION`。

## 双引擎文件落盘与接力要求

1. **写入文件**：将完整概要设计写入 `.agents/handoff-packs/LATEST_DESIGN.md`。
2. **输出接力提示词**：在回复末尾输出 ` ```markdown ` 提示词块，指示下一模型（Engine G 做异构 `design-review`，或 Engine C 继续完成 `design-detail`）直接读取 `.agents/handoff-packs/LATEST_DESIGN.md` 执行。

**输出（同时写入 `.agents/handoff-packs/LATEST_DESIGN.md`）：**
```text
## 任务
任务标识 / 项目 / 模块
## 目标与范围
## 工程现状与证据
## 模块职责与依赖
## 核心流程
## API 与数据概要
## 权限 / 事务 / 幂等边界
## 异常与降级
## 兼容性与迁移影响
## 风险和待详设事项
## 状态
READY|NEED_INPUT|NEED_DECISION
## requires_human
true|false
## 待处理
无|具体问题
## 已落盘文件
.agents/handoff-packs/LATEST_DESIGN.md
## 复制给另一模型的接力提示词
```markdown
【双引擎:审设计】
任务标识：<task_id>
请你作为审查模型，直接读取 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `.agents/QUALITY_REVIEW.md`，结合本地真实源码执行 `design-review`，将审查结论写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`，并在末尾输出下一阶段接力提示词。
```
```
