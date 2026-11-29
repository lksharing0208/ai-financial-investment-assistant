# AI金融投资助手模块地图

本文件仅用于 AI金融投资助手（`ai-finance-investment-assistant`）多仓库体系。目录路径为工作区线索，使用前必须在当前工作区核验其真实存在。

## 1. 仓库级模块映射

| 关键词 | 模块 ID | 职责 | 工作区目录线索 | 定位注意事项 |
|---|---|---|---|---|
| MCP、行情、K线、指标、市场环境、选股、趋势池、板块、资金流、关注清单、复盘报告、证据库、toolset、REST BFF | `mcp-server-finance-data` | A 股行情采集、数据质量、统一指标、市场环境、确定性策略筛选、行业/主题、复盘数据与 MCP/REST 服务 | `ai-finance-investment-assistant/mcp-server-finance-data/` | Python 3.12 + `mcp>=2` + SQLAlchemy + Alembic；远端 `mcp-server-finance-data.git`；包名 `mcp_server_finance_data`，服务名 `finance-data`；不维护账户/持仓/委托 |
| Backend、业务后端、ai-finance-backend、账户、持仓、交易计划、交易日志、风控、敞口、止损、Gateway、Session、FastAPI | `ai-finance-backend` | 用户/工作空间/账户、持仓、交易计划/日志、组合风险、纪律统计、统一业务 API 及 MCP 服务端 Gateway | `ai-finance-investment-assistant/ai-finance-backend/` | Python 3.12 + FastAPI + SQLAlchemy + Alembic；远端 `ai-finance-backend.git`；源码在 `app/{api,core,models,schemas,services}/`；不采集行情、不复制 MCP 指标算法 |
| Front、前端、ai-finance-frontend、页面、Vue、看板、路由、Pinia、ECharts、H5、Vite | `ai-finance-frontend`（兼容 `ai-finance-front`） | Web + H5 页面展示、路由、状态管理、表单交互与可视化 | `ai-finance-investment-assistant/ai-finance-frontend/` | Vue 3 + TypeScript + Vite + Pinia + ECharts；远端 `ai-finance-front.git`；源码在 `src/{api,components,router,stores,styles,utils,views}/`；禁止直连 MCP |
| 协同规范、三仓契约、specs、架构审查、接口对照表、产品规则、Nginx | `specs`（兼容 `ai-finance-assistant`） | 跨仓库统一开发规范、全链路架构审查、接口契约文档与 Nginx 网关配置 | `ai-finance-investment-assistant/specs/` | 远端 `ai-finance-assistant.git`；文档在 `docs/开发规范/` 与 `docs/三仓库全链路架构审查/`，配置在 `infra/` |

## 2. `mcp-server-finance-data` 内部四层模块线索

包根：`ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/`

| 层次 / 目录 | 职责 | 关键子目录 / 文件 |
|---|---|---|
| `interfaces/` | 协议接入、参数校验、鉴权（不写业务计算或 SQL） | `mcp/{server.py,registry.py,http_app.py,toolsets/*.py}`、`rest/app.py`、`auth/{access.py,tokens.py,oauth.py}` |
| `application/` | 用例编排、结果信封与裁剪（按 11 个业务域分包） | `securities/`、`market_data/`、`indicators/`、`market_regime/`、`screening/`、`sectors/`、`capital_flow/`、`watchlists/`、`reports/`、`data_ops/`、`results/`、`envelope.py`、`context.py` |
| `domain/` | 纯领域逻辑，不依赖 IO | `models.py`、`enums.py`、`errors.py`、`responses.py`、`retry.py`、`indicators/`、`rules/` |
| `infrastructure/` | 外部数据源、路由熔断、数据库 ORM/仓储、大结果落盘 | `providers/`、`routing/router.py`、`db/{models.py,database.py,repository.py,migrate.py,evidence/,migrations/}`、`result_store.py` |
| `jobs/` | 定时/批处理作业，直接调用 `application/` | `commands.py`、`sync_*.py`、`compute_indicators.py`、`strategy_daily.py`、`review_daily.py`、`daily_report.py`、`data_compensation.py` |
| `research/` | 历史回放与回测研究（不对外暴露为 MCP 工具） | `a_share_backtest.py`、`board_backtest.py`、`candidate_backtest.py`、`regime_replay.py`、`repository_replay.py` |
| 顶层配置与迁移 | 规则配置、Alembic 迁移、部署清单与运维工具 | `config/rules/`、`config/reference/`、`migrations/`、`infra/dev.local.finance-mcp.plist`、`tools/`、`scripts/` |

## 3. 定位规则

1. 用户显式指定仓库或模块 ID 时优先使用。
2. 否则按关键词匹配；涉及跨仓库链路（如新增字段贯穿 MCP → Backend → Front）时列出全部受影响仓库及先后依赖。
3. 关键词无法唯一定位、或目标路径在当前工作区不存在时输出 `NEED_INPUT`。
4. 命中模块后必须读取真实源码核验导入路径、接口签名与调用方，不得仅凭文档猜测。
