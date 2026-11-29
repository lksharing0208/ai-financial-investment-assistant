# [Stage 5 独立代码盲审报告与修复指令文件] FIX_VERIFY_PACK (`LATEST_FIX.md`)

> **写入引擎**：`Gemini（当前客户端指定执行静态审查，非异构独立 PASS）`
> **读取引擎**：`Gemini`
> **生成时间**：`2026-11-26 22:29:22`

---

## 1. 任务与基线信息

- **任务标识 (`task_id`)**：`TASK-20261124-SCREENER-V2`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`all`
- **收口目标 (`goal`)**：闭环修复独立代码评审发现的所有 Blocker/Major (P0-P2) 问题，完成验证与三仓文档同步

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | `4e33b41` | 57 |
| `ai-finance-backend` | `main` | `2b31727` | `7b84c68` | 24 |
| `ai-finance-frontend` | `main` | `adadfc1` | `ee5c3d8` | 12 |
| `specs` | `main` | `78aa64d` | `16ec2bf` | 25 |

---

## 2. 独立代码盲审 Findings 与修复清单

## 任务交接头
task_id：TASK-20261124-SCREENER-V2
project：ai-finance-investment-assistant
module：all（mcp-server-finance-data / ai-finance-backend / ai-finance-frontend / specs）
current_stage：code-review
current_substage：static-diff-and-callchain-audit
task_status：RUNNING
stage_status：FAIL
结论：REVISE
requires_human：false
checkpoint：.agents/handoff-packs/LATEST_FIX.md
next_action：由执行引擎 Gemini（Engine G）读取 `.agents/handoff-packs/LATEST_FIX.md`，逐条修复全部 6 项 P1（Major）及应修 P2 问题，按各仓 `AGENTS.md` 执行验证，重新生成 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并移交异构引擎（ChatGPT）独立复审。

> **治理透明性声明**：本轮审查按用户指令在当前客户端由 Gemini 模型执行静态红队审查；因本任务 `execution_engine` 为 `gemini`，严格遵守“代码作者不得自评独立审查通过（`code-review PASS`）”红线，且本次静态跨仓调用链审查已定位 **6 项 P1（Major）确定性缺陷**，故本阶段结论为 **`REVISE`（`stage_status: FAIL`）**，严禁放行 `PASS`。本轮审查期间未修改任何业务仓库源码。

---

## 审查范围与真实 Diff 依据（base/head SHA 与关联调用链）

