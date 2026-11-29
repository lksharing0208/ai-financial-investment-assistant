# [Stage 0 工程勘探总结文件] EXPLORE_PACK (`LATEST_EXPLORE.md`)

> **写入引擎**：`Engine G (Gemini 本地勘探)`
> **读取引擎**：`Engine C (ChatGPT 需求澄清与方案设计)`
> **生成时间**：`2026-11-23 19:50:14`

---

## 1. 任务元信息（目标与验收基准）

- **任务标识 (`task_id`)**：`TASK-DEMO-01`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`mcp-server-finance-data,ai-finance-backend`
- **任务目标 (`goal`)**：双引擎文件落盘与提示词接力自检
- **初步验收标准 (`acceptance`)**：待在澄清/设计阶段明确可判定的验收条件
- **附加约束 (`constraints`)**：遵循下方项目核心红线与现有架构分层

---

## 2. 本地多仓真实基线（`CONFIRMED` 事实）

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `4e33b41` | `4e33b41` | 8 |
| `ai-finance-backend` | `main` | `7b84c68` | `7b84c68` | 22 |
| `ai-finance-frontend` | `main` | `ee5c3d8` | `ee5c3d8` | 10 |
| `specs` | `main` | `16ec2bf` | `16ec2bf` | 12 |

---

## 3. 项目架构与核心红线（不可违背约束）

