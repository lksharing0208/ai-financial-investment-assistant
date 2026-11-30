# 05 跨仓库架构与 API 契约建议

## 5.1 调用链
~~~text
Vue Frontend
  └─ Backend REST（浏览器唯一业务入口）
       ├─ Dashboard / Candidate Query / Job / Watchlist
       ├─ Account Context / Strategy Config / Risk Preflight
       └─ MCP Client + allowlisted Gateway
            └─ MCP REST / MCP Tools
                 ├─ Security Universe + Market Data + Quality
                 ├─ Unified Indicators + K-line Patterns
                 ├─ Screener + Strategy State Machine
                 └─ Strategy Evidence + Plan Draft
~~~

MCP：行情、指标、形态、策略、候选和研究计划。Backend：用户/工作区/账户、扫描编排、关注清单、组合风险、预检与审计。Front：筛选交互和证据展示。Assistant：规则、架构裁决和验收规范。

## 5.2 已存在接口事实
- GET /api/v1/dashboard：已有；candidate_limit 最大 50。
- GET /api/v1/trend-pullback/candidates：已有；candidate_limit 最大 200、watching_limit 最大 1000；支持日期、主题、层级、状态、财务、关键词、排序、观察态/漏斗和账户上下文。
- 趋势回踩接口从认证用户解析账户和 workspace 配置；MCP 不可用时返回 503。
- Front 的业务 API 客户端为 src/api/backend.ts。浏览器禁止直连 MCP REST 或 MCP 协议端点。

## 5.3 目标资源建议（不代表已实现）
| 方法 | Backend 路径 | 用途 | 状态 |
|---|---|---|---|
| GET | /api/v1/trend-pullback/candidates | 当前候选/观察态 | 已有 |
| GET | /api/v1/dashboard | 市场/账户总览 | 已有 |
| POST | /api/v1/screener/runs | 创建扫描任务/批次 | 需核验/设计 |
| GET | /api/v1/screener/runs/{run_id} | Job 进度 | 需设计 |
| GET | /api/v1/screener/runs/{run_id}/candidates | 批次分页 | 需设计 |
| GET | /api/v1/screener/candidates/{symbol} | 指定批次详情 | 需设计 |
| GET | /api/v1/screener/rules/active | 生效规则与 Hash | 需核验/设计 |
| POST | 现有策略操作预检路径 | 账户风险预检 | 复用现有能力并核验 |

新增接口前先查现有 API、Schema、模型、数据库和消费者。用户约束为不新建表、不做物理隔离；异步 Job 需优先评估复用既有模型/表，确实无法满足时再提交人工裁决。

## 5.4 候选响应语义
批次包含 batch_id、trade_date、data_cutoff、market_timezone、indicator_version、strategy_id/version、rule_version/hash、quality_status、valid_until。覆盖包含 universe_total、evaluated、eligible、rejected、insufficient_data、error_count。候选包含 symbol、state、eligible、score/scale、score_groups、indicator_snapshot、patterns、state_events、failures、missing、quality_status、plan。分页包含 cursor/has_more。

单项 evidence 包含 key、status(PASS/FAIL/UNKNOWN/NOT_APPLICABLE/ERROR)、actual、operator、threshold、unit、sample_start/end、source、as_of、reason。此为语义建议，最终必须逐字段核对 MCP/Backend Schema 与 Front TypeScript 类型，不可照抄后声称已存在。

## 5.5 参数与错误
- 日期由 Backend 按交易日历验证；不接受未来/未完成交易日作为收盘信号日。
- strategy_id/version/rule_hash 由服务端权威返回，不信任 Front 自报值。
- 状态、主题、排序字段使用服务端白名单；limit 有上限；游标绑定批次和筛选条件。
- account_id 必须验证属于当前用户/工作区。
- preview 与正式扫描明确区分，预览不可用于交易授权。
- 建议错误码：400/422 参数错误；401/403 身份/权限；404 批次或候选不存在；409 计划过期/规则版本不匹配；422 数据质量阻断；503 MCP 不可用；500 内部错误并返回 trace_id。

## 5.6 安全与交易边界
- Front 只访问 Backend，不暴露 MCP URL、MCP Token、内部 API Key。
- Gateway 使用精确路径+HTTP 方法白名单；双凭证由 Backend 服务端生成，不透传客户端 Header。
- MCP REST 仅允许受信任私网来源和独立内部凭证。
- 用户态数据必须由 Backend Session/workspace/account 鉴权，不信任客户端 user_id/workspace_id。
- MCP 计划是研究草案；Backend 必须对账户、市场和计划二次校验；提交时再校验价格、计划版本、有效期、现金、持仓和风险。
- 不自动下单、不绕过 Backend 风控。

## 5.7 Front 类型建议
统一 BatchMeta、Coverage、EvidenceItem、ScoreGroup、StateEvent、PlanDraft、RiskPreflight 类型。缺失值保留 null/UNKNOWN，不默认转 0/false/PASS。所有列表、详情、漏斗共享 batch_id 和 rule_hash。