- **上游盲审文件**：`.agents/handoff-packs/TASK-20261124-SCREENER-V2/04-code-review.md`（同 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`）
- **状态与设计基准**：
  - `.agents/handoff-packs/TASK-20261124-SCREENER-V2-state.json`
  - `.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`
  - `/Users/xiaozhe/lksharing/ai-assistant/A股实盘选股指标参数基线.md`
  - `.agents/QUALITY_REVIEW.md`、`.agents/ENGINEERING_CONTEXT.md`、`.agents/DUAL_ENGINE.md`、`.agents/project-adapters/ai-finance-investment-assistant/project-rules.md`
- **四仓 Git 基线 SHA（`CONFIRMED`）**：
  - `mcp-server-finance-data`：`HEAD 092c095`（57 个工作区变更文件）
  - `ai-finance-backend`：`HEAD 2b31727`（24 个工作区变更文件）
  - `ai-finance-frontend`：`HEAD adadfc1`（12 个工作区变更文件）
  - `specs`：`HEAD 78aa64d`（25 个工作区变更文件）
- **重点穿透核查的真实源码与调用链**：
  - MCP：`config/rules/screening_v2.0.json`、`config/rules/strategy_trend-pullback-restart-v2.1.json`、`domain/indicators/core.py`、`domain/indicators/kline_patterns.py`、`application/screening/strategy_engine.py`、`application/screening/strategy_config.py`、`application/screening/screening_rules.py`、`application/screening/stock_dimensions.py`、`application/indicators/indicator_checks.py`、`application/market_data/market_tools.py`、`jobs/strategy_daily.py`、`jobs/compute_indicators.py`、`research/candidate_backtest.py`
  - Backend：`app/api/v1/strategy_operations.py`、`app/api/v1/trend_pullback.py`、`app/api/v1/mcp_proxy.py`、`app/services/strategy_rule_service.py`、`app/schemas/config.py`
  - Frontend：`src/views/IndicatorScreenerView.vue`、`src/components/ScreenerCandidateDetail.vue`、`src/components/CandidateOperationDialog.vue`、`src/components/PullbackCandidatePool.vue`、`src/api/backend.ts`、`src/api/types.ts`

---

## review_findings（按 P0 → P1 → P2 → P3 排序；共 0 P0 / 6 P1 / 2 P2 / 1 P3）

### [F-01] [P1 / Major] `get_order_preflight` 调用链在 `build_stock_analysis` 中漏传 `raw_bars`、`benchmark_by_date`、`market_trade_dates` 与 `suspended_dates`，导致回踩再启动买入预检恒因历史突破日缺沪深300序列而误阻断且误用前复权价判定 3 元门槛
- **文件与位置**：`mcp-server-finance-data/src/mcp_server_finance_data/application/screening/stock_dimensions.py:572-577, 623-627, 659-669`（上游调用方：`application/market_data/market_tools.py:1563-1570` `get_dynamic_indicators`、`2180-2189` `get_order_preflight`）
- **证据与问题**：
  1. `get_order_preflight` 通过 `get_dynamic_indicators` → `build_codes_analysis` → `build_stock_analysis` 重算候选策略结论；
  2. `stock_dimensions.py:572-577` 调用 `compute_indicators` 未传入 `calendar_dates`；
  3. `stock_dimensions.py:623-627` 对 `trend_pullback_restart` 仅调用 `decision = evaluator(indicator, bars, config_object)`，未传入 `raw_bars=usable`、`benchmark_by_date`、`market_trade_dates`、`suspended_dates`；
  4. 对照 `strategy_engine.py:493, 562`（`raw_bars is None` 时退化用前复权 `bars[-1].close` 判定 `min_unadjusted_price >= 3.0`）及 `strategy_engine.py:780-809`（`benchmark_by_date is None` 且 `idx < n - 1` 时直接将历史突破日 G4 组置为 `MISSING`：`"缺少沪深300基准序列，禁止用当日RS替代历史突破日取证"`）；
  5. 此外，`stock_dimensions.py:659-669` 构造动态 `plan.levels` 时漏掉了 `"chase_cap": decision.chase_price_cap`。
- **触发场景**：当定量规则确认后某标的在 `t - k (k >= 1)` 完成突破并于 `t` 触发 `RESTART`，用户点击预检或提交买入，Backend 调用 MCP `get_order_preflight` 时。
- **影响**：所有跨日回踩再启动候选在买入预检阶段恒无法复现历史突破日 G4 相对强度证据（`eligible=False`），导致正式买单被 100% 误拦截；同时违反基线第 1 节“最低股价使用未复权收盘价”红线且动态预检缺失 `chase_cap`。
- **修复建议**：在 `build_codes_analysis` / `build_stock_analysis` 中查询 `market_trade_dates = repository.recent_trade_dates(limit=400, end=trade_date)`，构造 `benchmark_by_date` 与 `suspended_dates`，传入 `compute_indicators(..., calendar_dates=market_trade_dates)` 与 `evaluate_pullback_restart(..., raw_bars=usable, benchmark_by_date=benchmark_by_date, market_trade_dates=market_trade_dates, suspended_dates=suspended_dates)`；在 `decision.plan_status == "OFFICIAL"` 时向动态 `plan.levels` 写入 `"chase_cap": decision.chase_price_cap`。
- **置信度**：高

### [F-02] [P1 / Major] 隔日买入预检（`execution_day > candidate_date`）以信号日 `candidate_date` 截断行情与日历，导致涨跌停基准价错用 `T-1` 收盘、除权复核退化为自身比对、3 交易日历有效期恒回退周末估算
- **文件与位置**：`ai-finance-backend/app/api/v1/strategy_operations.py:110-136, 172-180, 199-213` 与 `mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:2205-2232, 2408-2412`
- **证据与问题**：
  1. `strategy_operations.py:110-113` 调用 `fetch_order_preflight([stock_code], as_of=candidate_date, ...)`，将 `target` 固定为信号日 `T`（`candidate_date`）；
  2. 在 `market_tools.py:2215-2232` 中，`raw_recent = query_kline(code, end=target, limit=5)`，此时 `prev_close` 取自 `raw_recent[-2]`（即 **`T - 1` 收盘价**），`current_adj_factor` 取自 `raw_recent[-1]`（即 **`T` 当日复权因子**），且 `2408` 行在无显式锚点因子时令 `adj_factor_at_anchor = current_adj_factor`；
  3. 当用户在正常次日 `T + 1`（或 `T + 2`、`T + 3`）录入买单时：
     - A 股当日涨跌停基准价应为**执行日前一交易日收盘价**（`T + 1` 执行时应为 `T` 收盘价），当前代码却用 `T - 1` 收盘价计算 `limit_up/limit_down`；
     - 信号日至执行日的除权校验比对的是 `T` 日因子与 `T` 日因子，若 `T + 1` 发生除权送转，预检完全无法检出；
     - `market_trade_dates_list` 以 `end=target`（`candidate_date`）截断，导致 `strategy_operations.py:126` `max(cal_dates) >= execution_day` 在隔日执行（`execution_day > candidate_date`）时**恒为 `False`**，永远退回 `weekday() < 5` 的自然周估算，遇到国庆/春节长假会将节后第 1 个交易日误判为超过 3 交易日有效期！
- **触发场景**：任何 `execution_day > candidate_date` 的正常隔日（T+1 ~ T+3）买单预检与提交，尤其是信号日大涨后次日平开买入、跨节假日执行或执行日除权场景。
- **影响**：违反基线第 1/6 节价格尺度与执行复核要求——正常 T+1 买单可能因错用 T-1 涨停价被误拒，跨节假日有效买单被误判过期，而执行日真实除权却漏检放行！
- **修复建议**：为 MCP `get_order_preflight`（及 REST 路由、`mcp_client.fetch_order_preflight`）增加可选参数 `execution_date: date | None = None`；信号计划仍在 `as_of=candidate_date` 取证（记录 `adj_factor_at_anchor`），同时按 `execution_date`（缺省取库内最新交易日）返回包含 `execution_date` 的 `market_trade_dates`、执行日前一交易日未复权收盘价 `execution_prev_close`、执行日停牌状态及最新 `current_adj_factor`。
- **置信度**：高

### [F-03] [P1 / Major] `get_trend_pullback_candidates` 日批缓存读取硬编码 `limit=500` 截断全市场约 90% 标的，且动态池对缺失 `indicator_snapshot` 的入池标的静默丢弃
- **文件与位置**：`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:1833-1838, 3130-3134, 3379-3391`
- **证据与问题**：
  1. `run_strategy_daily`（`strategy_daily.py:96-100, 334`）对全市场沪深 A 股入池标的（约 4000–5000 只）逐只写入 `StrategyScoreSnapshot`；
  2. 但 `get_trend_pullback_candidates`（`market_tools.py:1833-1837`）查询当日缓存时硬编码 `limit=500`，仅读取前 500 条记录即统计 `evaluated`、`state_counts` 与 `watching`；`_strategy_candidate_pool`（`3133`）亦仅取 `max(100, hard_limit * 10)`（默认 `candidate_limit=20` 时仅查 200 条未过滤行，而 200 条中绝大部分为 `eligible=False` 的 `WAIT/PLATFORM` 行，极易把排在后面的 `eligible=True` 候选全部截断漏掉！）；
  3. 此外，动态扫描分支（`market_tools.py:3379-3390`）在 `len(snap_rows) >= 100` 时要求 `code in snap_by_code`，若当日 `indicator_snapshot` 部分落库（例如 ≥100 条但未跑完全市场），不在快照表中的入池股票被静默跳过，既未回退现算指标，也未写入 `warnings` 或 `coverage_gaps`。
- **触发场景**：① 全市场日批跑完后访问选股工作台（`persisted_daily_cache` 模式）；② 指标任务部分完成时触发动态扫描。
- **影响**：直接导致日批缓存模式下选股工作台漏掉 80%–95% 的全市场候选与观察态标的（甚至 `_strategy_candidate_pool` 前 200 行全为非 `eligible` 时返回 0 个可执行候选），违反基线第 1 节“不虚报覆盖、不静默漏标”红线。
- **修复建议**：① `_strategy_candidate_pool` 查询可执行候选时在仓储层按 `eligible=True` 过滤或将 `limit` 放开至全市场规模（如 `10000`）；`get_trend_pullback_candidates` 读取同版本当日全部快照统计 `state_counts` / `evaluated`，并对返回的 `watching` 列表按状态优先级 + 分数稳定排序后按合理上限切片并附总数说明；② `_dynamic_strategy_candidate_pool` 中不在 `snap_by_code` 的入池股票不应被 `code in snap_by_code` 直接过滤掉（无快照时继续走下方 `3397` 行的日线重算，或明确记入覆盖缺口告警）。
- **置信度**：高

### [F-04] [P1 / Major] Backend `/api/v1/trend-pullback/candidates` 未透传当前账户的 `strategy_overrides`，导致选股工作台候选与买入预检参数口径不一致
- **文件与位置**：`ai-finance-backend/app/api/v1/trend_pullback.py:33-44`（对比 `ai-finance-backend/app/api/v1/strategy_operations.py:82, 110-113`）
- **证据与问题**：
  - `strategy_operations.py:82` 通过 `_scoped_strategy_overrides(config, active_strategy)` 读取账户级策略覆盖参数并传给 MCP `fetch_order_preflight`；
  - 而 `trend_pullback.py:33-43` 虽然加载了账户 `cfg`，调用 `fetch_trend_pullback_candidates(as_of=as_of, candidate_limit=candidate_limit)` 时却完全丢弃了账户级 `strategy_overrides`。
- **触发场景**：用户在账户配置中设定或确认了 `trend_pullback_restart` 的参数覆盖后查看选股工作台并尝试预检/录入买单。
- **影响**：工作台列表按全局默认参数计算（如显示 `MISSING_CONFIRMED_RULE` 或不同 `rule_hash`），而买入预检按账户覆盖参数计算，产生结果分叉或 `409 规则哈希不一致`。
- **修复建议**：提取公共辅助函数获取账户对 `trend_pullback_restart` 的 `strategy_overrides`，经 `trend_pullback.py` → `mcp_client.fetch_trend_pullback_candidates` → MCP REST 路由完整透传（并核对 MCP REST `/api/screener/trend-pullback` 或对应端点是否正确解析 `strategy_overrides`）。
- **置信度**：高

### [F-05] [P1 / Major] `evaluate_pullback_restart` 命中最早期突破后一旦进入 `INVALID` / `EXPIRED` 即终止，吞没同一窗口后续发生的新一轮合格五组突破
- **文件与位置**：`mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_engine.py:888-923, 1004-1186`
- **证据与问题**：
  - 第 888–922 行在 `[search_start, n)` 内正向查找第一个 `passed_at_idx and score_at_idx == 10` 的日期后立即 `break`；
  - 若该早期突破在 `idx_end < n - 1` 触发放量阴线跌破 EMA50（`INVALID`）或止跌次日未触发（`EXPIRED`），状态机跳出循环并将当前日 `n - 1` 永久判定为旧突破的 `INVALID` / `EXPIRED`，完全忽略 `[idx_end + 1, n)` 期间可能重新形成的全新五组 10 分突破及新的回踩/止跌/再启动周期。
- **触发场景**：标的在观察窗口前段突破失败（`INVALID` 或 `EXPIRED`），随后经过修复在近期（甚至评估日当天 `n - 1`）再次达成五组 10 分有效突破。
- **影响**：漏报最新有效突破与新一轮再启动信号，状态停留于历史已终结周期。
- **修复建议**：当某轮 `breakout_idx` 在 `idx_end < n - 1` 进入终态（`INVALID` / `EXPIRED`）时，从 `idx_end + 1` 继续检索是否存在新的五组 10 分突破；若后续存在新突破则切换至新周期推进，仅当后续无新突破时保留最近一次终态结果。
- **置信度**：高

### [F-06] [P1 / Major] `strategy_daily._persist_decision` 构造 `TradePlan.breakout` 仍引用已删除的 `ma_order` 字段且用突破前高比较止跌确认价，导致正式计划落库后被 `_strategy_candidate_pool` 误过滤
- **文件与位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/strategy_daily.py:140-193`（下游读取：`application/market_data/market_tools.py:3163-3169`）
- **证据与问题**：
  - `strategy_daily.py:184-188` 读取 `decision.evidence.get("ma_order")`（V2.0 已移除该键，恒为 `None` → `ma_ok=False`）；
  - `strategy_daily.py:173-175` 计算 `price_ok = trigger_price > breakout_price`，而在 `RESTART` 下 `trigger_price` 为回踩止跌确认日高点 `confirm_high`，常低于原突破前高 `breakout_price`，导致 `price_ok=False`；
  - `strategy_daily.py:143` 的 `LevelBasis(level="risk", sources=["signal_low", "ma20", "atr14"])` 仍保留旧策略文案，与 V2.0 `signal_close - 2*ATR14` 不一致。
