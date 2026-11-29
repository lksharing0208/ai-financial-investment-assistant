---
name: design-detail
description: Create implementation-ready detailed designs for APIs, data models, classes, SQL, transactions, state transitions, validation, errors, idempotency, and compatibility. Writes the design to .agents/handoff-packs/LATEST_DESIGN.md and task cards to LATEST_IMPLEMENT.md, then outputs a relay prompt for Gemini.
---

# 详细设计（支持双引擎文件落盘与提示词接力）

读取 `../../shared-references/core-principles.md`、`../../DUAL_ENGINE.md`、`../../PROJECT_ADAPTERS.md` 和目标项目适配器，以及 `.agents/handoff-packs/LATEST_EXPLORE.md` / `LATEST_DESIGN.md`。通过真实源码证据核验目录、现有类、依赖、公共组件、调用方与数据结构。只写设计，不写实现代码。

设计必须可落地：接口方法/路由/请求响应字段、校验和错误码；类职责及依赖；Entity/DDL/Mapper/XML 字段映射；索引和迁移；事务、幂等、并发、状态机；外部调用超时/重试/补偿；权限与数据隔离；配置和日志。标出新增、修改、复用、删除文件及上下游影响。

字段类型、包名、方法签名、DDL 和依赖未核验时标为待确认，不得编造。

## 双引擎文件落盘与接力要求

1. **写入两个标准文件**：
   - 将完整详细设计写入 `.agents/handoff-packs/LATEST_DESIGN.md`（若项目有指定设计目录如 `specs/docs/`，同时同步写入对应文档）。
   - 将拆分好的**五段式低 Token 实现任务卡（`任务 / 参考 / 新增事实 / 约束 / 验收 / 输出`）**写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`。
2. **输出接力提示词**：在回复末尾输出可直接复制给 **Engine G (Gemini)** 的提示词，让 Gemini 直接读取 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 执行 `【双引擎:审设计】` 或 `【双引擎:实现】`。

**输出（同时写入 `LATEST_DESIGN.md` 与 `LATEST_IMPLEMENT.md`）：**
```text
## 任务
任务标识 / 项目 / 模块
## 设计依据与工程证据
## API 契约
## 数据模型与 DDL
## 类职责与文件清单
## 业务流程 / 状态迁移
## 事务 / 幂等 / 并发
## 权限 / 安全
## 异常 / 外部集成 / 配置
## 兼容 / 迁移 / 回滚
## 影响面与静态核对点
## 状态
READY|NEED_INPUT|NEED_DECISION
## requires_human
true|false
## 待处理
无|具体问题
## 已落盘文件
- 详细设计：`.agents/handoff-packs/LATEST_DESIGN.md`
- 实现任务卡：`.agents/handoff-packs/LATEST_IMPLEMENT.md`
## 复制给 Gemini (Engine G) 的接力提示词
```markdown
【双引擎:实现】
任务标识：<task_id>
请你作为 Engine G（Gemini 唯一代码写者），直接读取以下文件：
1. 五段式实现任务卡：`.agents/handoff-packs/LATEST_IMPLEMENT.md`
2. 详细设计文档：`.agents/handoff-packs/LATEST_DESIGN.md`

执行要求：
1. 先对照本地真实源码核验设计中的路径、方法签名与边界（若发现严重冲突，先按 `design-review` 写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` 并暂停）。
2. 核验无误后，按 `code-implement` 规范与任务卡约束完成最小化代码实现（跨仓按 mcp -> backend -> front -> specs 顺序）。
3. 代码完成后，运行 `./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --copy`，将实现总结与多仓真实 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`。
4. 最后在回复末尾输出提示词，让 ChatGPT (Engine C) 读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 执行【双引擎:审代码】独立盲审。
```
```
