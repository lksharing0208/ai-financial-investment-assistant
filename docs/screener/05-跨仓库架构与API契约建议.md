# 05 跨仓库架构与 API 契约建议

## 5.1 职责边界

~~~text
Front
  └─ Backend REST（浏览器唯一业务入口）
       ├─ 候选查询、批次、分页、关注清单
       ├─ 用户、账户、持仓、组合风险
       ├─ 交易计划复核、预检、人工授权
       ├─ 订单、撤单、成交回报、账本
       └─ MCP Client / allowlisted Gateway
            └─ MCP
                 ├─ 行情与证券池
                 ├─ 数据质量与统一指标
                 ├─ K 线形态与状态机
                 ├─ 选股评分与证据
                 └─ 研究计划
~~~

- MCP：行情、证券池、数据质量、指标、形态、策略状态、评分和研究计划。
- Backend：用户/workspace/account、候选编排、交易总闸门、账户风险、人工授权、订单、成交、账本和审计。
- Front：页面展示、筛选输入、详情解释、预检结果展示和用户确认交互。
- Assistant：统一产品规则、跨仓契约、质量门禁和文档治理。

## 5.2 当前已存在接口

| 方法 | 路径 | 当前用途 | 边界 |
|---|---|---|---|
| GET | /api/v1/dashboard | 市场、候选、持仓和组合决策聚合 | 候选上限 50，不是完整分页扫描 |
| GET | /api/v1/trend-pullback/candidates | 回踩策略候选、观察列表、漏斗和覆盖统计 | candidate_limit 最大 200，watching_limit 最大 1000 |
| GET | /api/v1/mcp/watchlist | 读取关注清单 | Backend 代理 |
| POST | /api/v1/mcp/watchlist/item | 新增关注项 | Backend 代理 |
| DELETE | /api/v1/mcp/watchlist/{list_name}/{code} | 删除关注项 | Backend 代理 |
| POST | /api/v1/strategy-operations/preflight | 账户级买入预检 | 不提交券商订单 |
| POST | /api/v1/strategy-operations | 保存人工策略操作记录 | 不是券商委托 |
| GET | /api/v1/strategy-operations | 查询人工策略操作记录 | 不是订单查询 |
| POST | /api/v1/trades | 保存交易日志 | 不是券商委托 |
| GET | /api/v1/trades | 查询交易日志 | 不是成交回报接口 |

Front 当前只通过 src/api/backend.ts 访问 Backend。禁止浏览器访问 MCP REST、MCP Streamable HTTP 或内部凭证。

## 5.3 候选查询接口目标

优先扩展当前 GET /api/v1/trend-pullback/candidates 的服务端筛选和分页能力，避免 Front 对有限候选集合做本地过滤。

建议请求字段：
- as_of、account_id。
- state_filter、fundamental_filter、theme_id、industry_code。
- keyword、watchlist_only、exclude_holdings。
- sort_by、sort_order、cursor、page_size。
- include_funnel、include_coverage。

建议响应字段：
- batch_id、trade_date、data_cutoff、quality_status、valid_until。
- universe_total、evaluated、eligible、rejected、unknown、error_count。
- funnel、state_counts、warnings。
- items、next_cursor、has_more。
- 每个候选包含 candidate_id、event_id、state、score、score_groups、evidence、missing、failures、fundamental、industry、concepts、themes、plan 和 plan_status。

游标必须绑定交易日、批次、筛选条件和排序字段。缺失排序值放在末尾，排序稳定且不可重复/遗漏。

## 5.4 扫描任务与历史批次

当前页面没有真实的异步扫描进度和完整历史批次浏览能力。若完整证券池扫描需要耗时任务，建议：
- 复用现有历史扫描任务/候选表及 ORM，先核对字段和数据生命周期。
- 增加任务创建、状态查询、取消、重试和批次候选分页能力。
- 每个批次保存证券池覆盖、输入数据快照、规则 Hash、参数快照和质量状态。
- 同一批次的列表、详情、漏斗和事件必须一致。
- 不新建数据库表；现有模型无法满足时先提交数据模型裁决，不直接扩表。

新接口路径属于设计建议，未在当前代码实现前不得写成“已有接口”。

## 5.5 交易执行接口目标

当前 Backend 已有账户预检、人工策略操作记录和交易日志，但本次核验未发现已接通的真实券商订单提交与成交回报闭环。

目标能力应由 Backend 交易服务统一提供：
- 交易意图创建：关联 candidate_id、plan_id、account_id 和风险预检。
- 委托预检：实时行情、交易时段、证券状态、涨跌停、现金、持仓、T+1、集中度和开放风险。
- 订单提交：用户明确授权后调用券商适配器，使用幂等键。
- 订单查询：按内部订单 ID 和券商订单 ID 查询真实状态。
- 撤单：先校验订单可撤状态，再调用券商。
- 成交回报：处理重复、乱序、部分成交和撤单竞态。
- 账本更新：成交驱动现金、持仓、可卖数量、成本、费用和盈亏。
- 对账与恢复：断线、超时或状态未知时先查询券商，不得盲目重发。

建议资源形态：
- POST /api/v1/trade-intents
- POST /api/v1/orders/preflight
- POST /api/v1/orders
- GET /api/v1/orders/{order_id}
- POST /api/v1/orders/{order_id}/cancel
- GET /api/v1/orders/{order_id}/fills

以上均为目标契约建议，不代表当前已实现。

## 5.6 安全与一致性

- 用户、workspace、account 和订单归属由 Backend Session 校验。
- Front 不传可信任的用户身份，不持有券商凭证或 MCP Token。
- 每次下单由 Backend 重新读取账户和行情，不信任浏览器缓存的预检结论。
- 预检引用必须有有效期；价格、账户、计划或风险状态变化时失效。
- 订单提交参数必须与用户确认内容一致，服务端再次校验。
- 写操作使用幂等键和审计记录。
- 成交回报以券商事实为准，策略信号或人工记录不能推断成交。
- 交易账本和持仓只由 Backend 交易域维护；MCP 不读取账户资金、不批准开仓。

## 5.7 Front DTO 设计

统一以下语义类型：
- ScreenerBatchMeta、UniverseCoverage、DataQuality。
- CandidateItem、CandidateEvidence、ScoreGroup、StateEvent。
- PlanDraft、TradeGateSummary、PreflightResult。
- TradeIntent、OrderSummary、FillSummary。

缺失字段保留 null 和 reason，不默认转为 0、false 或 PASS。Front 不保存自行推导的交易授权状态。