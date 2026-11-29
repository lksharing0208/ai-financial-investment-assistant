# AI金融投资助手项目适配器

```yaml
project_id: ai-finance-investment-assistant
project_name: AI金融投资助手
repository:
  - ai-finance-investment-assistant/mcp-server-finance-data
  - ai-finance-investment-assistant/ai-finance-backend
  - ai-finance-investment-assistant/ai-finance-frontend
  - ai-finance-investment-assistant/specs
primary_languages: [Python, TypeScript, Vue, SQL, Markdown]
architecture: 三业务仓库分层协同（ai-finance-frontend Vue 3 + ai-finance-backend FastAPI + mcp-server-finance-data Python MCP）+ specs 架构契约与网关仓
source_of_truth:
  - 各仓库最新远端 main 分支真实源码、配置、Alembic 迁移与规则 JSON
  - ai-finance-investment-assistant/specs/docs/开发规范/三仓库协同开发规范.md
  - ai-finance-investment-assistant/specs/docs/三仓库全链路架构审查/
documentation_entrypoints:
  - ai-finance-investment-assistant/specs/docs/开发规范/三仓库协同开发规范.md
  - ai-finance-investment-assistant/mcp-server-finance-data/AGENTS.md
  - ai-finance-investment-assistant/ai-finance-backend/AGENTS.md
  - ai-finance-investment-assistant/ai-finance-frontend/AGENTS.md
module_map: ai-agent/dev-skills/project-adapters/ai-finance-investment-assistant/module-map.md
special_review_risks:
  - 跨仓库调用边界与凭证隔离（禁止浏览器直连 MCP 或泄露 MCP/REST 内部密钥）
  - 行情/指标/策略数据时点、复权与缺失值语义（严禁静默填零或伪造结论）
  - 账户/工作空间/持仓服务端归属校验与组合风控门禁（fail-closed）
  - MCP 写工具只读开关、scope/toolset 隔离与幂等性
  - PostgreSQL 主库与独立 SQLite 证据库结构/迁移兼容及历史生产依赖
```

## 1. 适配边界

- 本适配器提供 AI金融投资助手（`ai-finance-investment-assistant`）的仓库定位、模块职责与项目规则，不改变通用研发流程与门禁。
- 唯一开发基线为各目标仓库最新 `main`；修改前必须核对当前工作区分支、HEAD SHA 与真实文件。
- 历史备份副本、归档仓库或聊天记录不得替代当前目标仓库源码作为事实依据。
- 跨仓库改动遵循「先契约后实现」，按依赖顺序推进：`mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 文档同步。

## 2. 推荐规范入口

按任务相关性读取，避免一次性加载全部文档：

- `ai-finance-investment-assistant/specs/docs/开发规范/三仓库协同开发规范.md`：跨仓库开发、独立评审、基线与文档同步总规范。
- `ai-finance-investment-assistant/specs/docs/三仓库全链路架构审查/README.md` 与 `02-Front-Backend-MCP接口契约对照表.md`：全链路架构与接口契约。
- `ai-finance-investment-assistant/mcp-server-finance-data/AGENTS.md`、`README.md`、`docs/tools.md`、`docs/架构设计.md`、`docs/MCP迁移方案.md`：MCP 服务分层、工具清单、策略契约与部署边界。
- `ai-finance-investment-assistant/ai-finance-backend/AGENTS.md`、`README.md`：FastAPI 业务后端、账户/持仓/交易风控与 MCP Gateway 契约。
- `ai-finance-investment-assistant/ai-finance-frontend/AGENTS.md`、`README.md`：Vue 3 + TypeScript 前端页面、Backend API 封装与构建规范。

## 3. 模块定位

具体关键词、仓库路径线索与分层目录见同目录 [module-map.md](./module-map.md)。关键词仅用于定位候选，实现前必须读取目标工作区真实文件核验。

## 4. 项目规则摘要

详见同目录 [project-rules.md](./project-rules.md)。核心红线：

- **职责不越界**：Front 只做展示交互；Backend 管账户/持仓/交易/风控与统一入口；MCP 只做行情、指标、市场环境与确定性研究数据，不持账户账本、不自动下单。
- **鉴权与网络边界**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`；Backend 仅在服务端以双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST；MCP `/mcp` 为独立 Agent 接入面。
- **数据确定性与可追溯**：指标/策略输出必带交易日、数据截止时间、来源、质量状态与规则版本/哈希；缺失或过期数据 fail-closed，不得填零或伪装正式结论。
- **独立评审与验证证据**：每轮改动必须独立评审并按 P0/P1/P2/P3 闭环；未实际执行的测试、构建、联调或部署不得声称通过。