- **职责边界**：`ai-finance-frontend` 只负责展示交互；`ai-finance-backend` 负责用户/工作空间/账户/持仓/交易风控与统一入口；`mcp-server-finance-data` 只负责行情、指标、市场状态与确定性研究数据。
- **鉴权与网络隔离**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`，严禁直连 MCP 或泄露 MCP 内部密钥；Backend 服务端使用双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST。
- **数据确定性与时点**：行情/指标/策略必带交易日、截止时间、来源、质量状态与规则版本；缺失或过期数据必须 fail-closed（如 `insufficient_data`），严禁静默填零或伪造结论。
- **归属校验与风控**：用户/工作空间/账户/持仓归属必须由服务端上下文校验，严禁信任客户端传入的 `user_id`/`workspace_id`；不自动下单，不降低硬风控门禁。
- **实施顺序**：跨仓改动按 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序推进。

---

## 4. 本地真实源码与入口勘探证据

### 文件证据: `mcp-server-finance-data/AGENTS.md` (L1-L25 / 共 26 行)
```text
1: # AGENTS.md — mcp-server-finance-data
2: 
3: 本仓库遵循统一规范：[三仓库协同开发规范](https://github.com/lksharing0208/ai-finance-assistant/blob/main/docs/开发规范/三仓库协同开发规范.md)。
4: 
5: ## 每轮任务必做
6: 1. 开始前读取统一规范、本文、当前 `README.md`，并读取 MCP 最新远端 `main`；同时检查 Front、Backend 的 `AGENTS.md` / `README.md` 和 Assistant 的架构接口契约。
7: 2. 以最新 `main` 为唯一基线；核对 HEAD 和目标文件，禁止基于旧快照覆盖。
8: 3. 编码前梳理工具注册、REST 路由、数据字段/来源/质量、策略服务、存储/迁移、Backend 消费方和三仓库文档影响。
9: 4. 每轮代码修改后进行独立评审，按 P0/P1/P2/P3 记录路径/行号、风险、修复；修复 P0/P1/P2 后必须复审。
10: 5. 执行并记录 pytest、工具清单/只读模式、REST/MCP 冒烟测试和 GitHub Actions；未执行或失败必须如实说明。
11: 6. 业务改动必须检查 Front、Backend、MCP 三仓库文档；更新受影响的 README、工具/REST 契约、数据质量/来源、策略/配置/调度文档，并同步 Assistant 统一契约。
12: 
13: ## MCP 架构硬约束
14: - 本仓库负责行情采集、数据质量、统一指标、市场环境、策略研究、候选筛选、行业/主题和复盘数据。
15: - 不维护用户账户、持仓、交易提交和组合风险事实；不执行券商委托或自动交易。
16: - 所有行情/指标/策略输出应明确数据时间、来源/质量、计算口径或规则版本；缺失、过期、冲突数据不得伪造或猜测填充。
17: - 新增/修改 MCP Tool 或 REST 路由时，明确输入输出 Schema、权限、只读行为、错误语义、超时/重试和兼容策略；同步工具清单、Backend 消费方和接口契约。
18: - 写工具必须受只读模式、权限和网络边界控制；REST BFF 仅允许 Backend 私有网络访问并校验独立内部凭证。
19: - 数据源调用考虑限频、重试、熔断、缓存、幂等和质量校验；不泄露 Token 或内部地址。
20: - 删除旧工具、表、字段、内部函数或调度任务前，审计所有代码消费者、脚本、定时任务、报表和生产数据依赖；迁移与备份方案先行。
21: 
22: ## 评审重点
23: 数据时点/复权/来源/缺失语义、策略边界和确定性、工具权限与只读模式、REST 内网鉴权、数据迁移/历史依赖、性能/限频/重试、Backend 契约兼容和测试覆盖。
24: 
25: ## 交付
```

### 文件证据: `ai-finance-backend/AGENTS.md` (L1-L26 / 共 26 行)
```text
1: # AGENTS.md — ai-finance-backend
2: 
3: 本仓库遵循统一规范：[三仓库协同开发规范](https://github.com/lksharing0208/ai-finance-assistant/blob/main/docs/开发规范/三仓库协同开发规范.md)。
4: 
5: ## 每轮任务必做
6: 1. 开始前读取统一规范、本文、当前 `README.md`，并读取 Backend 最新远端 `main`；同时检查 Front、MCP 的 `AGENTS.md` / `README.md` 和 Assistant 的架构接口契约。
7: 2. 以最新 `main` 为唯一基线；核对 HEAD 和目标文件，禁止基于旧快照覆盖。
8: 3. 编码前梳理 API、Service、模型/Schema、数据库迁移、调用方、MCP 上游契约和三仓库文档影响。
9: 4. 每轮代码修改后进行独立评审，按 P0/P1/P2/P3 记录路径/行号、风险、修复；修复 P0/P1/P2 后必须复审。
10: 5. 执行并记录相关 pytest、迁移检查、API/集成测试和 GitHub Actions；未执行或失败必须如实说明。
11: 6. 业务改动必须检查 Front、Backend、MCP 三仓库文档；更新受影响的 README、API/业务流程、数据模型/迁移、鉴权/Gateway 文档，并同步 Assistant 统一契约。
12: 
13: ## Backend 架构硬约束
14: - Backend 是用户、工作空间、账户、持仓、交易计划/日志、组合风险和纪律统计的权威业务入口。
15: - 不采集行情、不维护行情数据库、不复制 MCP 指标/策略算法、不代替券商下单。
16: - 用户/工作空间/账户/持仓归属必须由服务端鉴权和校验；不得信任客户端自报 `user_id`、`workspace_id` 或账户归属。
17: - MCP Client/Gateway 只在服务端访问 MCP；按当前契约使用双凭证、超时、错误映射、精确路径 + HTTP 方法白名单和 fail-closed。
18: - 不透传浏览器提交的 MCP Token 或 `X-Internal-API-Key`；服务端从配置重新生成凭证 Header。
19: - 组合风险、仓位、止损和交易状态机由确定性服务端规则执行；缺少有效输入时不得放行开仓。
20: - 数据库结构变化必须提供 Alembic/SQL 迁移并核查历史数据、任务和其他仓库消费者。
21: 
22: ## 评审重点
23: 鉴权/权限与数据隔离、事务原子性、幂等/并发、账户归属、风险边界、MCP 上游调用失败、迁移可回滚性、API 兼容和测试覆盖。
24: 
25: ## 交付
26: 列明 main 基线、文件变更、独立评审与复审、pytest/迁移/API/CI 结果、三仓库文档检查结果和 Commit SHA。未运行的生产联调不得标为通过。
```


### 勘探总结与补充说明
无额外备注
