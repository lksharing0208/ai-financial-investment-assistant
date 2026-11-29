# [Stage 3 五段式实现任务卡] IMPLEMENT_PACK (`LATEST_IMPLEMENT.md`)

> **任务标识 (`task_id`)**：`TASK-20261123-SCREENER`
> **目标项目 (`project`)**：`ai-finance-investment-assistant`
> **目标模块 (`module`)**：`ai-finance-frontend,ai-finance-backend`

---

## 任务卡 1：实盘选股漏斗与候选详情抽屉组件拆分

- **任务**：新增 `ScreenerFunnel.vue` 与 `ScreenerCandidateDetail.vue`，将六层选股漏斗和右侧五段式候选证据抽屉从单文件巨型视图中解耦。
- **参考**：
  - `ai-finance-frontend/src/api/types.ts`（`DashboardCandidate`、`TrendPoolResponse`、`IndicatorCheck`）
  - `ai-finance-frontend/src/api/backend.ts`（`StrategyOperationPreflightResponse`）
- **新增事实**：
  - `ScreenerFunnel.vue` 接收 `pool: TrendPoolResponse | null`、`error: string`、`loading: boolean`，展示 L1~L6 通过率与 `rs_coverage_status !== 'OK'` 告警。
  - `ScreenerCandidateDetail.vue` 接收候选对象、总闸门 `canOpen`、正式快照 `isOfficial`、持仓与关注状态、账户预检结果，按「实盘结论 -> 快捷操作与预检结果 -> 服务端交易计划 -> 核心技术证据（双口径RS/ADX三证据/量价/均线） -> Fail-Closed 阻断与缺失项 -> 失败项置顶的逐项条件清单 -> K线形态与250日回测」五段式呈现。
- **约束**：
  - 严禁在前端重算入场价、止损价、目标价、盈亏比或指标读数；服务端 `trade_plan` 缺失时必须显示 Fail-Closed 提示。
- **验收**：
  - `vue-tsc --noEmit` 零类型错误；未通过条件（`passed === false`）在条件清单中置顶标红。

---

## 任务卡 2：实盘策略选股工作台主视图重构与冗余清理

- **任务**：重构 `IndicatorScreenerView.vue`，接入 `dashboard`、`marketTrendPool`、`marketWatchlist`、`marketAddWatchlistItem`、`preflightStrategyOperation` 与 `CandidateOperationDialog.vue`，并清理死视图与冗余导航。
- **参考**：
  - `ai-finance-frontend/src/views/IndicatorScreenerView.vue`
  - `ai-finance-frontend/src/components/CandidateOperationDialog.vue`
  - `ai-finance-frontend/src/App.vue`、`ai-finance-frontend/src/router/index.ts`
- **新增事实**：
  - 合成 `isExecutable(c)` 状态（`c.eligible && canOpen && isOfficial && c.trade_plan?.decision_status !== 'NO_TRADE' && !holdingMap.has(c.stock_code) && c.missing.length === 0`），并在候选列表中默认置顶排序。
  - 提供「全部 / 可复核开仓 / 策略通过 / 观察等待」分段筛选、等级筛选（A/B）、行业筛选、关键词搜索、四维排序（评分/RS60/量比/RR）、隐藏已持仓、仅看已关注。
  - 双 Tab 切换：「策略候选工作台」与「全市场趋势池与淘汰诊断」（支持行业准入、RS前30%、含淘汰样本开关）。
  - 删除无路由引用的 `TrendBoardsView.vue` 与 `TrendConditionsView.vue`，精简 `App.vue` 导航栏。
- **约束**：
  - 保留 `router/index.ts` 中 `/indicator-trades` 与 `/trend-boards` 的路由重定向兼容。
- **验收**：
  - `npm run build`（含 `vue-tsc` 与 `vite build`）退出码为 `0`；产物写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`。