- **触发场景**：日批作业 `run_strategy_daily` 生成并落库正式 `RESTART` `TradePlan` 时。
- **影响**：持久化 `TradePlan` 中的 `breakout.ma_ok` / `price_ok` 与 `basis` 审计证据失真，破坏日终复盘与计划可追溯性。
- **修复建议**：在 `_persist_decision` 中将 `trend_pullback_restart` 的 `ma_ok` 改为读取 `bool((decision.evidence.get("breakout_evidence") or {}).get("ema_trend_passed"))`，`price_ok` 改为校验再启动收盘突破 `confirm_high`（`float(decision.evidence.get("close") or 0) > float(decision.evidence.get("confirm_high") or float("inf"))`），并修正 `LevelBasis.sources` 为真实 V2.0 口径。
- **置信度**：高

### [F-07] [P2 / Minor] 部分结构形态（杯柄、旗形）未输出右侧确认枢轴 `pivots`，圆弧底无枢轴回退分支可能写入未经右侧确认的低点日期
- **文件与位置**：`mcp-server-finance-data/src/mcp_server_finance_data/domain/indicators/kline_patterns.py:839-878, 991-998, 1033-1077`
- **证据与问题**：
  - `DOUBLE_BOTTOM`、`HEAD_AND_SHOULDERS_BOTTOM`、`ROUNDING_BOTTOM` 已输出带 `pivot_date` / `known_date` 的 `pivots`，但 `CUP_WITH_HANDLE` 与 `BULL_FLAG` 的 `pivots` 仍为空列表；
  - `_rounding_bottom` 第 991–998 行在 `pivot_records` 为空时直接取切片最小收盘索引构造 `selected_pivots`，未校验右侧确认条件。
