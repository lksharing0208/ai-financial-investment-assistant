# [Stage 2 概要与详细设计总结文件] DESIGN_PACK (`LATEST_DESIGN.md`)

> **写入引擎**：`Gemini`
> **读取引擎**：`GPT`
> **生成时间**：`2026-11-26 20:58:05`

---

## 1. 任务与基线元信息

- **任务标识 (`task_id`)**：`TASK-20261124-SCREENER-V2`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`all`
- **设计目标 (`goal`)**：按11月26日基线重构三仓选股

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | `4e33b41` | 34 |
| `ai-finance-backend` | `main` | `2b31727` | `7b84c68` | 17 |
| `ai-finance-frontend` | `main` | `adadfc1` | `ee5c3d8` | 4 |
| `specs` | `main` | `78aa64d` | `16ec2bf` | 25 |

---

## 2. 项目核心红线

- **职责边界**：`ai-finance-frontend` 只负责展示交互；`ai-finance-backend` 负责用户/工作空间/账户/持仓/交易风控与统一入口；`mcp-server-finance-data` 只负责行情、指标、市场状态与确定性研究数据。
- **鉴权与网络隔离**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`，严禁直连 MCP 或泄露 MCP 内部密钥；Backend 服务端使用双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST。
- **数据确定性与时点**：行情/指标/策略必带交易日、截止时间、来源、质量状态与规则版本；缺失或过期数据必须 fail-closed（如 `insufficient_data`），严禁静默填零或伪造结论。
- **归属校验与风控**：用户/工作空间/账户/持仓归属必须由服务端上下文校验，严禁信任客户端传入的 `user_id`/`workspace_id`；不自动下单，不降低硬风控门禁。
- **实施顺序**：跨仓改动按 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序推进。

---

## 3. 详细设计正文

# TASK-20261124-SCREENER-V2 · 11 月 26 日基线三仓选股重构实施计划（Gemini 执行）

## Goal Description

本计划基于用户确认的《A 股实盘选股指标参数基线 V2.0》（[`参数基线.md`](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/.agents/handoff-packs/TASK-20261124-SCREENER-V2/20261126-baseline/参数基线.md)）及当前四仓真实工作树，以 **Gemini (Engine G)** 作为本任务唯一执行与代码写者（`execution_engine: gemini`），**GPT (Engine C)** 作为独立设计与代码盲审官（`review_engine: gpt`），完成 `mcp-server-finance-data → ai-finance-backend → ai-finance-frontend → specs` 全链路选股重构。

### 当前基线与既有工作树起点（`CONFIRMED`）

| 仓库 | 当前分支 | HEAD SHA | 工作树状态说明 |
|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | 含用户既有同步/质检改动 + 上一轮已完成的 RS 端点对齐初步改动（`core.py`、`candidate_backtest.py`、`test_core.py`） |
| `ai-finance-backend` | `main` | `2b31727` | 含用户既有改动 + 上一轮初步改动的 `app/api/v1/strategy_operations.py`（移除 `legacy_market_mocked`、引入 `Decimal` 0.01 分位与 2R 检查） |
| `ai-finance-frontend` | `main` | `adadfc1` | 含用户既有改动（已删 `TrendBoardsView.vue` / `TrendConditionsView.vue`，修改 `App.vue` / `SuggestionsView.vue`） |
| `specs` | `main` | `78aa64d` | 含用户既有文档及 `docs/TASK-20261124-SCREENER-V2/20261126-baseline/` 基线与检查点 |

> [!NOTE]
> 实施过程严格保留用户既有无关改动、历史行情/快照/评分/计划/成交记录，仅在选股生产链路、策略规则版本与契约范围内推进，严禁破坏性数据迁移。

### 核心架构与数据流

```mermaid
flowchart LR
    A["收盘日线 + 复权因子 + 市场交易日历"] --> B["MCP 数据质量 & 证券池<br/>(未复权≥3元, 20日均额≥1亿, ≥130根)"]
    B --> C["MCP 指标内核 (QFQ)<br/>(EMA/MA/ADX/RSI/MACD/ATR/OBV/BOLL/VMA50/RS端点对齐)"]
    C --> D["突破日冻结五组 10分制取证<br/>(同一日 G1~G5 全 PASS)"]
    D --> E["状态机 + K线形态<br/>(PLATFORM→BREAKOUT→PULLBACK→STOP_FALL→RESTART/EXPIRED/INVALID)"]
    E --> F["版本化候选 + 可选正式交易计划<br/>(未复权价尺 + tick 0.01 + 权威S/T)"]
    F --> G["Backend /api/v1/trend-pullback/candidates<br/>& /api/v1/strategy-operations"]
    G --> H["Backend 账户与实盘复核<br/>(权威计划/2R/追价/跳空/涨跌停/停牌/T+1/持仓/现金/幂等)"]
    H --> I["Frontend 选股台 / Dashboard / 建议 / 操作录入<br/>(仅展示服务端结果, 变更即失效旧预检)"]
