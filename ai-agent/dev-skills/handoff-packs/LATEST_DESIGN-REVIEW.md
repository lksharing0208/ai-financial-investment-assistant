# [Stage 2b 设计审查] DESIGN_REVIEW_PACK (`LATEST_DESIGN-REVIEW.md`)

> **任务**：`TASK-20261124-SCREENER-V2` · 按 11 月 26 日基线重构三仓选股
> **审查对象**：`.agents/handoff-packs/LATEST_DESIGN.md`（= `TASK-20261124-SCREENER-V2/02-design.md`，Gemini 于 2026-11-26 20:58 生成）
> **审查引擎**：Gemini（应用户要求“使用 gemini 评审设计”）
> **审查时间**：2026-11-26 21:05（Asia/Shanghai）
> **基线**：MCP `092c095` / Backend `2b31727` / Frontend `adadfc1` / specs `78aa64d`（均含既有未提交改动）

> [!WARNING]
> **独立性声明：同引擎自审，不算异构独立审查。**本设计由 Gemini（Engine G）编写，本次审查也由 Gemini 执行，不满足 `AGENTS.md` 中“G/C 异构交叉”的要求。本报告只能作为**作者自检**，不能作为设计门禁 PASS 的依据。进入实现前，需要 GPT（Engine C）独立审设计，或由用户明确书面豁免。

---

## 结论

**REVISE**（设计需修订后再进入实现）

## requires_human

`true`。以下三项需要用户决策：
1. 是否豁免异构独立审设计（见上方声明）；
2. 未确认参数采用方案 A（严格 Fail-Closed，本轮不产出可执行买入）还是方案 B（由用户给出参数）。此项沿用自上一轮计划，仍未决；
3. 现有账户的 `active_strategy_id`（存量为 `trend_following`）如何迁移。这属于交易配置变更（见 F5）。

---

## Findings