- **触发场景**：读取结构形态局部高低点枢轴发生日与可知日元数据时。
- **影响**：形态仅作辅助解释证据（不计分、不作开仓门禁），但枢轴元数据一致性有局部缺口。
- **修复建议**：在 `_rounding_bottom` 无右侧确认枢轴时保持 `pivots=[]`（不伪造未经右侧确认的枢轴），并为杯柄/旗形补充已右侧确认的关键高低点记录。
- **置信度**：中

### [F-08] [P2 / Minor] 前端选股工作台列表与抽屉快捷“预检买单”未传 `shares`，触发 Backend 股数必填门禁而恒显示“预检阻断”
- **文件与位置**：`ai-finance-frontend/src/views/IndicatorScreenerView.vue:302-319`、`src/components/ScreenerCandidateDetail.vue:202-219`（对比 `ai-finance-backend/app/api/v1/strategy_operations.py:322-325`）
- **证据与问题**：
  - `runCandidatePreflight` 调用 `/strategy-operations/preflight` 时未传 `shares`；
  - Backend 第 323 行对 `shares is None` 固定附加原因 `"未填写正整数买入股数，当前仅完成计划级检查，不可作为账户可执行放行"` 并令 `executable=False`；
  - 前端列表和抽屉直接将 `!executable` 渲染为“预检阻断（Fail-Closed）”，导致快捷预检按钮在任何情况下都无法显示计划级通过。