```

---

## User Review Required

> [!IMPORTANT]
> **1. 引擎角色切换已保存**：按您指定的 `/plan 使用gemini 执行计划`，任务 `TASK-20261124-SCREENER-V2` 的引擎状态将更新为 `execution_engine: gemini`（勘探、规划、实现、修复）、`review_engine: gpt`（独立审设计、独立审代码）。在您批准本计划（及完成必要的 GPT 独立审设计）前，不修改任何业务仓库源码。

> [!WARNING]
> **2. 未经确认参数的默认 Fail-Closed 策略（直接影响是否产出可执行 `RESTART` 正式计划）**：
> 按照《参数基线.md》第 6–7 节与既有设计要求，以下参数目前属于**未经过用户确认的工程启发式默认值**：
> - 回踩窗口期限（旧默认 `2~8` 日）
> - 回踩缩量上限（旧默认 `VMA50 <= 0.8`）
> - 支撑接近/跌破容差（旧默认 `±0.5 ATR`）
> - 止跌确认定量条件（旧默认 `阳线且收盘位 >= 0.60`）
> - 再启动量能恢复阈值（旧默认 `VMA50 >= 1.5` & `额比20 >= 1.2`）
> - 追价上限所用的 ATR 日期（确认日 ATR vs 再启动信号日 ATR）
> - 权威目标价 `T` 的推导来源（严禁用拟成交价倒推必然满足 2R 的目标）
> - 结构止损合成规则（旧默认 `max(S₀, pullback_low - 0.5*ATR)`）
> - 逐 K 线形态细分比例/容差
>
> **默认方案（严守 Fail-Closed）**：移除上述未经确认的隐式门禁与启发式数值；无法定量的观察项展示 `待确认 (PENDING_RULE_CONFIRMATION)`；必要状态转换缺少已确认规则时停留在最近已证实状态（如 `PLATFORM` / `BREAKOUT`）并附明原因；若追价 ATR 日期或权威目标价 `T` 缺少已确认依据，则**不生成正式交易计划（`trade_plan: null` / `plan_status: "MISSING_CONFIRMED_RULE"`）**，Backend 与 Frontend 均 **Fail-Closed 禁止买入执行**。

> [!CAUTION]
> **3. 既有工作树上 GPT 已做的两处初步改动处理**：
> - `mcp-server-finance-data`: `core.py`、`candidate_backtest.py`、`tests/indicators/test_core.py`（RS 端点对齐）——方向符合基线，将在其基础上继续完善并补齐单元测试。
> - `ai-finance-backend`: `app/api/v1/strategy_operations.py`（已移除 `legacy_market_mocked` 并加入 `Decimal` 分位与 2R 检查）——将在其基础上继续补齐跳空/涨跌停/停牌/市场交易日历有效期/权威计划价格尺度校验，并同步修复受影响的旧测试 mock。

---

## Open Questions

> [!IMPORTANT]
> 请您在批准执行前确认以下 2 个关键决策（若不作额外指定，我将严格按**默认方案**执行）：
>
> 1. **未确认状态转换与正式交易计划规则**：
>    - **选项 A（默认 · 严格 Fail-Closed）**：严格按上述策略移除所有未经确认的工程启发式参数，未确认项标为“待确认”、缺失权威目标推导/追价 ATR 日期时不生成正式计划并阻断买入，直至后续历史样本验证并确认参数后再开启正式计划生成。
>    - **选项 B（现在直接确认定量参数）**：如果您希望本轮即跑通完整的 `BREAKOUT → PULLBACK → STOP_FALL → RESTART` 正式交易计划链路，请直接给出您确认的：
>      - 追价上限 ATR 日期口径（确认日 ATR / 信号日 ATR）
>      - 权威目标价 `T` 推导公式（例如基于前高阻力/波幅/固定信号日收盘基准 `S₀ + k*R`，而非拟成交价倒推）
>      - 是否沿用或调整回踩天数、缩量比、支撑容差、止跌定量条件、再启动量额阈值。
> 2. **实施前是否先走一轮 GPT 独立审设计（`【双引擎:审设计】`）**：
>    - 本次 `/plan` 已同步生成给 GPT 的设计审查接力文件；您可选择**先交 GPT 审设计**再让我实施，或**直接批准由 Gemini 实施**并在完成后统一交 GPT 对真实 `git diff` 做独立盲审。

---

## Proposed Changes

严格按跨仓依赖顺序推进：**`mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs`**。

---

### Phase 1: `mcp-server-finance-data`（规则源、数据质量、指标、形态、状态机与统一入口）

#### [NEW] `config/rules/screening_v2.0.json` & [MODIFY] `config/rules/strategy_trend-pullback-restart.json`
- 新增/升级为 V2.0 基线规则版本（如 `screening-v2.0-baseline` 与 `trend-pullback-restart-v2.1`），通过全新 `rule_version` 与 `effective_strategy_rule_hash` 隔离缓存与持久化结果，确保历史快照/评分/计划/成交按原版本只读可追溯。
- 移除未经确认的旧门禁配置（横截面 RS 前 30%、行业收盘 > EMA50、旧 `require_adx_rising: true`、`pullback_min_days/max_days`、`pullback_volume_max_ratio`、`pullback_shock_volume_ratio`、`pullback_shock_body_pct`、`max_ma20_deviation_atr`、`soft_score_min`、`trailing_*_buffer_atr` 等；若选项 B 确认则显式版本化入参）。
- 将 `strategy_trend-following.json` 标记为 `deprecated` / 退出生产选股注册与日批路径。

#### [MODIFY] [universe.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/securities/universe.py) & [screening_rules.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/screening/screening_rules.py)
- 证券池过滤先于技术评分：
  - 排除 ST、*ST、退市证券、北交所（`4/8/920` 等非沪深 A 股）。
  - 区分**原始未复权日线**与**前复权（QFQ）日线**：使用信号日**未复权收盘价 ≥ 3.0 元/股**，禁止用前复权价替代！
  - 流动性门槛：含当日的最近 20 根有效日线日均成交额 `≥ 100,000,000` 元人民币（单位统一校验，缺失 fail-closed）。
  - 入池有效日线 `≥ 130` 根；同时在指标级分别判定 `EMA200 上行 ≥ 220 根`、`MA250 ≥ 250 根`，返回覆盖范围统计（`total_securities`, `eligible_universe`, `excluded_by_reason`, `coverage_gaps`）。
- 交易日历集成：区分市场休市 (`market_closed`)、标的停牌 (`suspended`)、行情缺报 (`missing_bar`)，明确保留各自原因。
- 清理 `screening_rules.py` 中对旧 `stock_cross_section_top_fraction` / `require_industry_close_above_ema50` / `require_rising: true` 的硬性依赖。

#### [MODIFY] [core.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/domain/indicators/core.py) & [compute_indicators.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/jobs/compute_indicators.py)
- **周线 EMA20 短周收官修正**：`compute_indicators()` 增加可选参数 `calendar_dates: Sequence[date] | None = None` 并透传至 `weekly_closes(bars, completed_only=True, calendar_dates=calendar_dates)`，在 `compute_indicators.py`、`strategy_daily.py`、`market_tools.py` 中传入市场交易日历，准确识别节假日短周收官。
- **RS 端点对齐完善**：基于当前工作树已有的 `aligned_rs_levels` + `rs_return`，确保当 `bars[-1]` 或 `bars[-1-N]` 任一端点在沪深300（`000300.SH`）缺报时，该周期返回 `None` 并记录 `rs_20d_missing_reason` / `rs_60d_missing_reason`，互不串扰；严禁位置偏移。
- **RSI14 阶段化观察区间（保留 50–60 重叠）**：在 `IndicatorSnapshot` 中增加结构化字段 `rsi14_in_breakout_zone` (`50 <= rsi14 <= 75`) 与 `rsi14_in_pullback_zone` (`40 <= rsi14 <= 60`)，消除原先 `[40, 50)` 与 `[50, 75]` 互斥截断；旧 `rsi14_zone` 标注阶段语义或 `overlap_breakout_pullback`。
- **分母窗口与日期显式取证**：记录 `volume_ratio50`（前 50 有效日均值，排除 t）、`amount_ratio20`（前 20 有效日均额，排除 t）、`avg_amount_20d`（含 t 的 20 有效日均额）及各自窗口起止日；分母为 0 或数据无效时严格返回 `None` 及缺失原因。
- **除权/缺复权因子 fail-closed**：`prepare_qfq_bars` 保持对缺失/非正/非有限复权因子抛出明确异常并在上层转结构化缺失原因，严禁静默按 `1.0` 替代；验证复权因子变化时同一取证日的前复权序列与未复权交易价尺度隔离。

#### [MODIFY] [kline_patterns.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/domain/indicators/kline_patterns.py)
- **零振幅严格缺失**：`Range == 0` 时所有比例和 `close_position` 为 `None`，所有依赖比例的形态返回 `status="insufficient_data"`，清理多根形态中 `(g0["body_ratio"] or 0.0)` 类隐式填零写法！
- **多根形态逐日比例映射**：在 `_detect_multi_bar_patterns` 中为每根参与 K 线输出 `bar_geometries: [{trade_date, body_ratio, upper_shadow_ratio, lower_shadow_ratio, close_position}, ...]`，关联具体 K 线日期；将 `HARAMI` 分类修正为 `multi_neutral`。
- **枢轴发生日与可知日分离（防未来函数）**：改造 `_right_confirmed_troughs` 及高点枢轴查找，返回 `{pivot_index, pivot_date, known_date, price}`（其中 `known_date = bars[pivot_idx + right].trade_date`）；所有结构形态（平台整理、杯柄、上涨旗形、VCP、双底、头肩底、圆弧底）只消费 `known_date <= as_of` 的枢轴，并把 `pivots`（含 `pivot_date` 与 `known_date`）与 `confirm_date` 写入形态输出；确保逐日前缀回放时追加后续 K 线绝不把后确认的枢轴写回早期可见结果。
- **未确认形态容差显式标注**：对依赖未在基线中冻结细则容差的形态标注 `rule_confirmation_status` / 参数版本，且严格保持 `role: "supporting_evidence_not_entry_gate"`，永不补分。

#### [MODIFY] [strategy_engine.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_engine.py) & [strategy_config.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_config.py) & [indicator_checks.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/indicators/indicator_checks.py)
- **突破日冻结五组 10 分制取证**：
  - `evaluate_pullback_restart` 接收 `raw_bars`（未复权，用于 ≥3 元最低价与可执行价格尺度）、`qfq_bars`（前复权，用于技术指标与结构）、`benchmark_by_date`（沪深300收盘映射，用于逐日端点对齐 RS）、`market_trade_dates`（市场交易日历）及 `calendar_bar_status`（区分停牌 vs 缺报）。
  - 为每个候选日 `idx` 独立计算截至 `idx` 的完整五组结构化证据 `ScoreGroupEvidence`：
    ```python
    {
        "group_key": "trend_structure" | "trend_strength" | "volume_amount" | "relative_strength" | "breakout_quality",
        "label": str,
        "evidence_date": str,          # 严格等于取证日 dates[idx]
        "observed": dict[str, Any],    # 实际观测值（含辅助参考如 adx_delta_3d、adx_rising_3d、is_bullish）
        "threshold": dict[str, Any],   # 基线阈值
        "status": "PASS" | "FAIL" | "MISSING",
        "score": 0 | 2,                # 仅 PASS 得 2 分，FAIL/MISSING 均得 0 分
        "missing_reason": str | None,
    }
    ```
  - **G2 趋势强度修正**：硬条件严格为 `ADX14 >= 20 且 +DI14 > -DI14`；`ADX14(t) - ADX14(t-3) > 0.05` 记录在 `observed.adx_rising_3d` 作参考证据，**不作为硬门禁扣分**。
  - **严格边界**：
    - 最低股价：未复权 `close >= 3.0`；流动性：含当日 20 日均额 `>= 1e8`；
    - 突破质量：`close > prior_high`（相等即失败，不放行！），`close_position >= 0.60`（零振幅为 `MISSING`）；
    - 量额：`volume_ratio50 >= 1.5`（恰好 `1.5` 通过；`>= 2.0` 标强势）、`amount_ratio20 >= 1.2`；
    - 相对基准：`rs_20d > 0.0` 且 `rs_60d > 0.03`（恰好 `3%` 即 `0.03` **不通过**！）；
    - 长度边界：`129/130`（入池）、`219/220`（EMA200 上行）、`249/250`（MA250）。
  - **突破事件冻结**：仅当同一日 `idx` 五组全部 `PASS`（总分 `10`）时，冻结 `breakout_event`（`breakout_date`, `breakout_level`, `breakout_close`, `score_groups`, `rule_version`, `rule_hash`）。后续交易日即使当日指标缺失或缩量，也**不得覆盖或改写**已冻结的突破日五组证据与得分；当日独立输出 `current_day_review`（当日量价、趋势、RSI 按阶段观察区间、风控与失效检查）。
- **状态机与未确认规则处理**：
  - `PLATFORM`（15–40 有效日、振幅 `<= 15%`，突破前计算截止 `t-1`）→ `BREAKOUT`（同日五组全 PASS）。
  - 后续回踩/止跌/再启动：
    - 若按默认方案（未确认定量阈值移除）：输出回撤幅度观测（是否处于 `5%~15%`）、与 EMA20/EMA50/原突破位距离观测、量能与形态观测，并在 `pending_confirmations` 中列出待确认项；必要状态转换缺少已确认定量规则时，保留最近已证实状态（`BREAKOUT` / `PLATFORM`）并说明原因。
    - 无论选项 A 或 B，**失效与到期规则严格执行**：放量阴线跌破 EMA50、跌破关键支撑、结构破坏、或止跌确认后次一市场交易日**未触发 / 停牌 / 缺报**时，分别输出明确原因（`next_session_not_triggered` / `next_session_suspended` / `next_session_missing_bar`），触发资格到期且绝不顺延。
- **正式交易计划与未复权价格尺度**：
  - 基础止损 `S₀ = raw_signal_close - 2 * raw_atr14`（统一到可执行未复权尺度，`price_scale: "unadjusted"`, `tick_size: "0.01"`）。
  - 追价上限 `chase_price_cap = raw_confirm_high + 0.5 * raw_atr14`。
  - **禁止**用拟成交价倒推必然满足 2R 的目标，**禁止**未经确认的结构止损抬高合成。
  - 若追价 ATR 日期或权威目标价 `T` 推导无已确认依据，明确返回 `trade_plan: null`、`plan_status: "MISSING_CONFIRMED_RULE"`、`plan_missing_reasons: [...]`，`eligible: False`（禁止执行）。
- **重构 `pullback_restart_indicator_checks`**：彻底删除旧 MA5/10/20/30/60 排列与 `volume_ratio20` / `soft_checks` 代码，改为直接映射 V2.0 突破日五组证据 + 状态时间线 + 当日复核。

#### [MODIFY] [strategy_daily.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/jobs/strategy_daily.py), [market_tools.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py), [app.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/interfaces/rest/app.py), [screening.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/interfaces/mcp/toolsets/screening.py), [candidate_backtest.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/research/candidate_backtest.py)
- **生产路径统一**：
  - `strategy_daily.py`：移除对旧 `build_trend_pool` 横截面 RS 80% 覆盖门禁的强阻断、移除 `trend_following` 生产写入，统一使用 V2.0 证券池 + 活跃状态跟踪标的执行 `evaluate_pullback_restart`；传入未复权日线、前复权日线、沪深300与市场交易日历；缺失计划时只落盘评分/状态快照、不写伪造的 `TradePlan`。
  - `market_tools.py`：
    - `_dynamic_strategy_candidate_pool`：移除 `len(snap_rows) >= 100` 时按当日 `EMA20>EMA50>EMA200` 预筛的错误捷径（避免漏掉处于回踩/失效/已冻结突破的标的），并不再丢弃带 `missing` 或 `EXPIRED/INVALID` 的观察记录；返回完整 `candidates`、`watching`、`state_counts`、`universe_coverage`、`pending_confirmations`、`data_quality`。
    - `get_trend_pullback_candidates`、`get_order_preflight`、`get_dashboard_overview`、`get_operation_opportunities`、`get_premarket_overview` 全部统一切换到 V2.0 `trend_pullback_restart` 引擎与规则版本。
    - `get_order_preflight` 返回的计划明确携带 `plan_status`、`price_scale`、`tick_size`、`prev_close`、`board`（主板/创业板/科创板）、`is_suspended`、`market_trade_dates` 等供 Backend 做完整实盘风控复核。
  - 在三仓消费者迁移完成后，下线旧 `trend_pool` 生产入口（保留只读历史表读取接口以确保旧快照/旧成交可查）。
  - `candidate_backtest.py`：逐日前缀回放同步使用 `calendar_dates`、`aligned_rs_levels` + `rs_return`、V2.0 `evaluate_pullback_restart` 及 `RESTART` 信号（原 L448 仅判断 `decision.signal == "BREAKOUT"`），确保历史回放无前视偏差。

---

### Phase 2: `ai-finance-backend`（候选透传、实盘账户复核与旧入口退出）

#### [MODIFY] [trend_pullback.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/api/v1/trend_pullback.py) & [mcp_client.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/mcp_client.py)
- 复用 `GET /api/v1/trend-pullback/candidates`，透传 MCP 返回的 V2.0 `candidates`、`watching`、`state_counts`、`universe_coverage`、`pending_confirmations`、`data_quality`、规则版本与哈希，同时附加当前账户关联的 `active_strategy_id`、`execution_enabled` 与正式 `market_gate`。
- 保持双凭证（`Authorization: Bearer` + `X-Internal-API-Key`）与 fail-closed 策略。

#### [MODIFY] [strategy_operations.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/api/v1/strategy_operations.py) & [strategy_operation.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/strategy_operation.py)
- 在已有 `Decimal` 分位与 2R 校验基础上补齐全部生产级实盘复核：
  1. **正式计划与尺幅校验**：要求 `plan_status == "OFFICIAL"`、`price_scale == "unadjusted"`、`tick_size == "0.01"`，且 `plan_id` / `rule_hash` / `rule_version` 均非空并严格一致；若权威计划缺失（含未确认规则导致的缺失），直接 fail-closed 拒绝（HTTP 422 / `executable: false`）。
  2. **2R 与追价上限精确复算**：使用 `Decimal` 按拟成交价 `E`（必须为 `0.01` 元整数倍）与权威 `S`, `T`, `chase_cap` 精确校验：
     - `S < E < T`
     - `(T - E) >= 2 * (E - S)`（严禁拟成交价变动跌破 2R 时放行！）
     - `E <= chase_price_cap`
  3. **A 股交易限制复核**：
     - **停牌检查**：若 MCP 预检标明标的停牌或行情缺报，直接拒绝买入。
     - **涨跌停价检查**：依据 `prev_close` 与板块涨跌幅限制（主板 ±10%、创业板/科创板 ±20%，四舍五入至分位），拒绝超出涨跌停范围的拟成交价（买入涨停封板/超涨跌停均按规则阻断或校验）。
     - **跳空风险检查**：校验拟成交价相对信号日收盘/参考价的跳空与追价上限边界。
     - **市场交易日历有效期**：使用 MCP 返回的 `market_trade_dates` 校验候选日期至成交日期的有效交易日间隔（替代仅按 `weekday() < 5` 忽略节假日的粗糙逻辑），且信号日 15:00 前不可用于当日买入。
     - **T+1 约束**：卖出/止盈/止损继续保持 `_lock_account` 内 `refresh_available_shares` 严格校验。
  4. **创建操作强一致性**：`create_operation` 中校验客户端传入的 `plan_id`、`rule_hash`、`rule_version` 均非空且与最新预检权威值完全一致（冲突返 409），保持 `_lock_account` 事务内二次校验现金、持仓数、开放风险与幂等键。

#### [MODIFY] [decision_loader.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/decision_loader.py), [suggestions.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/suggestions.py), [config.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/schemas/config.py), [strategy_config.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/strategy_config.py), [mcp_proxy.py](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/api/v1/mcp_proxy.py)
- 默认生效策略统一切换为 `trend_pullback_restart`；Dashboard、操作建议页与选股台共享同一份 V2.0 候选与证据口径。
- 前端全部迁移完成后，从 `mcp_proxy.py` 白名单移除已废弃的 `screener/trend-pool`（并保留历史成交/持仓读取兼容性）。

---

### Phase 3: `ai-finance-frontend`（选股台重构、预检失效联动与旧池清理）

#### [MODIFY] [types.ts](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/api/types.ts) & [backend.ts](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/api/backend.ts)
- 扩展 `TrendPullbackCandidatesResponse`、`DashboardCandidate` 及相关类型：
  - 新增 `watching?: DashboardCandidate[]`、`state_counts?: Record<string, number>`、`universe_coverage?: UniverseCoverage`、`pending_confirmations?: PendingConfirmation[]`。
  - 候选明细补充 `state`、`state_reason`、`event_dates`、`breakout_evidence`（含 `score_groups` 突破日五组明细）、`current_day_review`、`plan_status`、`price_scale`、`tick_size`、`plan_missing_reasons`。
- 清理 `backend.ts` 中废弃的 `marketTrendPool` 调用（确认无消费者残留），所有选股数据经 `src/api/backend.ts` 访问 `/app-api/v1/*`。

#### [MODIFY] [IndicatorScreenerView.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/views/IndicatorScreenerView.vue)
- 移除旧“全市场趋势池与淘汰诊断” Tab 及 `poolRequireIndustry` / `poolRequireRs` / `poolIncludeRejected` 开关，彻底退出 `marketTrendPool`。
- 改用 `backendApi.trendPullbackCandidates()` + `backendApi.dashboard()` 驱动选股台：
  - 顶部展示证券池覆盖范围（覆盖数/排除明细/缺口告警）、V2.0 规则版本与哈希、市场总闸门状态；
  - 状态分组筛选（`全部 / 可执行(RESTART) / 止跌确认(STOP_FALL) / 健康回踩(PULLBACK) / 有效突破(BREAKOUT) / 平台观察(PLATFORM) / 失效或过期 / 数据缺失`）；
  - 明确区分“正常 / 缺失 / 待确认 / 过期 / 失效”视觉标签，绝不将缺失值渲染为 `0`。

#### [MODIFY] [ScreenerCandidateDetail.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/components/ScreenerCandidateDetail.vue), [PullbackCandidatePool.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/components/PullbackCandidatePool.vue), [CandidateOperationDialog.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/components/CandidateOperationDialog.vue)
- **详情抽屉 (`ScreenerCandidateDetail.vue`)**：
  - 分区展示：① 状态时间线（平台起止 → 突破日 → 回踩日 → 止跌确认日 → 再启动/到期/失效日）；② **突破日冻结五组证据表**（组别、证据日期、实测值、阈值、PASS/FAIL/MISSING、得分、缺失原因）；③ **当日复核结果**（当日量价、趋势、RSI 阶段区间、辅助指标 MACD/OBV/BOLL、K 线形态及枢轴发生日/可知日）；④ 权威交易计划与账户预检（若计划缺失或待确认，明确提示禁止执行且禁用买入）。
- **候选池组件 (`PullbackCandidatePool.vue`)**：
  - 更新信号标签映射（补全 `PLATFORM / BREAKOUT / PULLBACK / STOP_FALL / RESTART / EXPIRED / INVALID`），移除指向已删除 `/trend-conditions` 页面的死链接，展示 `watching` 数量与状态分布，严禁前端拼装价格。
- **操作录入与预检联动 (`CandidateOperationDialog.vue` & 选股台预检)**：
  - 在录入买入前支持显式账户级预检；**监听账户、股数 (`shares`)、拟成交价 (`price`) 或操作类型变化，一旦变更立即清空旧预检结果（使其失效）**，必须重新调用服务端 `preflightStrategyOperation` 且返回 `executable === true` 后方可提交买入。
  - 若候选无权威正式计划（`!plan_id || plan_status !== 'OFFICIAL'`），直接禁用买入操作。

#### [MODIFY] [DashboardView.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/views/DashboardView.vue) & [SuggestionsView.vue](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/src/views/SuggestionsView.vue)
- 核对并同步 Dashboard 与操作建议页中对候选字段、策略名称与状态标签的展示，移除旧 `trend_following` / `trend-pool` 残留假设；清理无用组件 `ScreenerFunnel.vue`（若仅服务旧趋势池且无其他引用）。

---

### Phase 4: `specs` 与三仓文档同步

#### [MODIFY] 三仓 `README.md` & `specs/docs/TASK-20261124-SCREENER-V2/`
- 更新 `mcp-server-finance-data/README.md`、`ai-finance-backend/README.md`、`ai-finance-frontend/README.md` 及 `specs` 下接口契约 JSON Schema、代表性样例（覆盖正常、缺失、待确认、过期、失效 5 类场景）与基线映射表（基线条文 ↔ 实现位置 ↔ 测试用例）。
- 保留历史版本文档与数据结构兼容性说明，不做破坏性迁移。

---

## Verification Plan

### Automated Tests（逐项映射基线条文）

1. **`mcp-server-finance-data`**：
   - 命令：`./.venv/bin/python -m pytest tests/indicators/ tests/test_strategy_engine.py tests/unit/test_universe_and_screener.py -q`（及全量 `./.venv/bin/pytest -q`）
   - 命令：`./.venv/bin/mcp-server-finance-data mcp --sqlite :memory: --source fixture --toolsets all --read-only --list-tools`
   - 必测边界用例清单：
     - **历史长度边界**：`129/130` 根入池边界、`219/220` 根 EMA200 上行边界、`249/250` 根 MA250 边界；
     - **证券池与价格尺幅**：未复权收盘 `2.99` vs `3.00` 元（前复权价不同情况下仍按未复权判）、含当日 20 日均额 `99,999,999` vs `100,000,000` 元、排除 ST/*ST/退市/北交所；
     - **五组边界**：前 20 日高点相等（`close == prior_high` 必失败）、`close_position == 0.60` vs `0.599`、`volume_ratio50 == 1.5` 通过、`RS60 == 0.03` 失败（严格 `>`）、`ADX14 == 20` 且 `+DI > -DI` 即使 `ADX` 未上升也通过（`adx_rising_3d` 仅作参考）；
     - **缺失与异常 fail-closed**：零振幅 (`Range == 0`) 比例返回 `None`、沪深300 起点/终点缺报（RS20 与 RS60 互不串扰）、缺复权因子、除权日价格尺幅一致性、节假日短周周线收官；
     - **状态机与到期**：止跌确认次一市场交易日**未触发** / **停牌** / **缺报**分别到期且带不同原因；放量阴线跌破 EMA50 立即 `INVALID`；
     - **逐日前缀回放不变性**：对同一序列从 `t_0` 到 `t_n` 逐日截断回放，断言历史已冻结突破日五组证据、状态日期及 K 线形态枢轴可知日（`known_date`）在追加后续 K 线后完全不变（零未来函数）；
     - **历史兼容**：抽查旧版本快照/评分/计划按原版本只读读取。

2. **`ai-finance-backend`**：
   - 命令：`./.venv/bin/python -m pytest tests/test_strategy_operations.py tests/test_trend_pullback.py tests/test_dashboard.py tests/test_mcp_proxy.py tests/test_suggestions.py -q`（及全量 `./.venv/bin/pytest -q`）
   - 必测用例：
     - 权威正式计划缺失 / `plan_status != OFFICIAL` / `price_scale != unadjusted` 永不放行；
     - 拟成交价变动导致 `(T - E) / (E - S) < 2`（含边界 `1.9999R` 与 `0.01` 分位非整倍）必拒绝；
     - 拟成交价超出追价上限、超出涨跌停价、标的停牌、市场交易日历超期、信号日 15:00 前买入必拒绝；
     - 版本/哈希/计划 ID 不一致返回 `409`；同账户并发买入与幂等键重放保持账本精确一致；T+1 卖出阻断；旧历史成交读取正常。

3. **`ai-finance-frontend`**：
   - 命令：`npm run typecheck`、`npm run build`
   - 必查项：
     - 确认前端无任何直连 MCP URL/密钥、无前端指标/风控计算；
     - 确认旧趋势池入口与死链接已清理，五类状态（正常、缺失、待确认、过期、失效）均可正确渲染。

### Manual Verification & Dual-Engine Handoff
1. 在本地三仓服务连通场景下（或记录缺少环境时的未执行项），抽查：
   - 选股工作台加载 `GET /api/v1/trend-pullback/candidates` 与状态筛选；
   - 切换账户 / 修改股数 / 修改拟成交价时，已通过的预检徽章立即清空失效并要求重新预检；
   - 正式计划缺失/待确认标的的买入按钮处于阻断态。
2. 全部实现与验证完成后，运行 `./.agents/gen-handoff-pack.sh code-review --task "TASK-20261124-SCREENER-V2" --copy` 输出四仓真实 `git diff` 至 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`，交由 **GPT (Engine C)** 执行独立红队盲审（`【双引擎:审代码】`）。

