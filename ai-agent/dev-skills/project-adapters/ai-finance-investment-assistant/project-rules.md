# AI金融投资助手项目关键开发规则

本文件是 AI金融投资助手多仓库适配摘要。实现前按任务读取目标仓库 `AGENTS.md`、统一规范和真实源码；若摘要与目标分支源码或最新契约冲突，以最新 `main` 源码与用户确认的规范为准并记录差异。

## 1. 三仓库架构与调用边界

- **Front (ai-finance-front；ai-finance-frontend 仅为历史名称，不是当前仓库名)**：
  - 浏览器唯一业务入口为 Backend（页面经 `/app-api/*` 到 Backend `/api/v1/*`，统一使用 `src/api/backend.ts`）。
  - 严禁浏览器、Vite、Nginx 或环境变量直连 MCP `/api/*` 或 `/mcp`，严禁将 MCP URL、Token 或 REST 内部密钥注入前端代码或构建产物。
  - 禁止在前端复制 EMA/ADX/策略评分/仓位/风控/止损计算；必须明确展示加载、空值、过期、缺失、冲突、错误与预览/正式状态，不得将缺失值填零。
- **Backend (`ai-finance-backend`)**：
  - 用户、工作空间、账户、持仓、交易计划/日志、组合风控和纪律统计的权威入口。
  - 用户/工作空间/账户/持仓归属由服务端鉴权与查询条件强制校验，禁止信任客户端传入的 `user_id`、`workspace_id` 或归属字段。
  - MCP Client/Gateway 仅在服务端访问 MCP，按契约使用双凭证（`Authorization: Bearer` + `X-Internal-API-Key`）、超时、错误映射、精确路径 + HTTP 方法白名单与 fail-closed；严禁透传浏览器伪造的内部凭证 Header。
  - 组合风控、仓位、止损与交易状态机由确定性服务端规则执行，缺少有效输入时 fail-closed 不得放行开仓；不代替券商下单。
- **MCP (mcp-server-finance-data；须以本轮 state.repos 的真实 URL 为准)**：
  - 负责行情采集、数据质量、统一指标、市场环境、策略筛选、行业/主题、资金情绪、关注清单与复盘数据；不持有账户/持仓/成交账本，不执行委托。
  - 严格遵守四层单向依赖：`interfaces → application → domain`，`application → infrastructure`，`domain` 不依赖任何 IO 层；工具层不直接写 SQL 或直连第三方行情源。
  - 统一命名：服务名 `finance-data`，发行包 `mcp-server-finance-data`，Python 包 `mcp_server_finance_data`，环境变量前缀 `FINANCE_DATA_`。

## 2. 数据确定性、质量与规则版本

- 所有行情、指标、市场环境、策略筛选输出必须携带交易日期、数据截止时间、来源、质量状态与规则版本/内容哈希。
- 缺失、过期、冲突或历史长度不足时必须 fail-closed（返回 `None` 或结构化错误/降级标记），禁止静默填零或伪造正常指标。
- 规则文件（`config/rules/`）发布后不可原地篡改历史语义；`MVP_ENGINE_VERSION` 等持久化证据兼容标识修改前须核对历史回放与回归测试。
- 禁止用演示/fixture/种子数据混入生产计算路径。

## 3. MCP 权限、工具注册与大结果治理

- 写工具必须受 `--read-only` / `FINANCE_DATA_READ_ONLY`、凭证 scope、toolset 与网络边界控制；只读模式不得注册写工具。
- HTTP REST BFF 仅允许 Backend 私有网络访问并校验独立内部凭证；密钥缺失时必须 fail-closed。
- 大结果通过 `ResultStore` 分页（`read_result`），并校验调用方身份、scope 与 toolset 权限，防止跨身份/跨域越权读取。

## 4. 数据库、迁移与历史依赖

- 主库（PostgreSQL）与独立证据库（SQLite / 只读 PostgreSQL 历史证据回放）各自边界明确；生产主服务启动时不自动执行 DDL。
- 任何表结构变更须通过 Alembic/SQL 迁移并制定备份与回滚方案；删除旧工具、表、字段或定时脚本前必须核查生产调度、外部消费者与历史数据依赖，不能仅凭代码搜索无引用直接删除。

## 5. 日志、配置与安全

- 日志严禁输出密钥、API Key、OAuth Token、数据库明文 DSN、内部地址或真实账户敏感信息。
- 新增配置提供安全默认值并同步 `.env.example` / `config/settings.example.toml`；认证或权限配置缺失默认拒绝。

## 6. 验证与交付要求（按项目仓库 `AGENTS.md`）

- 通用工作流默认只做静态修改与静态 Review；当用户要求进入项目验证或提交阶段时，按目标仓库 `AGENTS.md` 执行并如实记录结果（未执行必须标注“未执行”）：
  - `mcp-server-finance-data`：`./.venv/bin/pytest -q`、`./.venv/bin/mcp-server-finance-data mcp --sqlite :memory: --source fixture --toolsets all --read-only --list-tools`、REST/MCP 冒烟。
  - `ai-finance-backend`：`./.venv/bin/pytest -q`、Alembic 迁移检查、Gateway 鉴权测试。
  - ai-finance-front：`npm run typecheck`、`npm run build`。
- 业务改动必须检查三仓库（ai-finance-front / ai-finance-backend / mcp-server-finance-data）及 `specs`（`ai-finance-assistant`）契约文档影响，并在交付中列出基线 SHA、评审闭环、验证证据与遗留风险。


## 7. 跨客户端接力

- 唯一活动状态保存在编排仓库根目录 handoffs/ACTIVE_TASK.json；任务细节在 handoffs/<TASK_ID>/。
- 通用协议、Schema 和生成脚本由 ai-software-workbench 维护；本 Adapter 只维护项目事实。
- mcp-server-finance-data 与 mcp-finance-data 是两个不同 GitHub 仓库。当前活动任务使用前者；其他任务必须以 state.repos 中的真实 URL、分支和完整 SHA 为准。
- 不得将 ai-finance-frontend 当作当前仓库名；当前 Front 仓库为 ai-finance-front。
- 网页端不能默认读取桌面端未提交文件；桌面端交回网页端审查时必须提供真实 Diff 和运行证据。
- 单写者、writer_lease、模型身份核验和独立 Reviewer 规则遵循工作台统一接力规范。