- **触发场景**：用户在选股工作台表格行或右侧抽屉点击“预检买单 / 执行账户买入预检”时。
- **影响**：交互反馈误导用户以为策略或市场闸门阻断（实际买单录入弹窗 `CandidateOperationDialog.vue` 传了 `shares` 不受此影响）。
- **修复建议**：工作台快捷预检默认按最小交易单位 `shares: 100` 发起试算并在 UI 明确标注“按 100 股试算（实际下单须在录入弹窗按真实股数重新预检）”，或区分展示“计划级检查通过（待填股数）”与“风控阻断”。
- **置信度**：高

### [F-09] [P3 / Info] 前端遗留未引用的旧趋势池漏斗组件 `ScreenerFunnel.vue`，且 MCP 工作区存在任务前未同步的 `baseline_tools.json` 契约快照差异
- **文件与位置**：`ai-finance-frontend/src/components/ScreenerFunnel.vue:1-50`、`mcp-server-finance-data/tests/contract/test_mcp_migration.py:54`
- **证据与问题**：
  - `IndicatorScreenerView.vue` 移除旧趋势池后，`ScreenerFunnel.vue` 在全仓已无引用；
  - `mcp-server-finance-data` 工作区任务前已有改动在 `interfaces/mcp/toolsets/screening.py:106` 新增 `include_rejected: bool = False`，未同步 `tests/contract/baseline_tools.json`。