### F1 · P1 Major · 规则发布路径错误：中央规则覆盖本地文件，改动会被忽略或导致全链路 fail-closed
- **设计位置**：Phase 1 “[NEW] `screening_v2.0.json` & [MODIFY] `strategy_trend-pullback-restart.json`”，以及“清理 `screening_rules.py` 对旧字段的硬性依赖”。
- **证据**：
  - [settings.py L215-L245](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/settings.py#L215-L245)：`RuleSet.load(kind, version=None)` 会先读 Backend 中央生效规则（`get_active_rule`），读到后直接返回，不读本地 JSON。
  - [screening_rules.py L50-L72](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/screening/screening_rules.py#L50-L72)：中央规则必须包含 `relative_strength.stock_cross_section_top_fraction`、`require_industry_close_above_ema50`、`adx_direction.require_rising` 等字段，缺一个就抛 `ValueError`。
  - Backend 侧存在 `app/services/strategy_rule_service.py` 和 `app/api/v1/strategy_rules.py`（中央规则发布入口），设计中没有提到。
- **影响**：如果 Backend 存在生效的中央规则，只改本地 JSON 不会生效；如果在中央规则里删掉旧字段，`load_screening_config` 会报错，日批和候选池全部 fail-closed。
- **建议**：
  - 设计补充“规则发布路径”：本地归档文件与 Backend 中央规则各自如何发布、以什么新版本号发布、如何激活和回滚；
  - 同步修改 `load_screening_config` 的必填字段校验，使之与 V2.0 字段集一致；
  - 写明 Backend `strategy_rule_service` 的改动范围。
- **置信度**：高（已读源码）。

### F2 · P1 Major · 原地修改已发布规则文件，违反规则不可篡改的约束
- **设计位置**：Phase 1 “[MODIFY] `config/rules/strategy_trend-pullback-restart.json`”。
- **证据**：
  - `RuleSet` 的版本号取自文件名（[settings.py L247-L276](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/settings.py#L247-L276)），`STRATEGY_RULE_VERSIONS` 把策略固定映射到 `"trend-pullback-restart"`（[strategy_config.py L21-L24](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_config.py#L21-L24)）。
  - `project-rules.md` §2 规定：规则文件发布后不得原地篡改历史语义。
- **影响**：按版本名回放历史时会读到新内容和新 hash，历史评分/计划无法复现。
- **另一处冲突**：`screening_v1.0.json` 的 payload 已经声明 `"version": "screening-v2.0"`。设计中新建的 `screening_v2.0.json` 必须使用另一个声明版本（例如 `screening-v2.1-baseline`），否则两个文件的 `shared_screening_version` 相同、内容不同。另外，`latest_version` 按字典序选最新文件，新文件会自动取代旧文件成为默认版本，设计需要说明这是有意为之。
- **建议**：新建 `strategy_trend-pullback-restart-v2.1.json`（文件名和声明版本都用新值），更新 `STRATEGY_RULE_VERSIONS` 和所有显式写死版本名的 `rules.load("strategy", "trend-pullback-restart")` 调用（`strategy_engine.py` L354、`market_tools.py` L1806、`strategy_daily.py` L236 等）；旧文件保留不动，供历史回放使用。
- **置信度**：高。

### F3 · P1 Major · 交易计划价格尺度设计有误：用未复权序列算 ATR 会被除权扭曲
- **设计位置**：Phase 1 “`S₀ = raw_signal_close - 2 * raw_atr14`；`chase_price_cap = raw_confirm_high + 0.5 * raw_atr14`”，以及“`evaluate_pullback_restart` 接收 `raw_bars`”。
- **证据**：[core.py L70-L100](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/domain/indicators/core.py#L70-L100) 中，`prepare_qfq_bars` 把序列最后一根的复权因子归一为 1.0。因此，当序列截止到取证日 t 时，**前复权序列在 t 日的价格尺度就等于 t 日的未复权交易价**。
- **影响**：
  - 如果窗口内发生过除权，用未复权 OHLC 计算的 ATR14 会把除权跳空算进 TR，计划价位会出错。
  - 确认日和执行日之间如果发生除权，确认日按当时尺度冻结的 `confirm_high`、`S`、`T` 会与执行日的实际价格尺度不一致。
- **建议**：
  - 计划价位统一用“截至 t 的前复权序列”计算（数值上就是 t 日的未复权价尺度），并记录 `price_scale_anchor_date = t`、`adj_factor_at_anchor`；
  - Backend 预检时，如果执行日的复权因子与锚定日不同，一律 fail-closed（或经已确认的规则换算，并重新校验 2R）；
  - ≥3 元最低价改为直接使用 t 日未复权收盘价，设计中要写明它与前复权 t 日收盘价等价的前提。
- **置信度**：高。

### F4 · P1 Major · Backend 实盘复核依赖的数据字段和规则来源未核实，部分规则基线没有定义
- **设计位置**：Phase 2 第 2–3 点（涨跌停、跳空、停牌、交易日历有效期）。
- **证据**：
  - [market_tools.py L2092-L2300](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py#L2092-L2300) 中，`get_order_preflight` 目前不返回 `prev_close`、`board`、`is_suspended`、`limit_up/limit_down`、`market_trade_dates`。设计虽然列出这些字段，但没有核实数据库或数据源能否提供（UNKNOWN）。
  - 基线 §6 只写了“Backend 校验跳空、涨跌停、停牌、T+1”，**没有给出跳空的定量规则**。
  - 设计中的涨跌停“主板 ±10%、双创 ±20%”不完整：没有覆盖新股上市初期不设涨跌停、复牌首日、除权日以前收盘为基准等情形。
- **影响**：如果 Backend 自行硬编码涨跌停公式，可能误判；跳空规则没有来源，如果设计时临时编造，违反“禁止臆造”。
- **建议**：
  - 涨跌停价优先由 MCP 从数据源返回权威 `limit_up`/`limit_down`；数据缺失时 fail-closed（禁止买入），不在 Backend 内推算；
  - 跳空规则列为“待确认”。在用户确认之前，跳空检查只保留“拟成交价 ≤ 追价上限且 > 权威止损”这两条已有依据的约束，并在设计中明确写出；
  - 先核实相关表或字段存在，再写进契约，未核实的标为 `UNKNOWN`。
- **置信度**：高。

### F5 · P1 Major · 切换默认生效策略会影响存量账户，需要人工门禁和迁移方案
- **设计位置**：Phase 2 “默认生效策略统一切换为 `trend_pullback_restart`”。
- **证据**：[strategy_operations.py L81-L88](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/api/v1/strategy_operations.py#L81-L88) 中，买入策略必须等于账户配置的 `active_strategy_id`；`schemas/config.py` L38、`services/suggestions.py` 也都默认 `trend_following`。存量账户配置里很可能持久化了 `trend_following`。
- **影响**：MCP 停止产出 `trend_following` 后，存量账户的所有买入都会被拒（fail-closed 方向安全，但会造成不可用）。如果静默把这些账户改成新策略，就等于未经确认修改了账户交易配置，触碰资金/账户红线。
- **建议**：明确迁移策略：存量 `trend_following` 账户配置的处理方式（显式提示“策略已下线”并 fail-closed，或由用户确认后批量迁移）；修改默认值不得改写已持久化的配置；补充对应测试。此项需要用户决策。
- **置信度**：中高。

### F6 · P2 Minor（性能风险，可升级）· 删除动态池预筛后，在线请求可能超时
- **设计位置**：Phase 1 “移除 `len(snap_rows) >= 100` 时按 EMA 排列预筛”。
- **证据**：[market_tools.py L3256-L3280](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py#L3256-L3280) 中，删除预筛后每次请求都要对全市场约 5,000 只股票各查 600 根 K 线并重算；Backend 的 `fetch_trend_pullback_candidates` 超时只有 30 秒（[mcp_client.py L146](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-backend/app/services/mcp_client.py#L146)）。
- **建议**：在线路径只读日批落盘结果（`persisted_daily_cache`），动态全扫仅在有参数覆盖时使用，并加超时和 `partial` 质量标记；预筛改用符合基线的证券池硬条件（未复权价、20 日均额、≥130 根），不再依赖当日 EMA 排列。
- **置信度**：中。

### F7 · P2 Minor · 旧入口消费者清单不完整
- **证据**：仍引用 `trend_following` / `build_trend_pool` / `get_trend_pool` 的 MCP 文件还包括 `tools.py`、`report.py`、`stock_dimensions.py`、`daily_report.py`、`candidate_forward.py`（含迁移 `012_strategy_candidate_forward.sql`）、`watchlist.py`、`review_daily.py`、`toolsets/market_regime.py`、`toolsets/sectors.py`、`toolsets/indicators.py`、`registry.py`、`server.py`；另外还有 `scripts/daily_pipeline.py` 与 `infra/*.plist` 调度。
- **影响**：`project-rules.md` §4 要求删除旧工具或调度前核查生产调度、外部消费者和历史依赖。设计只列了一部分。
- **建议**：增加一张“旧入口处置表”，列出每个文件的处置方式（迁移 / 只读保留 / 下线），以及历史表 `strategy_candidate_forward` 的读取兼容方式。

### F8 · P2 Minor · 日批活跃跟踪不按规则版本过滤，新旧版本状态会混用
- **证据**：[strategy_daily.py L298-L307](file:///Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/mcp-server-finance-data/src/mcp_server_finance_data/jobs/strategy_daily.py#L298-L307) 中，`query_strategy_scores(limit=500)` 只按 `strategy_id` 过滤，不按 `rule_version` 过滤，也没有日期窗口。
- **建议**：活跃跟踪按新的 `rule_version` 和最近 N 个市场交易日过滤；旧版本状态不得推进新版本状态机。

### F9 · P3 Info · 测试清单缺少对既有失败测试的处置
- **证据**：`实施检查点.md` 记录修改前 MCP 有 5 个测试失败，其中包括“旧测试仍要求回踩策略禁用”。
- **建议**：任务卡中列出需要更新或删除的旧测试，以及更新理由。

---

## 待确认事项（用户 / 独立审查方）

| # | 事项 | 默认处理 |
|---|---|---|
| D1 | 方案 A / B（未确认参数与正式计划） | A：严格 Fail-Closed |
| D2 | 存量 `trend_following` 账户配置迁移 | 不自动改写；提示下线并阻断买入 |
| D3 | 跳空定量规则 | 列为待确认，不臆造 |
| D4 | 是否豁免异构独立审设计 | 不豁免，建议交 GPT |

## 设计覆盖情况

| 维度 | 状态 |
|---|---|
| 职责边界（Front 只展示 / Backend 管风控 / MCP 管数据） | ✅ 覆盖 |
| 时点与无未来函数（同日五组冻结、枢轴可知日、逐日前缀回放） | ✅ 覆盖 |
| 缺失 fail-closed、禁止填零 | ✅ 覆盖 |
| 规则版本发布与历史不可篡改 | ❌ F1 / F2 |
| 价格尺度与除权 | ❌ F3 |
| 实盘复核数据来源 | ⚠️ F4 |
| 账户配置迁移 | ❌ F5 |
| 事务、幂等、并发 | ✅ 沿用现有 `_lock_account`，设计一致 |
| 性能与可用性 | ⚠️ F6 |
| 旧入口下线核查 | ⚠️ F7 |
| 测试映射 | ✅ 边界清单完整，需补 F9 |

## 已落盘文件
- `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`
- `.agents/handoff-packs/TASK-20261124-SCREENER-V2/02b-design-review.md`
