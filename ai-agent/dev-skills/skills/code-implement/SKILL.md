---
name: code-implement
description: Implement approved software requirements and detailed designs in the actual target repository, following its existing architecture, conventions, APIs, data model, and security boundaries. Writes implementation summary and git diff to .agents/handoff-packs/LATEST_CODE-REVIEW.md and outputs a relay prompt for ChatGPT blind code review.
---

# 代码实现（Engine G 唯一写者 + 自动落盘盲审文件与提示词接力）

读取 `../../ENGINEERING_CONTEXT.md`、`../../WORKFLOW.md`、`../../DUAL_ENGINE.md`、`../../shared-references/core-principles.md` 和目标项目适配器；优先读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 与 `.agents/handoff-packs/LATEST_DESIGN.md`，严格按已确认设计与任务卡实现。

## 实现前

1. 确认仓库根目录、目标模块和工作区已有改动。
2. 核验真实入口、包路径、相邻同类实现、调用链、DTO/Entity/Mapper/XML/DDL、配置和依赖。
3. 列出受影响文件、调用方、数据/API/权限/事务边界。
4. 设计与真实工程不符、缺少关键 DDL/接口或涉及未授权范围时，先 `NEED_INPUT` / `NEED_DECISION`。

## 实现要求（单写者原则）

- **唯一代码写者**：只有当前实现引擎（默认 **Engine G - Gemini**）修改业务仓库源码，跨仓改动遵循 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序。
- 优先复用项目已有公共组件和模式，避免重复实现与无关重构。
- 文件路径、类名、方法签名必须由源码或已确认设计支持；禁止臆造。
- 同步维护接口、DTO、Entity、SQL/DDL、Mapper/XML、配置、文档和调用方。
- 保持身份权限、租户隔离、事务、幂等、并发和异常语义。
- 仅修改授权范围内的文件；用户已有未提交改动不得覆盖。

## 双引擎文件落盘与盲审接力要求（强制）

1. **严禁自评 PASS**：实现完成后先静态自查 diff，但**绝不能由实现者自己宣布 `code-review PASS`**。
2. **写入盲审文件**：执行完毕后，必须调用一键打包脚本将本阶段实现总结与真实多仓 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`：
   ```bash
   ./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --module "<module>" --goal "<本次实现目标>" --notes "<实现说明与设计差异摘要>" --copy
   ```
   *(若在无脚本环境下，直接将实现总结、修改文件清单与完整 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`)*。
3. **输出给 ChatGPT 的盲审提示词**：在对话回复末尾，输出独立的 ` ```markdown ` 代码块，提示用户复制到 **Engine C (ChatGPT)**，让 ChatGPT 直接读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 执行独立盲审。

**输出：**
```text
## 任务 / 项目 / 模块
## 修改文件
## 实现说明
## 设计符合性与差异
## 调用链和影响范围
## 静态自查
## 验证执行状态
（按目标仓库要求如实记录已执行的测试/构建命令与退出码，或明确标注“未执行”）
## 状态
READY_FOR_REVIEW|NEED_INPUT|NEED_DECISION
## requires_human
true|false
## 已落盘盲审文件
.agents/handoff-packs/LATEST_CODE-REVIEW.md
## 复制给 ChatGPT (Engine C) 的接力提示词
```markdown
【双引擎:审代码】
任务标识：<task_id>
请你作为 Engine C（ChatGPT 独立红队代码盲审官），直接读取以下文件：
1. 代码实现总结与多仓真实 git diff：`.agents/handoff-packs/LATEST_CODE-REVIEW.md`
2. 详细设计与任务卡基准：`.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`
3. 生产级质量审查标准：`.agents/QUALITY_REVIEW.md`

执行要求：
1. 按 `code-review` 规范对 `git diff` 进行零偏见独立静态审查（严禁替实现者辩护，严禁直接修改业务源码），重点核查：业务逻辑正确性、三仓职责边界、服务端身份与双凭证鉴权、缺失数据 fail-closed、事务/幂等/并发、API 与迁移兼容性。
2. 将审查结论（PASS/REVISE/WAITING_HUMAN）、分级 Findings（[Blocker/P0 | Major/P1 | Minor/P2 | Info/P3]，含精确文件路径与行号证据）及最小修复建议完整写入 `.agents/handoff-packs/LATEST_FIX.md`。
3. 最后在回复末尾输出一段接力提示词，让 Gemini (Engine G) 读取 `.agents/handoff-packs/LATEST_FIX.md` 执行【双引擎:收口】完成修复、验证与三仓文档同步。
```
```