- **触发场景**：后续组件维护及全量运行 MCP 契约测试时。
- **影响**：非阻断维护性问题。
- **修复建议**：移除孤立的 `ScreenerFunnel.vue`（或文档说明保留用途）；确认 `get_trend_pool` 新参数保留后同步更新 `baseline_tools.json`。
- **置信度**：高

---

## 已检查维度与领域红线核查

- **职责边界与网络隔离（通过）**：前端仅通过 `src/api/backend.ts` 访问 `/app-api/*`，无直连 MCP 地址或内部密钥泄露；Backend `mcp_proxy.py` 维持服务端双凭证（`Bearer` + `X-Internal-API-Key`）与精确白名单，且已移除废弃的 `screener/trend-pool`。
- **规则不可变与历史兼容（通过）**：新增 `screening_v2.0.json` 与 `strategy_trend-pullback-restart-v2.1.json`，未篡改历史 `v1.0` / `trend-following` 规则文件，无破坏性 DDL 迁移。
- **五组硬筛选与防未来函数（局部需修 F-01 / F-05）**：单次评估内五组同日冻结、ADX 3 日增强仅作参考、RSI 50–60 阶段重叠、RS 端点严格对齐、零振幅返回 `None` 均已实现，但需修复 `F-01`（预检调用链漏传基准与未复权序列）与 `F-05`（早期突破终结后吞没后续新突破）。
- **未确认规则 Fail-Closed 与防误下单（通过）**：未确认转移/目标推导参数均置 `null` 并返回 `plan_status="MISSING_CONFIRMED_RULE"`、`eligible=False`；前端 `CandidateOperationDialog.vue` 监听账户/价格/股数/费用变化立即清空旧预检结果，无自动下单逻辑。
- **实盘价格尺度、涨跌停与有效期复核（需修 F-02）**：已使用 `Decimal("0.01")` 与 2R 校验，但跨日执行时 `get_order_preflight` 按 `candidate_date` 截断导致涨跌停基准价、除权因子与交易日历有效期错位（见 `F-02`）。
- **账户归属、事务锁与幂等（通过）**：Backend `strategy_operations.py` 通过 `get_current_user` + `_resolve_user_account` 校验归属，预检后 `session.rollback()` 并在 `record_operation` 内加锁复核余额与幂等键，未在数据库写事务内执行远程 MCP HTTP 调用。

