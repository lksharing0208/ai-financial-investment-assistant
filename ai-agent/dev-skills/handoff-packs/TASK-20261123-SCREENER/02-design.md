# [Stage 2 详细设计文档] DESIGN_PACK (`LATEST_DESIGN.md`)

> **任务标识 (`task_id`)**：`TASK-20261123-SCREENER`
> **目标项目 (`project`)**：`ai-finance-investment-assistant`
> **目标模块 (`module`)**：`ai-finance-frontend,ai-finance-backend`
> **设计目标 (`goal`)**：重构实盘策略选股工作台前端页面并接入 Backend 统一策略、MCP 趋势池与账户买入预检接口

---

## 1. 设计依据与工程证据

1. **规则冻结基线**：依据 `specs/docs/指标选股模块专项审计与正式重构设计/05-规则冻结基线与实施状态.md`（Screener Ruleset 1.0）：
   - 共享筛选硬门禁（`screening-v1.0`）：数据质量与复权时点、20 日均额 ≥ 1 亿元、基础量比 ≥ 1.2、EMA 多头趋势模板（`close > EMA20 > EMA50 > EMA200` 且 `EMA200` 上行）、60 日横截面 RS 前 30%（`stock_rs_rank_60d`）、行业准入（行业指数收盘 > EMA50 且 20 日超额收益 > 0）。
   - 趋势突破策略参数（`trend-following-v1.1`）：有效日线 ≥ 250、ADX14 ≥ 20、DI+ > DI-、ADX 近 3 日差值 > 0.05（上升）、量比 ≥ 1.5、额比 ≥ 1.2、相对沪深 300 比值收益 60 日 > 3% 且 20 日 > 0、收盘位置 ≥ 60%、收盘突破前 20 日高点、初始止损 `entry - 2×ATR14`、最低盈亏比 RR ≥ 2.0。
   - 严格区分两套 RS 定义：横截面排名 `stock_rs_rank_60d / stock_rs_total` 与时间序列相对基准比值收益 `indicator.rs_60d / rs_20d`。
   - 严格独立呈现 ADX 三项证据：ADX14 强度、`adx_direction / adx_delta`（近 3 日方向）、`plus_di / minus_di`。
2. **三仓职责边界**：
   - `ai-finance-frontend` 只负责展示交互、筛选偏好与操作录入，绝不直连 MCP，不在前端重算指标、评分、止损或仓位。
   - `ai-finance-backend` 提供认证、工作空间/账户隔离、`/api/v1/dashboard`、`/api/v1/strategy-operations/preflight`、`/api/v1/strategy-operations` 以及 `/api/v1/mcp/*` 受控双凭证白名单网关。
   - `mcp-server-finance-data` 提供 `/api/dashboard/overview` 与 `/api/screener/trend-pool` 确定性指标、六层漏斗与淘汰诊断。

---

## 2. API 契约（全部走 `/app-api/*` -> Backend `/api/v1/*`）

| 前端方法 (`src/api/backend.ts`) | Backend 路由 | 用途 | 失败 / Fail-Closed 语义 |
|---|---|---|---|
| `backendApi.dashboard({ as_of, candidate_limit: 50 })` | `GET /api/v1/dashboard` | 读取市场状态 `market_view`、交易总闸门 `trade_gate`、账户组合风险 `portfolio`、仓位计划 `position_plan`、策略规则目录 `trend_conditions` 与最多 50 只策略候选快照 | 503 或异常时清空旧结果并显式报错，禁止放行开仓 |
| `backendApi.marketTrendPool({ date, industry, rs, include_rejected, limit: 100 })` | `GET /api/v1/mcp/screener/trend-pool` | 读取六层选股漏斗 `funnel`、统计 `stats`（含 `rs_coverage_status`、`rs_coverage_ratio`）、通过候选 `candidates` 与淘汰样本 `rejected_candidates` | 独立错误提示；`rs_coverage_status !== 'OK'` 时显示横截面覆盖不足告警 |
| `backendApi.preflightStrategyOperation(payload)` | `POST /api/v1/strategy-operations/preflight` | 账户级买入预检：校验生效策略、3 交易日有效期、正式市场门禁 `can_open`、`entry_cap`、止损位、最大持仓只数、可用现金与买入后总开放风险 | 返回 `executable: false` 及 `reasons[]` 时显式标红阻断原因 |
| `backendApi.createStrategyOperation(payload)` | `POST /api/v1/strategy-operations` | 录入候选实盘/模拟操作（校验 `plan_id`、`rule_version`、`rule_hash`、`idempotency_key`） | 422 阻断并提示服务端具体拒绝原因 |
| `backendApi.marketWatchlist` / `marketAddWatchlistItem` | `GET /api/v1/mcp/watchlist` / `POST /api/v1/mcp/watchlist/item` | 标记候选是否已关注、从选股台一键加入关注清单 | GET 失败静默降级不阻塞主表；POST 仅限 owner/admin，失败显式提示 |