---

## 待确认风险（UNKNOWN / 业务待决项）

1. **定量状态转换与目标价推导规则（`CONFIRMED FAIL-CLOSED`）**：基线第 7 节列出的回踩观察天数、回踩缩量上限、支撑容差、止跌定量细则、再启动量额阈值、追价 ATR 日期口径、权威目标价 `T` 推导公式及结构止损合成规则尚未由历史样本冻结确认；当前代码按默认安全策略置 `null` 并阻断正式计划生成，属预期行为，不计为代码缺陷。
2. **MCP 生产库全市场动态扫描耗时（`UNKNOWN`）**：静态代码无法断言生产 PostgreSQL 在无当日缓存时对 4000+ 标的逐只拉取 600 根日线的实际响应延迟（建议修复 `F-03` 时一并确认是否需要批量查询或依赖收盘日批落库）。

---

## 未执行验证声明与建议验证点

- **测试/编译/构建/打包/部署：未执行**（本阶段严格遵循 `code-review` 只读静态审查规范，未运行任何测试、构建或数据库命令）。
- **下一阶段修复后必跑验证清单**：
  1. **MCP**：新增回归用例覆盖 ① `get_order_preflight` 对跨日 `RESTART` 候选（突破在 `t-5`、再启动在 `t`、执行在 `t+1`）正确传入 `benchmark_by_date` / `raw_bars` / `execution_date` 并检出 `t+1` 除权与正确涨跌停基准价（`F-01`, `F-02`）；② 当日 `persisted_scores > 500` 条时 `get_trend_pullback_candidates` 不截断漏标（`F-03`）；③ 同一窗口内先 `INVALID`/`EXPIRED` 后再次出现五组 10 分新突破能正常识别新周期（`F-05`）；④ `run_strategy_daily` 持久化正式 `RESTART` 计划的 `breakout.ma_ok` 与 `price_ok` 为 `True`（`F-06`）。
  2. **Backend**：新增回归测试验证 `/api/v1/trend-pullback/candidates` 透传账户 `strategy_overrides`（`F-04`），以及跨节假日 `T+1..T+3` 预检使用包含 `execution_day` 的交易日历与 `T` 日昨收涨跌停价（`F-02`）。
  3. **Frontend**：验证工作台快捷预检试算提示（`F-08`），清理无引用的 `ScreenerFunnel.vue`（`F-09`），重新执行 `npm run typecheck && npm run build`。
  4. **三仓与 `specs` 文档同步**：同步更新接口参数说明（如 `get_order_preflight` 的 `execution_date` 与 `trend-pullback/candidates` 账户覆盖透传说明）。