---

## 3. 数据模型与状态判定（前端只读合成，不重算指标）

- **实盘「可复核开仓 (`EXECUTABLE`)」合成状态**：
  ```ts
  function isExecutable(c: DashboardCandidate): boolean {
    return (
      c.eligible &&
      Boolean(tradeGate.value?.can_open) &&
      result.value?.meta?.is_official === true &&
      c.trade_plan?.decision_status !== 'NO_TRADE' &&
      !holdingMap.value.has(c.stock_code) &&
      c.missing.length === 0
    )
  }
  ```
- **候选排序优先级**：
  1. `isExecutable(b) - isExecutable(a)`（可复核开仓置顶）
  2. `Number(b.eligible) - Number(a.eligible)`（策略突破通过次之）
  3. 用户所选排序指标（策略评分 `score` / 60日相对基准 `rs_60d` / 20日量比 `volume_ratio20` / 计划盈亏比 `reward_risk`）
  4. `stock_code` 字典序兜底保证确定性顺序。

---

## 4. 组件职责与文件清单

| 文件路径 | 操作 | 职责 |
|---|---|---|
| `ai-finance-frontend/src/views/IndicatorScreenerView.vue` | 修改（重构） | 实盘选股工作台主视图：顶栏规则与日期控制、可折叠规则目录、市场总闸门与五项账户 KPI 横幅、六层选股漏斗、双 Tab（策略候选工作台 / 全市场趋势池与淘汰诊断）、主表 + 右侧详情分栏 |
| `ai-finance-frontend/src/components/ScreenerFunnel.vue` | 新增 | 六层选股漏斗组件：展示 L1~L6 输入/通过/淘汰计数与通过率，以及横截面 RS 覆盖率 Fail-Closed 告警 |
| `ai-finance-frontend/src/components/ScreenerCandidateDetail.vue` | 新增 | 右侧五段式候选详情抽屉：实盘结论横幅、快捷操作（预检/录入/加关注/跳转个股与风控建议）、服务端交易计划草案、双口径 RS + ADX 三证据 + 量价均线、Fail-Closed 阻断项与缺失项、未通过置顶的逐项条件清单、K线辅助形态与 250 日同规则回测 |
| `ai-finance-frontend/src/App.vue` | 修改 | 导航栏「指标选股」更名为「实盘选股」，移除冗余重定向导航项 |
| `ai-finance-frontend/src/router/index.ts` | 修改 | `/indicator-screener` 页面标题更新为「实盘选股」，保留 `/indicator-trades` 与 `/trend-boards` 重定向兼容 |
| `ai-finance-frontend/src/views/TrendBoardsView.vue` | 删除 | 清理未挂载至任何路由的冗余死视图 |
| `ai-finance-frontend/src/views/TrendConditionsView.vue` | 删除 | 清理未挂载至任何路由的冗余死视图 |

---

## 5. 权限、安全与兼容回滚

- **权限与安全**：所有请求统一经 `src/api/backend.ts` 携带 Backend Bearer Token 与 `X-Account-Id`；不引入任何 MCP 地址或密钥。
- **兼容与回滚**：保留 `/indicator-trades` -> `/indicator-screener` 及 `/trend-boards` -> `/focus` 路由重定向，不破坏既有书签与组件内 `<RouterLink>`。
