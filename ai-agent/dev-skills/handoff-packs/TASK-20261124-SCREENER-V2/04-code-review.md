# [Stage 4 代码实现总结与独立盲审文件] CODE_REVIEW_PACK (`LATEST_CODE-REVIEW.md`)

> **写入引擎**：`Gemini`
> **读取引擎**：`GPT`
> **生成时间**：`2026-11-26 22:58:56`
> **检测到变更文件数**：`120`

---

## 1. 任务目标与实现总结（审查基准）

- **任务标识 (`task_id`)**：`TASK-20261124-SCREENER-V2`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **涉及模块 (`module`)**：`all`
- **本次改动目标 (`goal`)**：审查下方 git diff 的业务正确性、安全性、数据一致性与契约兼容性
- **设计参考 (`design`)**：`.agents/handoff-packs/LATEST_DESIGN.md`
- **验收标准 (`acceptance`)**：无 Blocker/Major (P0/P1) 缺陷；边界条件、异常路径、权限隔离与三仓契约完全对齐

### 实现方总结说明
# TASK-20261124-SCREENER-V2 · 评审修复收口与复审交付记录

- **任务标识**：`TASK-20261124-SCREENER-V2`
- **执行/修复引擎**：Gemini（Engine G，唯一代码写者）
- **待复审引擎**：ChatGPT（Engine C，独立复审官；本轮未自评 `code-review PASS`）
- **修复依据**：`.agents/handoff-packs/LATEST_FIX.md`（归档：`.agents/handoff-packs/TASK-20261124-SCREENER-V2/05-fix.md`）

## 1. 评审 Findings 逐条修复对照表

| 编号 | 等级 | 状态 | 修复落盘路径与关键改动 | 回归测试证据 |
|---|---|---|---|---|
| **F-01** | P1 | **已修复** | `mcp-server-finance-data/.../application/screening/stock_dimensions.py`：`build_codes_analysis` 与 `build_stock_analysis` 统一查询并传入 `market_trade_dates`、`benchmark_by_date`、`raw_bars=usable`、`suspended_dates` 至 `compute_indicators` 与 `evaluate_pullback_restart`；动态 `plan.levels` 补齐 `chase_cap` 且仅在 `plan_status == "OFFICIAL"` 时输出可执行价位 | `tests/test_screener_v2_baseline.py::test_f01_f02_order_preflight_execution_date_prev_close_exdiv_and_calendar` |
| **F-02** | P1 | **已修复** | `mcp-server-finance-data/.../application/market_data/market_tools.py`、`interfaces/rest/app.py`、`ai-finance-backend/app/services/mcp_client.py`、`app/api/v1/strategy_operations.py`：为 `get_order_preflight` 新增 `execution_date` 参数，Backend 透传 `execution_day`；MCP 返回截至 `max(target, execution_date)` 的市场交易日历、执行日前一交易日未复权收盘价 `prev_close` 及截至执行日的最新 `current_adj_factor`，与信号日 `adj_factor_at_anchor` 分离校验除权 | `tests/test_screener_v2_baseline.py::test_f01_f02_order_preflight_execution_date_prev_close_exdiv_and_calendar`<br>`ai-finance-backend/tests/test_strategy_operations.py::test_preflight_passes_execution_date_and_uses_holiday_calendar` |
| **F-03** | P1 | **已修复** | `mcp-server-finance-data/.../infrastructure/db/repository.py`、`application/market_data/market_tools.py`：`query_strategy_scores` 上限提升至 `10000` 并新增 `eligible_only` 过滤；`get_trend_pullback_candidates` 按全市场读取当日同版本快照，返回全量 `state_counts` 与 `stats.watching`（排序后切片返回 `watching` 并新增 `watching_returned`）；`_strategy_candidate_pool` 直接按 `eligible_only=True` 查询；`_dynamic_strategy_candidate_pool` 不再静默丢弃缺失 `indicator_snapshot` 的入池股票 | `tests/test_screener_v2_baseline.py::test_f03_persisted_daily_cache_does_not_truncate_over_500_rows` |
| **F-04** | P1 | **已修复** | `ai-finance-backend/app/api/v1/trend_pullback.py`：提取当前账户对 `trend_pullback_restart` 的 `strategy_overrides` 并透传给 `fetch_trend_pullback_candidates`（MCP REST 路由已支持接收并执行动态扫描） | `ai-finance-backend/tests/test_trend_pullback.py::test_trend_pullback_candidates_v2_success` |
| **F-05** | P1 | **已修复** | `mcp-server-finance-data/.../application/screening/strategy_engine.py`：重构 `evaluate_pullback_restart` 突破搜索与状态机推进循环；若早期突破周期在 `terminal_idx < n - 1` 终结于 `INVALID`/`EXPIRED`，从 `terminal_idx + 1` 继续检索新的五组 10 分有效突破，无更新突破时保留最近终态 | `tests/test_screener_v2_baseline.py::test_f05_new_breakout_after_prior_invalid_cycle_is_not_swallowed` |
| **F-06** | P1 | **已修复** | `mcp-server-finance-data/.../jobs/strategy_daily.py`：`_persist_decision` 对 `trend_pullback_restart` 改为读取 `breakout_evidence.ema_trend_passed`（`ma_ok`）与 `close > confirm_high`（`price_ok`），并修正 `LevelBasis.sources` 为 V2.0 真实推导来源 | `tests/test_screener_v2_baseline.py::test_f06_persist_decision_breakout_confirm_uses_v2_fields` |
| **F-07** | P2 | **已修复** | `mcp-server-finance-data/.../domain/indicators/kline_patterns.py`：为 `CUP_WITH_HANDLE` 与 `BULL_FLAG` 补充右侧确认 `pivots`（含 `pivot_date` 与 `known_date`）；`_rounding_bottom` 无右侧确认枢轴时置 `selected_pivots = []` 不伪造未确认枢轴 | `tests/indicators/test_kline_patterns.py` |
| **F-08** | P2 | **已修复** | `ai-finance-frontend/src/views/IndicatorScreenerView.vue`、`src/components/ScreenerCandidateDetail.vue`：工作台行内与抽屉快捷预检默认按最小一手 `shares: 100` 试算，并在按钮与提示文案中明确标注“按 100 股试算，正式录入须在弹窗按实际股数重新预检” | `npm run typecheck && npm run build` |
| **F-09** | P3 | **记录/暂保留** | `ScreenerFunnel.vue` 当前无页面引用，保留待后续清理；`tests/contract/baseline_tools.json` 因任务前工作区已有 `get_trend_pool(include_rejected)` 改动，暂未改动任务外已有 diff | 见剩余风险 |

## 2. 本轮实际执行验证记录

| 仓库 | 执行命令 | 退出码与结果 |
|---|---|---|
| `mcp-server-finance-data` | `./.venv/bin/python -m pytest tests/test_screener_v2_baseline.py tests/indicators/ tests/test_strategy_engine.py tests/unit/test_v2_indicators_patterns_state_machine.py tests/unit/test_trend_boards.py tests/integration/test_market_sector_report.py tests/integration/test_strategy_daily.py tests/integration/test_strategy_closed_loop.py -q` | **66 passed**（exit 0） |
| `mcp-server-finance-data` | `./.venv/bin/mcp-server-finance-data mcp --sqlite :memory: --source fixture --toolsets all --read-only --list-tools` | **44 个只读工具注册正常**（exit 0） |
| `ai-finance-backend` | `./.venv/bin/python -m pytest -q` | **89 passed**（exit 0） |
| `ai-finance-frontend` | `npm run typecheck && npm run build` | **0 errors，生产构建成功**（exit 0） |

### 未执行项声明
- `mcp-server-finance-data/tests/integration/test_evidence_postgres_archive.py`：**未执行**（沙箱内 PostgreSQL `initdb` 受限）。
- `mcp-server-finance-data/tests/contract/test_mcp_migration.py`：**未更新 `baseline_tools.json`**（差异源于任务前工作区已有的 `get_trend_pool(include_rejected)` 参数）。
- 本轮修复后三服务重启与线上实时联调：**未执行**（待 ChatGPT 独立复审通过或用户明确授权重启）。

## 3. 文档同步与独立复审交接
- 已同步更新 `ai-finance-backend/README.md` 与 `specs/docs/TASK-20261124-SCREENER-V2/20261126-baseline/基线落盘映射与契约样例.md`。
- 本轮涉及 6 项 P1 核心链路修复，已重新生成最新四仓真实 `git diff` 至 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`（归档 `.agents/handoff-packs/TASK-20261124-SCREENER-V2/04-code-review.md`），请移交 **ChatGPT (Engine C)** 执行独立复审。


---

## 2. 多仓 Git 基线状态

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | `4e33b41` | 58 |
| `ai-finance-backend` | `main` | `2b31727` | `7b84c68` | 25 |
| `ai-finance-frontend` | `main` | `adadfc1` | `ee5c3d8` | 12 |
| `specs` | `main` | `78aa64d` | `16ec2bf` | 25 |

---

## 3. 项目专属审查红线（必查项）

- **职责边界**：`ai-finance-frontend` 只负责展示交互；`ai-finance-backend` 负责用户/工作空间/账户/持仓/交易风控与统一入口；`mcp-server-finance-data` 只负责行情、指标、市场状态与确定性研究数据。
- **鉴权与网络隔离**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`，严禁直连 MCP 或泄露 MCP 内部密钥；Backend 服务端使用双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST。
- **数据确定性与时点**：行情/指标/策略必带交易日、截止时间、来源、质量状态与规则版本；缺失或过期数据必须 fail-closed（如 `insufficient_data`），严禁静默填零或伪造结论。
- **归属校验与风控**：用户/工作空间/账户/持仓归属必须由服务端上下文校验，严禁信任客户端传入的 `user_id`/`workspace_id`；不自动下单，不降低硬风控门禁。
- **实施顺序**：跨仓改动按 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序推进。

---

## 4. 真实代码变更 (`git status` & `git diff`)

### 仓库 `mcp-server-finance-data` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M README.md
 M infra/dev.local.finance-mcp.plist
 M scripts/compensate.py
 M scripts/daily_pipeline.py
 M scripts/daily_sync.py
 M scripts/sync_concepts_ths.py
 M src/mcp_server_finance_data/application/context.py
 M src/mcp_server_finance_data/application/data_ops/quality.py
 M src/mcp_server_finance_data/application/indicators/indicator_checks.py
 M src/mcp_server_finance_data/application/market_data/market_tools.py
 M src/mcp_server_finance_data/application/screening/screener.py
 M src/mcp_server_finance_data/application/screening/screening_rules.py
 M src/mcp_server_finance_data/application/screening/stock_dimensions.py
 M src/mcp_server_finance_data/application/screening/strategy_config.py
 M src/mcp_server_finance_data/application/screening/strategy_engine.py
 M src/mcp_server_finance_data/domain/indicators/core.py
 M src/mcp_server_finance_data/domain/indicators/kline_patterns.py
 M src/mcp_server_finance_data/infrastructure/db/models.py
 M src/mcp_server_finance_data/infrastructure/db/repository.py
 M src/mcp_server_finance_data/infrastructure/providers/akshare_provider.py
 M src/mcp_server_finance_data/infrastructure/providers/baostock_provider.py
 M src/mcp_server_finance_data/infrastructure/providers/eastmoney.py
 M src/mcp_server_finance_data/infrastructure/providers/eastmoney_provider.py
 M src/mcp_server_finance_data/infrastructure/providers/factory.py
 M src/mcp_server_finance_data/infrastructure/routing/router.py
 M src/mcp_server_finance_data/interfaces/mcp/toolsets/screening.py
 M src/mcp_server_finance_data/interfaces/rest/app.py
 M src/mcp_server_finance_data/jobs/__init__.py
 M src/mcp_server_finance_data/jobs/commands.py
 M src/mcp_server_finance_data/jobs/compute_indicators.py
 M src/mcp_server_finance_data/jobs/data_compensation.py
 M src/mcp_server_finance_data/jobs/strategy_daily.py
 M src/mcp_server_finance_data/jobs/sync_daily.py
 M src/mcp_server_finance_data/jobs/sync_etfs.py
 M src/mcp_server_finance_data/jobs/sync_industry.py
 M src/mcp_server_finance_data/jobs/sync_market_bulk.py
 M src/mcp_server_finance_data/research/candidate_backtest.py
 M tests/indicators/test_core.py
 M tests/indicators/test_kline_patterns.py
 M tests/integration/test_market_sector_report.py
 M tests/integration/test_pipeline_offline.py
 M tests/integration/test_strategy_candidate_consumer.py
 M tests/integration/test_strategy_closed_loop.py
 M tests/integration/test_strategy_daily.py
 M tests/test_strategy_engine.py
 M tests/unit/test_candidate_backtest.py
 M tests/unit/test_indicator_checks.py
 M tests/unit/test_strategy_config_labels.py
 M tests/unit/test_trend_boards.py
 M tests/unit/test_universe_and_screener.py
 M tests/unit/test_v2_indicators_patterns_state_machine.py
?? config/rules/screening_v2.0.json
?? config/rules/strategy_trend-pullback-restart-v2.1.json
?? migrations/versions/0002_sync_job_audit.py
?? src/mcp_server_finance_data/infrastructure/db/migrations/014_sync_job_audit.sql
?? src/mcp_server_finance_data/jobs/readiness.py
?? tests/test_screener_v2_baseline.py
?? tests/unit/test_sync_reliability.py
```
#### `git diff --stat`
```text
README.md                                          |    8 +-
 infra/dev.local.finance-mcp.plist                  |    3 +-
 scripts/compensate.py                              |    4 +-
 scripts/daily_pipeline.py                          |   94 +-
 scripts/daily_sync.py                              |  442 ++++---
 scripts/sync_concepts_ths.py                       |   49 +-
 src/mcp_server_finance_data/application/context.py |    2 +-
 .../application/data_ops/quality.py                |   38 +-
 .../application/indicators/indicator_checks.py     |  316 ++---
 .../application/market_data/market_tools.py        |  295 ++++-
 .../application/screening/screener.py              |    6 +-
 .../application/screening/screening_rules.py       |  102 +-
 .../application/screening/stock_dimensions.py      |  160 ++-
 .../application/screening/strategy_config.py       |   46 +-
 .../application/screening/strategy_engine.py       | 1264 +++++++++++++++-----
 .../domain/indicators/core.py                      |  103 +-
 .../domain/indicators/kline_patterns.py            |  209 +++-
 .../infrastructure/db/models.py                    |   50 +
 .../infrastructure/db/repository.py                |    8 +-
 .../infrastructure/providers/akshare_provider.py   |   31 +-
 .../infrastructure/providers/baostock_provider.py  |  136 ++-
 .../infrastructure/providers/eastmoney.py          |   43 +-
 .../infrastructure/providers/eastmoney_provider.py |    3 +
 .../infrastructure/providers/factory.py            |    4 +-
 .../infrastructure/routing/router.py               |   25 +-
 .../interfaces/mcp/toolsets/screening.py           |    2 +
 src/mcp_server_finance_data/interfaces/rest/app.py |    4 +-
 src/mcp_server_finance_data/jobs/__init__.py       |   10 +
 src/mcp_server_finance_data/jobs/commands.py       |    8 +-
 .../jobs/compute_indicators.py                     |   45 +-
 .../jobs/data_compensation.py                      |  224 +++-
 src/mcp_server_finance_data/jobs/strategy_daily.py |  259 ++--
 src/mcp_server_finance_data/jobs/sync_daily.py     |  148 ++-
 src/mcp_server_finance_data/jobs/sync_etfs.py      |   27 +-
 src/mcp_server_finance_data/jobs/sync_industry.py  |   78 +-
 .../jobs/sync_market_bulk.py                       |  202 ++--
 .../research/candidate_backtest.py                 |   75 +-
 tests/indicators/test_core.py                      |    8 +
 tests/indicators/test_kline_patterns.py            |   79 +-
 tests/integration/test_market_sector_report.py     |   46 +-
 tests/integration/test_pipeline_offline.py         |   15 +-
 .../test_strategy_candidate_consumer.py            |    4 +-
 tests/integration/test_strategy_closed_loop.py     |   30 +-
 tests/integration/test_strategy_daily.py           |   41 +-
 tests/test_strategy_engine.py                      |  212 +---
 tests/unit/test_candidate_backtest.py              |    2 +-
 tests/unit/test_indicator_checks.py                |  120 +-
 tests/unit/test_strategy_config_labels.py          |    2 +-
 tests/unit/test_trend_boards.py                    |  177 +++
 tests/unit/test_universe_and_screener.py           |   25 +-
 .../test_v2_indicators_patterns_state_machine.py   |   25 +-
 51 files changed, 3686 insertions(+), 1623 deletions(-)
```
#### `git diff`
```diff
diff --git a/README.md b/README.md
index 0a34327..618c8e0 100644
--- a/README.md
+++ b/README.md
@@ -40,7 +40,7 @@ uv run --frozen mcp-server-finance-data worker rules
 
 旧 MA/Phase1/unified 扫描引擎、`screen_ma_stocks` / `backtest_ma_cross_signals` MCP 工具及 `/api/indicator-screener/*` REST 路由已从当前代码移除。共享 `screening_rules.py` 仍由趋势策略引擎和趋势股票池复用，不能作为旧筛选器一并删除。当前正式计算路径为共享规则 + `strategy_engine` + `screener` 趋势股票池；每次策略输出仍需保留规则版本/hash、数据时点和质量快照。MCP 只输出确定性研究证据，不承担账户授权。详见 [指标选股专项审计与正式重构设计](https://github.com/lksharing0208/ai-finance-assistant/tree/main/docs/指标选股模块专项审计与正式重构设计)。
 
-趋势突破规则已冻结为 `trend-following-v1.1`，共享门槛引用 `screening-v1.0`；策略阈值、RS 与 ADX 语义详见 [Profile 与规则注册契约](docs/指标选股Profile与规则注册契约.md)。旧 MA/Phase1/unified 扫描入口已移除；共享规则内核保留。pullback evaluator 仍为 fail-closed 占位，不具备生产准入。
+趋势回踩再启动规则已升级并落盘为 `trend-pullback-restart-v2.1`（`config/rules/strategy_trend-pullback-restart-v2.1.json`），共享筛选门槛为 `screening-v2.0-baseline`（`config/rules/screening_v2.0.json`）；历史 `screening_v1.0.json` 与 `strategy_trend-following.json` 保持不可变仅用于历史回放。生产主链路统一运行 `trend_pullback_restart`：覆盖 130/220/250 有效日线分层、未复权收盘价 ≥ 3.0 元、20 日均成交额 ≥ 1 亿元、突破日同日五组 10 分制冻结证据（ADX 3 日增强仅作参考）、RSI 突破/回踩重叠区间（50–60）、K 线零振幅缺失隔离与右侧确认 pivot/known 分离、按市场交易日历推进的 5 阶段状态机（次一交易日停牌/缺报/未触发分别到期），以及在未确认定量转移/目标价规则缺失时严格 fail-closed（`plan_status="MISSING_CONFIRMED_RULE"`）。旧 `trend_following` 退出新增生产信号。
 
 ## 统一指标契约与历史任务迁移
 
@@ -58,3 +58,9 @@ uv run --frozen mcp-server-finance-data worker rules
 - `failure_threshold` / `cooldown_sec`：连续失败后的熔断与冷却。
 
 默认策略：baostock 2 次、akshare 3 次且请求间隔更长、eastmoney 2 次、sina/tencent 2 次且用于盘中短重试。配置示例见 `config/settings.example.toml` 的 `[sources.providers.*]`。不可重试的 `INVALID_REQUEST`、`NOT_IMPLEMENTED`、`DATA_MISSING` 不会重复请求。
+
+### 实盘选股数据入库保障（2026-11-23 加固）
+
+- **主链路闭环 (`scripts/daily_sync.py`)**：进程互斥锁（防 Baostock 并发踩踏）→ 交易日历与证券主数据刷新（ST/退市/新股上市日）→ 指数日线 → 全市场增量同步（默认 540 自然日回看，满足停牌冗余与 250 根有效日线）→ 自动多轮缺口补偿与 `ADJ_PENDING` 复权回填（`run_data_compensation`）→ 行业板块合成 → 统一指标快照（分批提交 + 排除停牌/零量 + 目标日对齐）→ 策略评分与交易计划原子落库 → 正式市场环境快照 → **实盘选股就绪门禁 (`evaluate_screener_readiness`)**。就绪门禁未通过时记录 `sync_job_run.status=PARTIAL` 并返回非 0 退出码。
+- **备源复权防污染（选项 A）**：当主源失败回退至无独立复权因子的备源（如 AkShare）时，严禁直接写 `adj_factor=1.0`；仅在通过历史基准与未除权单日涨跌幅校验后继承前一日 `adj_factor` 入库并登记 `sync_failed_item(reason_code='ADJ_PENDING')` 待主源回填校验，疑似除权或无历史基准一律 fail-closed 拒写。
+- **持久化审计与失败队列**：新增 `sync_job_run` 与 `sync_failed_item` 表（迁移 `014_sync_job_audit.sql` / Alembic `0002`），支持进程中断后断点续跑与补偿核验。`scripts/daily_pipeline.py` 已收敛委托至 `scripts/daily_sync.py`。
diff --git a/infra/dev.local.finance-mcp.plist b/infra/dev.local.finance-mcp.plist
index eebed9e..de81466 100644
--- a/infra/dev.local.finance-mcp.plist
+++ b/infra/dev.local.finance-mcp.plist
@@ -14,7 +14,8 @@
 		<string>--port</string>
 		<string>8765</string>
 		<string>--read-only</string>
-		<string>--no-api</string>
+		<string>--api-allow-watchlist</string>
+		<string>--api-allow-auction</string>
 		<string>--toolsets</string>
 		<string>all</string>
 	</array>
diff --git a/scripts/compensate.py b/scripts/compensate.py
index 5f8ebd7..684fd36 100644
--- a/scripts/compensate.py
+++ b/scripts/compensate.py
@@ -19,7 +19,7 @@ def main() -> None:
     parser.add_argument("--source", action="append", default=None, help="真实数据源顺序")
     parser.add_argument("--rounds", type=int, default=3)
     parser.add_argument("--batch-size", type=int, default=40)
-    parser.add_argument("--lookback-days", type=int, default=400)
+    parser.add_argument("--lookback-days", type=int, default=540)
     parser.add_argument("--delay", type=float, default=2.0)
     parser.add_argument("--include-st", action="store_true")
     parser.add_argument("--no-index", action="store_true")
@@ -48,6 +48,8 @@ def main() -> None:
         settings=settings,
     )
     print(json.dumps(result.as_dict(), ensure_ascii=False, indent=2))
+    if not args.dry_run and (result.remaining_stocks > 0 or result.remaining_indexes > 0):
+        raise SystemExit(1)
 
 
 if __name__ == "__main__":
diff --git a/scripts/daily_pipeline.py b/scripts/daily_pipeline.py
index ae77f99..648fed1 100644
--- a/scripts/daily_pipeline.py
+++ b/scripts/daily_pipeline.py
@@ -1,96 +1,22 @@
-"""收盘后一条命令跑完整链路：同步 → 统一指标 → 策略 → 复盘 → 报告。
+"""兼容入口：收盘后完整作业链统一委托给 `scripts/daily_sync.py`。
 
-顺序有依赖关系，不能并发：
-
-    同步个股/大盘/板块（取数）
-      → indicators（统一指标快照）
-      → strategy（策略评分与交易计划）
-      → review（昨日计划 vs 今日实际）
-      → report（汇总成每日复盘报告）
-
-    python scripts/daily_pipeline.py --codes 600406.SH,300750.SZ --days 400
+原独立实现缺少全市场检查点、断线重连、多轮补偿、证监会行业合成与正式市场环境快照，
+易导致实盘选股缺失数据。现统一收口到 `scripts/daily_sync.py` 单一权威闭环。
 """
 
 from __future__ import annotations
 
-import argparse
-import json
-from datetime import date, timedelta
-from pathlib import Path
+import sys
 
-from mcp_server_finance_data.settings import load_settings
-from mcp_server_finance_data.infrastructure.providers import build_router
-from mcp_server_finance_data.jobs import (
-    run_compute_indicators,
-    run_daily_report,
-    run_candidate_forward_daily,
-    run_review_daily,
-    run_sync_daily,
-    run_sync_market,
-    run_sync_sector,
-    run_strategy_daily,
-)
-from mcp_server_finance_data.infrastructure.db import Repository
+from scripts.daily_sync import main as daily_sync_main
 
 
 def main() -> None:
-    parser = argparse.ArgumentParser(description="收盘后完整作业链")
-    parser.add_argument("--codes", default=None, help="个股代码，逗号分隔；省略则用库中已有证券")
-    parser.add_argument("--days", type=int, default=400, help="回看天数")
-    parser.add_argument("--dsn", default=None)
-    parser.add_argument("--source", action="append", default=None)
-    parser.add_argument("--sector-limit", type=int, default=300)
-    parser.add_argument("--skip-sector-members", action="store_true")
-    parser.add_argument("--out", default=None, help="报告输出目录，默认 output/")
-    args = parser.parse_args()
-
-    settings = load_settings()
-    repository = Repository.from_dsn(args.dsn or settings.database_dsn)
-    repository.create_all()
-    router = build_router(settings, order=args.source)
-
-    end = date.today()
-    start = end - timedelta(days=args.days)
-    codes = [item.strip() for item in (args.codes or "").split(",") if item.strip()] or [
-        item.stock_code for item in repository.list_securities()
-    ]
-
-    result: dict = {}
-    if codes:
-        result["stocks"] = run_sync_daily(
-            repository, router, codes=codes, start=start, end=end, settings=settings
-        ).as_dict()
-    result["market"] = run_sync_market(
-        repository, router, start=start, end=end, settings=settings
-    ).as_dict()
-    result["sector"] = run_sync_sector(
-        repository,
-        router,
-        start=start,
-        end=end,
-        settings=settings,
-        include_members=not args.skip_sector_members,
-        limit=args.sector_limit,
-    ).as_dict()
-    result["indicators"] = run_compute_indicators(
-        repository, codes=codes or None
-    ).as_dict()
-    result["strategy"] = run_strategy_daily(
-        repository, codes=codes or None
-    ).as_dict()
-    result["candidate_forward"] = run_candidate_forward_daily(
-        repository
-    ).as_dict()
-    result["review"] = run_review_daily(repository, codes=codes or None).as_dict()
-    output_dir = Path(args.out) if args.out else settings.project_root / "output"
-    result["report"] = run_daily_report(
-        repository,
-        sector_limit=args.sector_limit,
-        output_dir=output_dir,
-        persist=True,
-    ).as_dict()
-
-    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
+    print(
+        "[DEPRECATED] scripts/daily_pipeline.py 已收敛至 scripts/daily_sync.py，自动委托执行。",
+        file=sys.stderr,
+    )
+    daily_sync_main()
 
 
 if __name__ == "__main__":
diff --git a/scripts/daily_sync.py b/scripts/daily_sync.py
index 2c3155c..196bbf9 100644
--- a/scripts/daily_sync.py
+++ b/scripts/daily_sync.py
@@ -1,54 +1,46 @@
-"""日终数据拉取脚本：大盘 + 十五五板块 + 个股 K 线。
-
-按需手动执行；不再注册 launchd 定时任务，非交易日自动跳过。
-
-为什么是这个顺序（有真实依赖，不能随意调换）：
-
-```text
-1. 指数日线           大盘基准，主题/板块的相对强度都要用它
-2. （按需）行业分类+指数成分   主题池 = 关联行业 ∩ 指数成分，缺这两样就建不出池子
-3. 主题池重建         十五五主题 → 板块 → 股票池
-4. 个股日线           全市场增量（--no-universe 时退回关注清单）
-5. 行业板块序列合成    板块指数由**成分股日线**聚合而来，必须放在第 4 步之后
-```
-
-第 5 步如果放在第 4 步之前，板块序列会少算当日数据——这是最容易踩的坑。
-
-有行情之后，默认还会接着把"结论"算出来：
-
-```text
-7. 指标/评分/价位     关注清单复盘要用当日评分
-8. 候选前瞻验证       前一日候选按当日开盘/OHLC更新，再固化当日新候选
-9. 计划复盘           前一日计划 vs 当日实际；复盘报告的「关注个股计划复盘」读的就是它
-10. 关注清单复盘      个股/板块的关注结论（维持关注/移出候选）
-11.（可选）复盘报告   --with-report
-12. 市场环境快照      支撑环境变化提示与事后校验
-```
+"""日终数据拉取主链路：互斥锁 → 日历/证券主数据 → 指数 → 全市场增量+自动多轮补偿 → 行业合成 → 指标 → 策略 → 正式环境快照 → 实盘选股就绪门禁。
+
+严格保证：
+1. 进程互斥锁防止并发踩踏 Baostock 会话与数据库写入；
+2. 每次收盘同步均刷新 `securities`（ST/退市/新股上市日）与交易日历；
+3. 全市场个股同步后自动执行 `run_data_compensation` 补偿缺口与 `ADJ_PENDING` 复权回填，
+   确保进入行业合成、指标计算和策略评估前数据尽可能完整；
+4. 作业运行结果写入 `sync_job_run`，末尾执行 `evaluate_screener_readiness` 实盘就绪门禁；
+   若未满足选股覆盖率/指数/行业/正式环境快照要求，明确标记 `PARTIAL/FAILED` 并返回非 0 退出码。
 """
 
 from __future__ import annotations
 
 import argparse
 import json
-from datetime import date, timedelta
+import sys
+import uuid
+from datetime import date, datetime, timedelta, timezone
+from pathlib import Path
 
 from mcp_server_finance_data.settings import load_settings
 from mcp_server_finance_data.infrastructure.providers import build_router
-from mcp_server_finance_data.domain.errors import FinanceDataError
+from mcp_server_finance_data.domain.errors import DataUnavailable, FinanceDataError
 from mcp_server_finance_data.jobs import (
+    run_data_compensation,
     run_sync_daily,
     run_sync_market_bulk,
     run_sync_industry,
     run_sync_market,
 )
+from mcp_server_finance_data.jobs.readiness import (
+    SyncLockError,
+    acquire_sync_lock,
+    evaluate_screener_readiness,
+)
 from mcp_server_finance_data.infrastructure.db import Repository
 
 INDEX_POOLS = ("IDX_HS300", "IDX_SZ50", "IDX_ZZ500")
-DEFAULT_LOOKBACK_DAYS = 400
+DEFAULT_LOOKBACK_DAYS = 540
 
 
 def _sync_universe(repository: Repository) -> list[str]:
-    """个股同步范围：十五五主题成分 + 两份关注清单。"""
+    """个股同步范围：十五五主题成分 + 关注清单（仅 --no-universe 时退回使用）。"""
 
     codes: list[str] = list(repository.theme_stock_codes()) + list(
         item.item_code for item in repository.list_watchlist_items("stock")
@@ -64,10 +56,10 @@ def _sync_universe(repository: Repository) -> list[str]:
 
 
 def main() -> None:
-    parser = argparse.ArgumentParser(description="每日数据拉取：大盘 + 十五五板块 + 个股K线")
+    parser = argparse.ArgumentParser(description="每日数据拉取与实盘选股就绪闭环")
     parser.add_argument("--dsn", default=None)
     parser.add_argument("--source", action="append", default=None)
-    parser.add_argument("--days", type=int, default=DEFAULT_LOOKBACK_DAYS, help="回看天数")
+    parser.add_argument("--days", type=int, default=DEFAULT_LOOKBACK_DAYS, help="首次回看自然日（默认 540）")
     parser.add_argument("--date", default=None, help="目标交易日，默认今天")
     parser.add_argument(
         "--previous-trade-day",
@@ -80,41 +72,53 @@ def main() -> None:
     parser.add_argument("--no-index", action="store_true", help="跳过大盘指数")
     parser.add_argument("--no-sector", action="store_true", help="跳过行业板块与指数成分")
     parser.add_argument("--no-stocks", action="store_true", help="跳过个股日线")
+    parser.add_argument("--no-compensate", action="store_true", help="跳过全市场同步后的自动多轮补偿")
+    parser.add_argument("--compensate-rounds", type=int, default=3, help="自动补偿最大轮次（默认 3）")
+    parser.add_argument("--compensate-delay", type=float, default=3.0, help="补偿轮次间基础退避秒数")
     parser.add_argument(
         "--no-universe",
         action="store_true",
-        help="只同步关注清单，不做全市场增量（省 40–60 分钟，但 RS 排名会退化为抽样）",
+        help="只同步关注清单，不做全市场增量（RS 排名会退化为抽样，不满足实盘选股就绪门禁）",
     )
     parser.add_argument("--batch-size", type=int, default=40, help="全市场同步的批次大小")
-    parser.add_argument(
-        "--no-compute",
-        action="store_true",
-        help="跳过指标/评分（关注清单复盘需要当日评分，跳过会让复盘缺少依据）",
-    )
-    parser.add_argument(
-        "--no-watchlist", action="store_true", help="跳过板块自动选入与关注清单复盘"
-    )
+    parser.add_argument("--no-compute", action="store_true", help="跳过策略评分与交易计划")
+    parser.add_argument("--no-watchlist", action="store_true", help="跳过板块自动选入与关注清单复盘")
     parser.add_argument("--no-etf", action="store_true", help="跳过相关 ETF 日线同步")
-    parser.add_argument(
-        "--no-review",
-        action="store_true",
-        help="跳过计划复盘（前一日计划 vs 当日实际）；复盘报告与个股分析页的复盘都读它",
-    )
+    parser.add_argument("--no-review", action="store_true", help="跳过计划复盘")
     parser.add_argument("--with-report", action="store_true", help="顺带生成每日复盘报告")
-    parser.add_argument("--no-regime", action="store_true", help="跳过  市场环境快照")
-    parser.add_argument(
-        "--no-indicators",
-        action="store_true",
-        help="跳过指标（EMA/ADX/ATR/OBV/RS/周线）计算",
-    )
+    parser.add_argument("--no-regime", action="store_true", help="跳过市场环境正式快照")
+    parser.add_argument("--no-indicators", action="store_true", help="跳过统一指标快照计算")
+    parser.add_argument("--no-lock", action="store_true", help="跳过进程互斥锁（仅调试）")
+    parser.add_argument("--lock-file", default=None, help="自定义互斥锁文件路径")
+    parser.add_argument("--min-kline-coverage", type=float, default=0.85, help="实盘就绪门禁：当日K线最低覆盖率")
+    parser.add_argument("--min-indicator-coverage", type=float, default=0.80, help="实盘就绪门禁：指标RS最低覆盖率")
     args = parser.parse_args()
 
     settings = load_settings()
+    lock_path = Path(args.lock_file) if args.lock_file else (settings.project_root / ".sync_daily.lock")
+
+    if args.no_lock:
+        exit_code = _run(args, settings)
+    else:
+        try:
+            with acquire_sync_lock(lock_path):
+                exit_code = _run(args, settings)
+        except SyncLockError as exc:
+            print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False, indent=2))
+            sys.exit(2)
+    if exit_code != 0:
+        sys.exit(exit_code)
+
+
+def _run(args: argparse.Namespace, settings) -> int:  # noqa: ANN001
     repository = Repository.from_dsn(args.dsn or settings.database_dsn)
     repository.create_all()
 
     target = date.fromisoformat(args.date) if args.date else date.today()
-    result: dict = {"trade_date": target.isoformat()}
+    run_id = f"daily_sync:{target.isoformat()}:{uuid.uuid4().hex[:8]}"
+    started_at = datetime.now(timezone.utc)
+    result: dict = {"run_id": run_id, "trade_date": target.isoformat()}
+
     if not repository.list_theme_info():
         from mcp_server_finance_data.jobs.theme_seed import seed_themes_from_csv
 
@@ -128,12 +132,7 @@ def main() -> None:
 
     router = build_router(settings, order=args.source)
 
-    # 先刷新交易日历再判断。
-    #
-    # 不能只查库里的日历：日历可能还没覆盖今天（上次同步较早、节假日安排刚更新），
-    # 此时 is_trading_day 返回 None，若按"未知就继续"处理，休市日会白跑十几分钟同步，
-    # 而且真正跑动之后才把日历补齐——等于每个未知日都浪费一次。先补日历再判断，
-    # 代价只有一次几秒的接口调用。
+    # ---- 0.1 刷新交易日历
     if not args.force:
         try:
             calendar = router.query_trade_calendar(
@@ -142,8 +141,8 @@ def main() -> None:
             result["calendar_refreshed"] = repository.upsert_trade_calendar(
                 calendar.data
             ).processed
-        except FinanceDataError as exc:
-            result["calendar_refresh_failed"] = exc.message
+        except (DataUnavailable, FinanceDataError) as exc:
+            result["calendar_refresh_failed"] = str(exc)
 
     if args.previous_trade_day:
         previous = repository.last_open_trade_date(target - timedelta(days=1))
@@ -151,7 +150,7 @@ def main() -> None:
             result["skipped"] = True
             result["reason"] = "交易日历中没有上一交易日"
             print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
-            return
+            return 0
         target = previous
         result["trade_date"] = target.isoformat()
         result["previous_trade_day"] = True
@@ -162,155 +161,240 @@ def main() -> None:
             result["skipped"] = True
             result["reason"] = f"{target.isoformat()} 不是交易日（休市）"
             print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
-            return
+            return 0
         if trading is None:
-            # 刷新后仍判断不了：宁可多跑一次，也不要漏掉一个交易日的数据
             result["trading_day_unknown"] = True
 
-    start = target - timedelta(days=args.days)
+    repository.upsert_sync_job_run(
+        run_id=run_id,
+        job_name="daily_sync",
+        trade_date=target,
+        status="RUNNING",
+        started_at=started_at,
+    )
 
-    # ---- 1. 大盘指数
-    if not args.no_index:
-        result["index"] = run_sync_market(
-            repository, router, start=start, end=target, settings=settings
-        ).as_dict()
+    try:
+        start = target - timedelta(days=args.days)
 
-    # ---- 2. 首次运行（或库被清空）时补一次行业分类与指数成分，
-    #        否则第 3 步的主题池只能落到文档点名个股上
-    if not args.no_sector and not repository.index_members():
-        result["sector_bootstrap"] = run_sync_industry(
-            repository,
-            router,
-            index_pools=INDEX_POOLS,
-            build_boards=False,
-        ).as_dict()
-
-    # ---- 4. 个股日线
-    # 默认走**全市场增量**： 的 RS 排名是横截面口径，只同步关注清单会让排名失真
-    # （全市场增量约 40–60 分钟，用 --no-universe 可退回只同步关注清单）。
-    if not args.no_stocks:
-        codes = [c.strip() for c in (args.codes or "").split(",") if c.strip()]
-        if codes:
-            result["stocks"] = run_sync_daily(
-                repository, router, codes=codes, start=start, end=target, settings=settings
+        # ---- 0.2 刷新证券主数据（确保 ST 戴帽/摘帽、退市、新股上市日及时更新）
+        try:
+            sec_res = router.query_security_list()
+            result["securities_refreshed"] = repository.upsert_securities(sec_res.data).processed
+            result["securities_source"] = sec_res.actual_source
+        except (DataUnavailable, FinanceDataError) as exc:
+            result["securities_refresh_failed"] = str(exc)
+            if not repository.list_securities():
+                raise RuntimeError(f"证券主数据为空且刷新失败：{exc}") from exc
+
+        # ---- 1. 大盘指数
+        if not args.no_index:
+            result["index"] = run_sync_market(
+                repository, router, start=start, end=target, settings=settings
             ).as_dict()
-        elif not args.no_universe:
-            result["stocks"] = run_sync_market_bulk(
+
+        # ---- 2. 首次运行补行业分类与指数成分
+        if not args.no_sector and not repository.index_members():
+            result["sector_bootstrap"] = run_sync_industry(
                 repository,
                 router,
-                end=target,
+                index_pools=INDEX_POOLS,
+                build_boards=False,
+            ).as_dict()
+
+        # ---- 3. 个股日线（默认全市场增量 + 检查点 + 重连 + 失败重试）
+        explicit_codes = [c.strip() for c in (args.codes or "").split(",") if c.strip()]
+        if not args.no_stocks:
+            if explicit_codes:
+                result["stocks"] = run_sync_daily(
+                    repository,
+                    router,
+                    codes=explicit_codes,
+                    start=start,
+                    end=target,
+                    settings=settings,
+                    sync_meta=False,
+                    run_id=run_id,
+                ).as_dict()
+            elif not args.no_universe:
+                result["stocks"] = run_sync_market_bulk(
+                    repository,
+                    router,
+                    end=target,
+                    lookback_days=args.days,
+                    batch_size=args.batch_size,
+                    settings=settings,
+                    run_id=run_id,
+                ).as_dict()
+            else:
+                fallback = _sync_universe(repository)
+                result["stocks"] = (
+                    run_sync_daily(
+                        repository,
+                        router,
+                        codes=fallback,
+                        start=start,
+                        end=target,
+                        settings=settings,
+                        sync_meta=False,
+                        run_id=run_id,
+                    ).as_dict()
+                    if fallback
+                    else {"skipped": "没有可同步的标的（关注清单为空）"}
+                )
+
+        # ---- 3.5 自动多轮缺口补偿与 ADJ_PENDING 复权回填（确保最终入库）
+        if not args.no_compensate and not args.no_stocks and not args.no_universe:
+            allow_fixture = any(p.name == "fixture" for p in router.providers)
+            result["compensation"] = run_data_compensation(
+                repository,
+                router,
+                target=target,
+                codes=explicit_codes or None,
+                max_rounds=max(1, args.compensate_rounds),
+                retry_delay_sec=max(0.0, args.compensate_delay),
+                lookback_days=args.days,
                 batch_size=args.batch_size,
+                include_indexes=not args.no_index,
+                compute_indicators=False,
+                allow_fixture=allow_fixture,
                 settings=settings,
+                run_id=run_id,
             ).as_dict()
-        else:
-            fallback = _sync_universe(repository)
-            result["stocks"] = (
-                run_sync_daily(
-                    repository, router, codes=fallback, start=start, end=target, settings=settings
-                ).as_dict()
-                if fallback
-                else {"skipped": "没有可同步的标的（关注清单为空）"}
-            )
 
-    # ---- 5. 行业板块序列：必须放在个股之后，否则合成指数缺当日数据
-    if not args.no_sector:
-        result["sector"] = run_sync_industry(
-            repository,
-            router,
-            index_pools=INDEX_POOLS,
-            min_members=args.min_members,
-            build_boards=True,
-        ).as_dict()
+        # ---- 4. 行业板块序列合成（必须放在个股与补偿之后）
+        if not args.no_sector:
+            result["sector"] = run_sync_industry(
+                repository,
+                router,
+                index_pools=INDEX_POOLS,
+                min_members=args.min_members,
+                build_boards=True,
+            ).as_dict()
+
+        # ---- 4.5 相关 ETF 日线
+        if not args.no_etf:
+            from mcp_server_finance_data.jobs import run_sync_etfs
 
-    # ---- 5.5 相关 ETF 日线（主题/板块 → ETF 映射，页面只读缓存）
-    if not args.no_etf:
-        from mcp_server_finance_data.jobs import run_sync_etfs
+            result["etfs"] = run_sync_etfs(repository).as_dict()
 
-        result["etfs"] = run_sync_etfs(repository).as_dict()
+        # ---- 5. 统一指标快照
+        if not args.no_indicators:
+            from mcp_server_finance_data.jobs import run_compute_indicators
 
+            result["indicators"] = run_compute_indicators(
+                repository, trade_date=target
+            ).as_dict()
 
-    # ---- 6. 统一指标快照
-    if not args.no_indicators:
-        from mcp_server_finance_data.jobs import run_compute_indicators
+        # ---- 6. 板块自动选入
+        if not args.no_watchlist:
+            from mcp_server_finance_data.jobs.watchlist import run_refresh_watchlist_sectors
 
-        result["indicators"] = run_compute_indicators(
-            repository, trade_date=target
-        ).as_dict()
+            result["watchlist_sectors"] = run_refresh_watchlist_sectors(repository).as_dict()
 
-    # ---- 7. 板块自动选入（依赖第 5 步刚合成的板块序列）
-    if not args.no_watchlist:
-        from mcp_server_finance_data.jobs.watchlist import run_refresh_watchlist_sectors
+        # ---- 7. 统一策略评分、交易计划与候选前瞻验证
+        if not args.no_compute:
+            from mcp_server_finance_data.jobs import run_strategy_daily
 
-        result["watchlist_sectors"] = run_refresh_watchlist_sectors(repository).as_dict()
+            result["strategy"] = run_strategy_daily(
+                repository, trade_date=target
+            ).as_dict()
 
-    # ---- 8. 统一策略评分、交易计划与次日复盘依据
-    if not args.no_compute:
-        from mcp_server_finance_data.jobs import run_strategy_daily
+            from mcp_server_finance_data.jobs import run_candidate_forward_daily
 
-        result["strategy"] = run_strategy_daily(
-            repository, trade_date=target
-        ).as_dict()
+            result["candidate_forward"] = run_candidate_forward_daily(
+                repository, trade_date=target
+            ).as_dict()
 
-        from mcp_server_finance_data.jobs import run_candidate_forward_daily
+        # ---- 8. 计划复盘
+        if not args.no_review:
+            from mcp_server_finance_data.jobs import run_review_daily
 
-        result["candidate_forward"] = run_candidate_forward_daily(
-            repository, trade_date=target
-        ).as_dict()
+            result["plan_review"] = run_review_daily(repository, trade_date=target).as_dict()
 
-    # ---- 9. 计划复盘（前一日计划的价位是否被触及、执行质量分）
-    # 必须排在报告之前：报告的「关注个股计划复盘」章节读的就是这批记录，
-    # 少了它每晚的复盘报告都会写"当日没有复盘记录"。
-    if not args.no_review:
-        from mcp_server_finance_data.jobs import run_review_daily
+        # ---- 9. 关注清单每日复盘
+        if not args.no_watchlist:
+            from mcp_server_finance_data.jobs.watchlist import run_watchlist_review
 
-        result["plan_review"] = run_review_daily(repository, trade_date=target).as_dict()
+            result["watchlist_review"] = run_watchlist_review(
+                repository, trade_date=target
+            ).as_dict()
 
-    # ---- 10. 关注清单每日复盘
-    if not args.no_watchlist:
-        from mcp_server_finance_data.jobs.watchlist import run_watchlist_review
+        # ---- 10. 正式市场环境快照
+        if not args.no_regime:
+            from mcp_server_finance_data.application.market_regime.market_regime import (
+                compute_regime,
+                resolve_regime_params,
+                save_regime,
+            )
 
-        result["watchlist_review"] = run_watchlist_review(
-            repository, trade_date=target
-        ).as_dict()
+            params = resolve_regime_params(repository)
+            verdict = compute_regime(
+                repository, trade_date=target, params=params, is_official=True
+            )
+            save_regime(repository, verdict)
+            result["market_regime"] = {
+                "trade_date": verdict.as_dict()["trade_date"],
+                "state": verdict.state_label,
+                "position_cap": verdict.position_cap,
+                "strategy_cap": verdict.strategy_cap,
+                "allow_new_positions": verdict.allow_new_positions,
+                "downgraded": verdict.downgraded,
+                "regime_score": verdict.regime_score,
+                "data_status": verdict.data_status,
+                "rule_version": verdict.rule_version,
+            }
+
+        if args.with_report:
+            from mcp_server_finance_data.jobs import run_daily_report
+
+            result["report"] = run_daily_report(
+                repository,
+                trade_date=target,
+                output_dir=settings.project_root / "output",
+                persist=True,
+            ).as_dict()
 
-    # ---- 11.  市场环境快照：支撑"环境变化提示"与事后校验（越早开始记录越好）
-    if not args.no_regime:
-        # 盘后写"正式快照"（AC-01）：只有这里能写，盘前/前端一律只读。
-        # 幂等键是 (trade_date, rule_version)，改参数重跑不会改掉旧版本的历史结论。
-        from mcp_server_finance_data.application.market_regime.market_regime import (
-            compute_regime,
-            resolve_regime_params,
-            save_regime,
+        # ---- 11. 实盘选股数据就绪门禁检查（仅全市场模式严格验收）
+        readiness = evaluate_screener_readiness(
+            repository,
+            target=target,
+            min_kline_coverage=args.min_kline_coverage,
+            min_indicator_coverage=args.min_indicator_coverage,
+            require_industry=not args.no_sector,
+            require_regime=not args.no_regime,
         )
+        result["readiness"] = readiness.as_dict()
 
-        params = resolve_regime_params(repository)
-        verdict = compute_regime(
-            repository, trade_date=target, params=params, is_official=True
+        strict_mode = not explicit_codes and not args.no_universe and not args.no_stocks
+        final_status = "COMPLETED" if (readiness.passed or not strict_mode) else "PARTIAL"
+        repository.upsert_sync_job_run(
+            run_id=run_id,
+            job_name="daily_sync",
+            trade_date=target,
+            status=final_status,
+            expected_count=readiness.expected_universe,
+            persisted_count=readiness.kline_covered,
+            failed_count=readiness.pending_failed_items,
+            coverage_ratio=readiness.kline_coverage_ratio,
+            readiness_passed=readiness.passed,
+            summary={"readiness": readiness.as_dict()},
+            error_message="；".join(readiness.failures) if readiness.failures else None,
+            started_at=started_at,
+            finished_at=datetime.now(timezone.utc),
         )
-        save_regime(repository, verdict)
-        result["market_regime"] = {
-            "trade_date": verdict.as_dict()["trade_date"],
-            "state": verdict.state_label,
-            "position_cap": verdict.position_cap,
-            "strategy_cap": verdict.strategy_cap,
-            "allow_new_positions": verdict.allow_new_positions,
-            "downgraded": verdict.downgraded,
-            "regime_score": verdict.regime_score,
-            "data_status": verdict.data_status,
-            "rule_version": verdict.rule_version,
-        }
-
-    if args.with_report:
-        from mcp_server_finance_data.jobs import run_daily_report
-
-        result["report"] = run_daily_report(
-            repository,
+        print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
+        return 0 if (readiness.passed or not strict_mode) else 1
+    except Exception as exc:
+        repository.upsert_sync_job_run(
+            run_id=run_id,
+            job_name="daily_sync",
             trade_date=target,
-            output_dir=settings.project_root / "output",
-            persist=True,
-        ).as_dict()
-
-    print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
+            status="FAILED",
+            error_message=str(exc),
+            started_at=started_at,
+            finished_at=datetime.now(timezone.utc),
+        )
+        raise
 
 
 if __name__ == "__main__":
diff --git a/scripts/sync_concepts_ths.py b/scripts/sync_concepts_ths.py
index 7737d6c..1cc1a1a 100644
--- a/scripts/sync_concepts_ths.py
+++ b/scripts/sync_concepts_ths.py
@@ -140,6 +140,8 @@ def run_sync(
     target: date,
     limit: int | None = None,
     delay_sec: float = 0.2,
+    max_attempts: int = 3,
+    retry_delay_sec: float = 1.0,
 ) -> ConceptSyncSummary:
     import akshare as ak
 
@@ -149,14 +151,23 @@ def run_sync(
         for item in repository.list_sector_info("concept")
         if item.source == "ths"
     }
-    try:
-        catalog = _concept_catalog(ak.stock_board_concept_name_ths())
-        if not catalog:
-            raise ValueError("THS concept catalogue is empty")
-        summary.metadata_upserted = repository.upsert_sector_info(catalog).processed
-    except Exception as exc:  # noqa: BLE001 - preserve existing catalogue and continue
+    catalog: list[SectorInfo] = []
+    last_cat_err: Exception | None = None
+    for attempt in range(max(1, max_attempts)):
+        try:
+            catalog = _concept_catalog(ak.stock_board_concept_name_ths())
+            if not catalog:
+                raise ValueError("THS concept catalogue is empty")
+            summary.metadata_upserted = repository.upsert_sector_info(catalog).processed
+            last_cat_err = None
+            break
+        except Exception as exc:  # noqa: BLE001
+            last_cat_err = exc
+            if attempt + 1 < max(1, max_attempts) and retry_delay_sec > 0:
+                time.sleep(retry_delay_sec * (2**attempt))
+    if last_cat_err is not None:
         catalog = list(existing.values())
-        summary.warnings.append(f"概念主数据刷新失败，继续使用库中已有概念：{exc}")
+        summary.warnings.append(f"概念主数据刷新失败，继续使用库中已有概念：{last_cat_err}")
     if limit is not None and limit > 0:
         catalog = catalog[:limit]
     summary.concepts = len(catalog)
@@ -171,16 +182,28 @@ def run_sync(
                 summary.up_to_date += 1
                 continue
             if previous is None:
-                start = target - timedelta(days=400)
+                start = target - timedelta(days=540)
             else:
                 start = repository.next_trade_date(previous.trade_date) or (
                     previous.trade_date + timedelta(days=1)
                 )
-            frame = ak.stock_board_concept_index_ths(
-                symbol=item.sector_name,
-                start_date=start.strftime("%Y%m%d"),
-                end_date=target.strftime("%Y%m%d"),
-            )
+            frame = None
+            last_err: Exception | None = None
+            for attempt in range(max(1, max_attempts)):
+                try:
+                    frame = ak.stock_board_concept_index_ths(
+                        symbol=item.sector_name,
+                        start_date=start.strftime("%Y%m%d"),
+                        end_date=target.strftime("%Y%m%d"),
+                    )
+                    last_err = None
+                    break
+                except Exception as exc:  # noqa: BLE001
+                    last_err = exc
+                    if attempt + 1 < max(1, max_attempts) and retry_delay_sec > 0:
+                        time.sleep(retry_delay_sec * (2**attempt))
+            if last_err is not None:
+                raise last_err
             bars = _concept_bars(frame, sector_code=code, target=target)
             accepted: list[SectorBar] = []
             current = previous
diff --git a/src/mcp_server_finance_data/application/context.py b/src/mcp_server_finance_data/application/context.py
index c981dc6..e73a56f 100644
--- a/src/mcp_server_finance_data/application/context.py
+++ b/src/mcp_server_finance_data/application/context.py
@@ -22,7 +22,7 @@ class AppContext:
     router: MarketDataRouter | None = None
     indicator_version: str = "v1.1"
     score_rule_version: str = "v1.1"
-    strategy_rule_version: str = "trend-following"
+    strategy_rule_version: str = "trend-pullback-restart-v2.1"
     plan_rule_version: str = "v1.0"
     review_rule_version: str = "v1.0"
     market_rule_version: str = "v1.0"
diff --git a/src/mcp_server_finance_data/application/data_ops/quality.py b/src/mcp_server_finance_data/application/data_ops/quality.py
index 93f8de9..7c9517b 100644
--- a/src/mcp_server_finance_data/application/data_ops/quality.py
+++ b/src/mcp_server_finance_data/application/data_ops/quality.py
@@ -5,15 +5,28 @@ from __future__ import annotations
 from collections import Counter
 from datetime import date, datetime, timezone
 from typing import Iterable, Sequence
+from zoneinfo import ZoneInfo
 
 from mcp_server_finance_data.domain.enums import IssueType, QualityStatus
 from mcp_server_finance_data.domain.models import DailyBar, IndexBar, QualityIssue, SectorBar
 
+SHANGHAI_TZ = ZoneInfo("Asia/Shanghai")
+
+
+def _today_cn() -> date:
+    """统一使用北京时间当日作为 A 股交易日

... [Diff 已截断，原 diff 共 356633 字符；可按模块通过 --repo mcp-server-finance-data 单独导出]
```

### 仓库 `ai-finance-backend` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M README.md
 M app/api/v1/dashboard.py
 M app/api/v1/mcp_proxy.py
 M app/api/v1/strategy_operations.py
 M app/api/v1/trend_pullback.py
 M app/main.py
 M app/schemas/config.py
 M app/schemas/decision.py
 M app/services/decision_loader.py
 M app/services/mcp_client.py
 M app/services/position_service.py
 M app/services/risk.py
 M app/services/strategy_config.py
 M app/services/strategy_rule_service.py
 M app/services/submission.py
 M app/services/suggestions.py
 M app/services/trade_decision.py
 M infra/dev.local.finance-backend.plist
 M tests/conftest.py
 M tests/test_dashboard.py
 M tests/test_mcp_proxy.py
 M tests/test_risk.py
 M tests/test_strategy_operations.py
 M tests/test_suggestions.py
 M tests/test_trend_pullback.py
```
#### `git diff --stat`
```text
README.md                             |   2 +-
 app/api/v1/dashboard.py               |  22 +-
 app/api/v1/mcp_proxy.py               |   1 -
 app/api/v1/strategy_operations.py     | 218 ++++----
 app/api/v1/trend_pullback.py          |  37 +-
 app/main.py                           |  15 +
 app/schemas/config.py                 |   2 +-
 app/schemas/decision.py               |   6 +
 app/services/decision_loader.py       |  61 ++-
 app/services/mcp_client.py            |   3 +
 app/services/position_service.py      |  69 ++-
 app/services/risk.py                  | 119 ++++-
 app/services/strategy_config.py       |   2 +-
 app/services/strategy_rule_service.py |  26 +-
 app/services/submission.py            |   9 +-
 app/services/suggestions.py           | 979 +++++++++++++++++++++++++++++-----
 app/services/trade_decision.py        |  32 +-
 infra/dev.local.finance-backend.plist |   4 +-
 tests/conftest.py                     |  17 +
 tests/test_dashboard.py               |  13 +
 tests/test_mcp_proxy.py               |  46 +-
 tests/test_risk.py                    | 104 ++++
 tests/test_strategy_operations.py     | 254 ++++++++-
 tests/test_suggestions.py             | 785 +++++++++++++++++++++++++++
 tests/test_trend_pullback.py          |  19 +-
 25 files changed, 2511 insertions(+), 334 deletions(-)
```
#### `git diff`
```diff
diff --git a/README.md b/README.md
index 011ee45..280d6f3 100644
--- a/README.md
+++ b/README.md
@@ -64,7 +64,7 @@ tail -f /tmp/finance-backend.err                                  # 看日志
 
 - [指标选股扫描服务说明](docs/指标选股扫描服务重构说明.md)：当前 Dashboard 聚合入口、旧扫描 API 退役范围、历史表保留边界和异步 Job 目标。
 
-当前 Front 策略选股工作台只消费 `/api/v1/dashboard`。旧 `/screener/*`、`/indicator-screener/*` API 及对应 MCP Client 调用已从当前 Backend 代码删除；不再支持旧 Phase1/unified 同步扫描。Dashboard 候选上限为 50，不等于全市场扫描任务。
+当前 Front 实盘选股工作台（`/indicator-screener`）统一消费 `/api/v1/trend-pullback/candidates`（透传当前账户的 `strategy_overrides`）与 `/api/v1/dashboard`；新账户/默认策略已切换为 `trend_pullback_restart`（旧账户如仍绑定已下线的 `trend_following`，买入预检 fail-closed 提示切换，不静默修改历史配置）。买入预检 `/api/v1/strategy-operations/preflight` 向 MCP 透传 `execution_date`，按执行日前一交易日收盘价与执行日最新复权因子强制复核正式计划状态（`plan_status == "OFFICIAL"`）、未复权价格尺度（`price_scale == "unadjusted"`）、除权因子一致性、停牌状态、`Decimal("0.01")` 报价单位、A 股主板/双创/ST 涨跌停边界、`S < E < T` 且 ≥ 2R 与按含执行日的市场交易日历的 3 交易日有效期。旧 `/screener/*`、`/indicator-screener/*` 及浏览器代理白名单中的 `screener/trend-pool` 已退役。
 
 历史 `screener_run/screener_candidate` 表及 ORM 映射暂时保留，不在本轮删除或迁移数据；详见 [专项架构文档](https://github.com/lksharing0208/ai-finance-assistant/tree/main/docs/指标选股模块专项审计与正式重构设计)。
 
diff --git a/app/api/v1/dashboard.py b/app/api/v1/dashboard.py
index 653bc48..2b5a673 100644
--- a/app/api/v1/dashboard.py
+++ b/app/api/v1/dashboard.py
@@ -13,7 +13,7 @@ from ...models.user import User
 from ...schemas.decision import DashboardResponse
 from ...services.auth import resolve_account
 from ...services.decision_loader import load_dashboard
-from ...services.mcp_client import McpUnavailable
+from ...services.mcp_client import McpUnavailable, fetch_trend_conditions
 from ..deps import get_current_user
 
 router = APIRouter(prefix="/dashboard", tags=["dashboard"])
@@ -51,3 +51,23 @@ async def dashboard(
     except McpUnavailable as exc:
         raise HTTPException(status_code=503, detail=f"Dashboard 数据服务不可用：{exc}") from exc
     return DashboardResponse(**result)
+
+
+@router.get("/trend-conditions")
+async def trend_conditions(
+    as_of: date | None = None,
+    strategy: str | None = None,
+    account_id: int | None = None,
+    user: User = Depends(get_current_user),
+    session: Session = Depends(get_session),
+) -> dict:
+    """Account-authenticated trend confirmation condition catalogue."""
+
+    try:
+        resolve_account(session, user, account_id)
+    except ValueError as exc:
+        raise HTTPException(status_code=403, detail=str(exc)) from exc
+    try:
+        return await fetch_trend_conditions(as_of=as_of, strategy_id=strategy)
+    except McpUnavailable as exc:
+        raise HTTPException(status_code=503, detail=f"趋势确认条件服务不可用：{exc}") from exc
diff --git a/app/api/v1/mcp_proxy.py b/app/api/v1/mcp_proxy.py
index 604346f..c414193 100644
--- a/app/api/v1/mcp_proxy.py
+++ b/app/api/v1/mcp_proxy.py
@@ -27,7 +27,6 @@ _READ_EXACT_PATHS = {
     "themes/stocks",
     "stocks/list",
     "analysis/watchlist",
-    "screener/trend-pool",
     "dashboard/trend-conditions",
     "indicators",
     "sectors",
diff --git a/app/api/v1/strategy_operations.py b/app/api/v1/strategy_operations.py
index 0d7135b..4df0bc9 100644
--- a/app/api/v1/strategy_operations.py
+++ b/app/api/v1/strategy_operations.py
@@ -2,6 +2,7 @@
 
 from __future__ import annotations
 
+from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
 from datetime import date, datetime, timedelta
 from typing import Any
 from zoneinfo import ZoneInfo
@@ -23,15 +24,18 @@ from ...services.auth import resolve_account
 from ...services.config_service import get_config_values
 from ...services.mcp_client import (
     McpUnavailable,
-    fetch_market_decision,
     fetch_order_preflight,
 )
 from ..deps import get_current_user
 
 router = APIRouter(prefix="/strategy-operations", tags=["strategy-operations"])
 
-_DEFAULT_FETCH_MARKET_DECISION = fetch_market_decision
-_DEFAULT_FETCH_ORDER_PREFLIGHT = fetch_order_preflight
+def _plan_price(value: Any) -> Decimal | None:
+    try:
+        price = Decimal(str(value))
+    except InvalidOperation:
+        return None
+    return price if price.is_finite() and price > 0 else None
 
 
 def _scoped_strategy_overrides(
@@ -74,10 +78,15 @@ async def _evaluate_buy_preflight(
         workspace_id=user.workspace_id,
         account_id=account.id,
     )
-    active_strategy = str(config.get("active_strategy_id") or "trend_following")
+    active_strategy = str(config.get("active_strategy_id") or "trend_pullback_restart")
     overrides = _scoped_strategy_overrides(config, active_strategy)
     reasons: list[str] = []
 
+    if active_strategy == "trend_following":
+        reasons.append(
+            "当前账户仍绑定已下线的旧策略 trend_following，请在配置页切换至 trend_pullback_restart 后再执行买入"
+        )
+
     if strategy_id and strategy_id != active_strategy:
         reasons.append(
             f"买入策略必须匹配当前生效策略：{active_strategy}，收到 {strategy_id}"
@@ -96,76 +105,45 @@ async def _evaluate_buy_preflight(
     execution_day = effective_dt.date()
     if candidate_date > execution_day:
         reasons.append("候选日期不能晚于成交日期")
-    else:
-        # F26: Close-confirmed signals are only knowable after 15:00 Asia/Shanghai on candidate_date
-        if execution_day == candidate_date and (effective_dt.hour < 15):
-            reasons.append(
-                f"收盘确认信号在 {candidate_date.isoformat()} 15:00 前不可知，禁止用于当日盘中/开盘买入"
-            )
-        business_days = sum(
-            1
-            for offset in range(1, (execution_day - candidate_date).days + 1)
-            if (candidate_date + timedelta(days=offset)).weekday() < 5
+    elif execution_day == candidate_date and (effective_dt.hour < 15):
+        reasons.append(
+            f"收盘确认信号在 {candidate_date.isoformat()} 15:00 前不可知，禁止用于当日盘中/开盘买入"
         )
-        if business_days > 3:
-            reasons.append("策略计划已超过 3 个交易日有效期")
 
     settings = get_settings()
-    legacy_market_mocked = (
-        fetch_market_decision is not _DEFAULT_FETCH_MARKET_DECISION
-        and fetch_order_preflight is _DEFAULT_FETCH_ORDER_PREFLIGHT
-        and not (settings.mcp_token and settings.mcp_rest_token)
-    )
-    if legacy_market_mocked:
-        try:
-            market = await fetch_market_decision(as_of=candidate_date)
-        except McpUnavailable as exc:
-            raise HTTPException(
-                status_code=503,
-                detail=f"无法校验正式市场门禁，已拒绝买入：{exc}",
-            ) from exc
-        gate = dict(market.get("trade_gate") or {})
-        can_open = bool(gate.get("can_open"))
-        mcp_preflight = {
-            "ok": True,
-            "as_of": candidate_date.isoformat(),
-            "meta": dict(market.get("meta") or {"trade_date": candidate_date.isoformat(), "is_official": True}),
-            "trade_gate": gate,
-            "data_quality": {"status": "ok", "warnings": [], "sources": []},
-            "items": [
-                {
-                    "stock_code": stock_code,
-                    "as_of": candidate_date.isoformat(),
-                    "trade_date": candidate_date.isoformat(),
-                    "strategy_id": active_strategy,
-                    "entry_cap": entry_cap,
-                    "levels": {},
-                    "executable": can_open,
-                    "reasons": [] if can_open else list(gate.get("reasons") or []),
-                }
-            ],
-        }
-    else:
-        try:
-            mcp_preflight = await fetch_order_preflight(
-                [stock_code],
-                as_of=candidate_date,
-                strategy_id=active_strategy,
-                strategy_overrides=overrides,
+    try:
+        mcp_preflight = await fetch_order_preflight(
+            [stock_code],
+            as_of=candidate_date,
+            execution_date=execution_day,
+            strategy_id=active_strategy,
+            strategy_overrides=overrides,
+        )
+    except McpUnavailable as exc:
+        raise HTTPException(status_code=503, detail=f"无法完成策略与市场门禁预检：{exc}") from exc
+
+    # Prefer market trading calendar returned by MCP when validating the 3-session window
+    if candidate_date <= execution_day:
+        raw_cal = mcp_preflight.get("market_trade_dates") or []
+        cal_dates: list[date] = []
+        for raw_d in raw_cal:
+            try:
+                cal_dates.append(date.fromisoformat(str(raw_d)[:10]))
+            except ValueError:
+                continue
+        if cal_dates and max(cal_dates) >= execution_day:
+            sessions_elapsed = sum(1 for d in cal_dates if candidate_date < d <= execution_day)
+        else:
+            sessions_elapsed = sum(
+                1
+                for offset in range(1, (execution_day - candidate_date).days + 1)
+                if (candidate_date + timedelta(days=offset)).weekday() < 5
             )
-            if fetch_market_decision is not _DEFAULT_FETCH_MARKET_DECISION:
-                market = await fetch_market_decision(as_of=candidate_date)
-                if isinstance(market, dict) and "trade_gate" in market:
-                    mcp_preflight = {
-                        **mcp_preflight,
-                        "trade_gate": market.get("trade_gate") or {},
-                    }
-        except McpUnavailable as exc:
-            raise HTTPException(
-                status_code=503,
-                detail=f"无法完成策略与市场门禁预检，已拒绝买入：{exc}",
-            ) from exc
+        if sessions_elapsed > 3:
+            reasons.append("策略计划已超过 3 个交易日有效期")
 
+    if (mcp_preflight.get("meta") or {}).get("is_official") is not True:
+        reasons.append("缺少正式收盘计划证据")
     gate = dict(mcp_preflight.get("trade_gate") or {})
     if not bool(gate.get("can_open")):
         reasons.append(
@@ -182,50 +160,69 @@ async def _evaluate_buy_preflight(
         ),
         None,
     )
-    effective_entry_cap = entry_cap
-    effective_planned_stop = planned_stop_price
+    effective_entry_cap = None
+    effective_planned_stop = None
     if matched_item is None:
         reasons.append(f"预检未返回标的 {stock_code} 的策略证据")
     else:
+        if matched_item.get("is_suspended") is True:
+            reasons.append("标的在评估日停牌或无有效行情，禁止买入")
+        plan_status = matched_item.get("plan_status")
+        if plan_status is not None and str(plan_status) != "OFFICIAL":
+            missing_plan_reasons = matched_item.get("plan_missing_reasons") or []
+            if missing_plan_reasons:
+                reasons.extend(str(r) for r in missing_plan_reasons if r)
+            else:
+                reasons.append(f"权威正式交易计划未就绪（{plan_status}），禁止买入")
+        price_scale = matched_item.get("price_scale")
+        if price_scale is not None and str(price_scale) != "unadjusted":
+            reasons.append(f"交易计划价格尺度 ({price_scale}) 非未复权可执行尺度，禁止执行")
+        anchor_adj = matched_item.get("adj_factor_at_anchor")
+        cur_adj = matched_item.get("current_adj_factor")
+        if anchor_adj is not None and cur_adj is not None:
+            try:
+                if abs(float(cur_adj) - float(anchor_adj)) > 1e-6:
+                    reasons.append("信号日至执行日发生除权，计划价格尺度已变化，请按最新除权价重算计划")
+            except (TypeError, ValueError):
+                reasons.append("复权因子校验异常，禁止执行")
+
         levels = matched_item.get("levels") if isinstance(matched_item.get("levels"), dict) else {}
-        if levels.get("chase_cap") is not None and float(levels["chase_cap"]) > 0:
-            effective_entry_cap = float(levels["chase_cap"])
-        elif matched_item.get("entry_cap") is not None:
-            effective_entry_cap = float(matched_item["entry_cap"])
-
-        # F17: Always use authoritative plan stop/target when present; reject client conflict or missing target
-        auth_stop = (
-            float(levels["risk"])
-            if levels.get("risk") is not None and float(levels["risk"]) > 0
-            else None
-        )
-        auth_target = (
-            float(levels["sell1"])
-            if levels.get("sell1") is not None and float(levels["sell1"]) > 0
-            else None
-        )
-        if auth_stop is not None:
-            if (
-                planned_stop_price is not None
-                and abs(float(planned_stop_price) - auth_stop) > 0.01
-            ):
-                reasons.append(
-                    f"提交止损价 {float(planned_stop_price):.3f} 与权威计划止损 {auth_stop:.3f} 不一致"
+        cap = _plan_price(levels.get("chase_cap", matched_item.get("entry_cap")))
+        stop = _plan_price(levels.get("risk"))
+        target = _plan_price(levels.get("sell1"))
+        entry = _plan_price(price)
+        tick = _plan_price(matched_item.get("tick_size") or "0.01") or Decimal("0.01")
+        if cap is None or stop is None or target is None:
+            reasons.append("权威计划缺少有效的追价上限、止损或目标，无法校验 2R")
+        effective_entry_cap = float(cap) if cap is not None else None
+        effective_planned_stop = float(stop) if stop is not None else None
+        if planned_stop_price is not None and _plan_price(planned_stop_price) != stop:
+            reasons.append("提交止损与权威计划不一致")
+        if entry is None or entry % tick != 0:
+            reasons.append(f"拟成交价须为有效的人民币报价单位（{tick} 元）整数倍")
+        else:
+            if stop is not None and target is not None:
+                if not stop < entry < target or target - entry < 2 * (entry - stop):
+                    reasons.append("按拟成交价与权威止损、目标复核未达到最低 2R")
+            prev_close = _plan_price(matched_item.get("prev_close"))
+            if prev_close is not None:
+                digits = stock_code.split(".")[0]
+                is_st = bool(matched_item.get("is_st"))
+                is_growth = (
+                    matched_item.get("board") == "growth"
+                    or digits.startswith(("300", "301", "688"))
                 )
-            effective_planned_stop = auth_stop
-
-        if price is not None and effective_planned_stop is not None:
-            if auth_target is not None:
-                if float(price) >= auth_target:
-                    reasons.append(f"拟成交价 {float(price):.3f} 不低于目标价 {auth_target:.3f}")
-                elif float(price) > float(effective_planned_stop):
-                    rr = (auth_target - float(price)) / (float(price) - float(effective_planned_stop))
-                    if rr < 2.0 - 1e-6:
-                        reasons.append(
-                            f"按拟成交价 {float(price):.3f} 与权威计划止损/目标计算的盈亏比 {rr:.2f}R 低于 V2.0 最低门槛 2.0R"
-                        )
-            elif not legacy_market_mocked and levels:
-                reasons.append("权威交易计划缺少目标价 sell1，无法校验最低 2.0R 盈亏比")
+                pct_limit = Decimal("0.05") if is_st else (Decimal("0.20") if is_growth else Decimal("0.10"))
+                limit_up = (prev_close * (Decimal("1") + pct_limit)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
+                limit_down = (prev_close * (Decimal("1") - pct_limit)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
+                if entry > limit_up or entry < limit_down:
+                    reasons.append(
+                        f"拟成交价 {entry:.2f} 超出 A 股涨跌停范围 [{limit_down:.2f}, {limit_up:.2f}]"
+                    )
+        if matched_item.get("strategy_id") != active_strategy or not all(
+            matched_item.get(key) for key in ("plan_id", "rule_hash", "rule_version")
+        ):
+            reasons.append("权威计划的策略或版本标识缺失、不匹配")
         item_date = (
             matched_item.get("trade_date")
             or matched_item.get("as_of")
@@ -428,6 +425,11 @@ async def create_operation(
                 status_code=409,
                 detail=f"提交的 rule_hash 与最新权威规则不一致，请重新预检",
             )
+        if auth_rule_version != payload.rule_version:
+            raise HTTPException(status_code=409, detail="规则版本已变化，请重新预检")
+        payload.planned_stop_price = float(preflight["levels"]["risk"])
+        payload.planned_take_profit_price = float(preflight["levels"]["sell1"])
+        payload.entry_cap = preflight["entry_cap"]
         if auth_plan_id:
             payload.plan_id = str(auth_plan_id)
         if auth_rule_hash:
diff --git a/app/api/v1/trend_pullback.py b/app/api/v1/trend_pullback.py
index 5ad7f14..04d484f 100644
--- a/app/api/v1/trend_pullback.py
+++ b/app/api/v1/trend_pullback.py
@@ -1,12 +1,16 @@
-"""V2.0 突破—回踩—再启动候选池接口（服务端代理 MCP 状态机引擎）。"""
+"""V2.0 突破—回踩—再启动候选池接口（服务端代理 MCP 状态机引擎 + 账户上下文）。"""
 
 from __future__ import annotations
 
 from datetime import date
 
 from fastapi import APIRouter, Depends, HTTPException, Query
+from sqlalchemy.orm import Session
 
+from ...core.db import get_session
 from ...models.user import User
+from ...services.auth import resolve_account
+from ...services.config_service import get_config_values
 from ...services.mcp_client import McpUnavailable, fetch_trend_pullback_candidates
 from ..deps import get_current_user
 
@@ -17,13 +21,34 @@ router = APIRouter(prefix="/trend-pullback", tags=["trend-pullback"])
 async def candidates(
     as_of: date | None = Query(default=None, alias="date"),
     candidate_limit: int = Query(default=20, ge=1, le=100),
+    account_id: int | None = None,
     user: User = Depends(get_current_user),
+    session: Session = Depends(get_session),
 ) -> dict:
-    """返回 MCP V2.0 突破—回踩—再启动状态机候选列表与交易计划证据。"""
+    """返回 MCP V2.0 突破—回踩—再启动状态机候选列表、观察态、覆盖范围与交易计划证据。"""
     try:
-        return await fetch_trend_pullback_candidates(
+        account = resolve_account(session, user, account_id)
+    except ValueError as exc:
+        raise HTTPException(status_code=403, detail=str(exc)) from exc
+    cfg = get_config_values(
+        session,
+        workspace_id=user.workspace_id,
+        account_id=account.id,
+    )
+    active_strategy = str(cfg.get("active_strategy_id") or "trend_pullback_restart")
+    raw_overrides = cfg.get("strategy_overrides") or {}
+    if isinstance(raw_overrides, dict):
+        scoped_overrides = raw_overrides.get("trend_pullback_restart")
+        overrides = scoped_overrides if isinstance(scoped_overrides, dict) else (
+            raw_overrides if active_strategy == "trend_pullback_restart" else {}
+        )
+    else:
+        overrides = {}
+    try:
+        payload = await fetch_trend_pullback_candidates(
             as_of=as_of,
             candidate_limit=candidate_limit,
+            strategy_overrides=overrides,
         )
     except McpUnavailable as exc:
         raise HTTPException(
@@ -33,3 +58,9 @@ async def candidates(
                 "message": f"无法获取 V2.0 突破-回踩-再启动候选池：{exc}",
             },
         ) from exc
+    return {
+        **payload,
+        "account_id": account.id,
+        "active_strategy_id": active_strategy,
+        "execution_enabled": active_strategy == "trend_pullback_restart",
+    }
diff --git a/app/main.py b/app/main.py
index 5cea884..32f6170 100644
--- a/app/main.py
+++ b/app/main.py
@@ -10,12 +10,14 @@ from contextlib import asynccontextmanager
 
 from fastapi import FastAPI
 from fastapi.middleware.cors import CORSMiddleware
+from sqlalchemy import update
 
 from . import __version__
 from .api.router import api_router
 from .core.bootstrap import ensure_default_workspace
 from .core.config import get_settings
 from .core.db import get_session_factory
+from .models.screener import ScreenerRun
 from .services.auction_scheduler import start_auction_scheduler, stop_auction_scheduler
 
 
@@ -28,6 +30,19 @@ async def lifespan(app: FastAPI):
             ensure_default_workspace(session)
     except Exception:  # noqa: BLE001 - 数据库不可用时也要能起服务（健康检查会如实报 degraded）
         pass
+    try:
+        with get_session_factory()() as session:
+            session.execute(
+                update(ScreenerRun)
+                .where(ScreenerRun.status == "RUNNING")
+                .values(
+                    status="FAILED",
+                    warnings=["Backend 重启导致扫描任务中断，请重新发起扫描。"],
+                )
+            )
+            session.commit()
+    except Exception:  # noqa: BLE001 - 旧环境未迁移时不阻断健康服务启动
+        pass
     scheduler_task, scheduler_stop = start_auction_scheduler()
     try:
         yield
diff --git a/app/schemas/config.py b/app/schemas/config.py
index a7054a7..a92670c 100644
--- a/app/schemas/config.py
+++ b/app/schemas/config.py
@@ -35,7 +35,7 @@ class ConfigValues(BaseModel):
     drawdown_reduce_pct: float = Field(default=0.05, ge=0.01, le=0.30)
     drawdown_half_pct: float = Field(default=0.08, ge=0.02, le=0.40)
     drawdown_stop_pct: float = Field(default=0.12, ge=0.03, le=0.50)
-    active_strategy_id: str = Field(default="trend_following", min_length=1, max_length=48)
+    active_strategy_id: str = Field(default="trend_pullback_restart", min_length=1, max_length=48)
     strategy_overrides: dict[str, dict[str, Any]] = Field(default_factory=dict)
 
     @model_validator(mode="after")
diff --git a/app/schemas/decision.py b/app/schemas/decision.py
index ca5a532..560a4ff 100644
--- a/app/schemas/decision.py
+++ b/app/schemas/decision.py
@@ -48,3 +48,9 @@ class DashboardResponse(TradeDecisionResponse):
     candidates: list[dict[str, Any]] = Field(default_factory=list)
     holding_indicators: list[dict[str, Any]] = Field(default_factory=list)
     mcp_data_quality: dict[str, Any] = Field(default_factory=dict)
+    strategy_context: dict[str, Any] = Field(default_factory=dict)
+    trend_conditions: dict[str, Any] = Field(default_factory=dict)
+    industry_trend_candidates: list[dict[str, Any]] = Field(default_factory=list)
+    concept_trend_candidates: list[dict[str, Any]] = Field(default_factory=list)
+    trend_board_status: dict[str, Any] = Field(default_factory=dict)
+    candidate_forward: dict[str, Any] = Field(default_factory=dict)
diff --git a/app/services/decision_loader.py b/app/services/decision_loader.py
index 0d48ec1..df1781c 100644
--- a/app/services/decision_loader.py
+++ b/app/services/decision_loader.py
@@ -59,6 +59,7 @@ async def load_dashboard(
     }
     prices: dict[str, float] = {}
     atrs: dict[str, float] = {}
+    ema20s: dict[str, float] = {}
     price_dates: dict[str, str] = {}
     price_warnings: list[str] = []
     for code in codes:
@@ -69,6 +70,8 @@ async def load_dashboard(
                 price_dates[code] = str(indicator["trade_date"])
             if indicator.get("atr14") is not None:
                 atrs[code] = float(indicator["atr14"])
+            if indicator.get("ema20") is not None:
+                ema20s[code] = float(indicator["ema20"])
         else:
             price_warnings.append(f"{code}: 缺少统一指标快照")
 
@@ -83,6 +86,7 @@ async def load_dashboard(
         peak_equity=peak_equity or equity,
         prices=prices,
         atrs=atrs,
+        ema20s=ema20s,
         price_dates=price_dates,
         market_data_warnings=price_warnings,
         workspace_id=workspace_id,
@@ -112,10 +116,64 @@ async def load_dashboard(
             "status": "missing",
             "label": "指标缺失",
         }
+    holding_action_by_code = {
+        str(act.get("stock_code")): act
+        for act in (decision.get("position_actions") or [])
+        if act.get("stock_code")
+    }
+    enriched_candidates: list[dict] = []
+    for cand in overview.get("candidates") or []:
+        code = str(cand.get("stock_code") or "")
+        h_act = holding_action_by_code.get(code)
+        enriched_candidates.append(
+            {
+                **cand,
+                "is_holding": bool(h_act is not None),
+                "holding_stage": h_act.get("stage") if h_act else None,
+                "holding_action": h_act.get("action") if h_act else None,
+                "holding_action_label": h_act.get("action_label") if h_act else None,
+            }
+        )
     decision["market_overview"] = overview.get("market") or {}
-    decision["candidates"] = overview.get("candidates") or []
+    decision["candidates"] = enriched_candidates
     decision["holding_indicators"] = overview.get("holdings") or []
     decision["mcp_data_quality"] = overview.get("data_quality") or {}
+    trend_conditions = overview.get("trend_conditions") or {}
+    decision["trend_conditions"] = trend_conditions
+    decision["industry_trend_candidates"] = overview.get("industry_trend_candidates") or []
+    decision["concept_trend_candidates"] = overview.get("concept_trend_candidates") or []
+    decision["trend_board_status"] = overview.get("trend_board_status") or {}
+    decision["candidate_forward"] = overview.get("candidate_forward") or {}
+    raw_strategy_ctx = overview.get("strategy_context")
+    if isinstance(raw_strategy_ctx, dict) and raw_strategy_ctx:
+        decision["strategy_context"] = raw_strategy_ctx
+    elif trend_conditions:
+        strategy_id = str(trend_conditions.get("strategy_id") or "trend_pullback_restart")
+        decision["strategy_context"] = {
+            "active_strategy_id": strategy_id,
+            "active": {
+                "strategy_id": strategy_id,
+                "strategy_name": (
+                    "趋势回踩再启动"
+                    if strategy_id == "trend_pullback_restart"
+                    else "趋势跟随突破"
+                ),
+                "rule_version": trend_conditions.get("rule_version"),
+                "effective_rule_version": trend_conditions.get("rule_version"),
+                "strategy_rule_version": trend_conditions.get("strategy_rule_version"),
+                "rule_hash": trend_conditions.get("rule_hash"),
+                "effective_rule_hash": trend_conditions.get("rule_hash"),
+                "strategy_rule_hash": trend_conditions.get("strategy_rule_hash"),
+                "shared_screening_rule_version": trend_conditions.get("shared_screening_rule_version"),
+                "shared_screening_rule_hash": trend_conditions.get("shared_screening_rule_hash"),
+                "rule_binding_ok": trend_conditions.get("rule_binding_ok"),
+                "parameters": trend_conditions.get("parameters") or {},
+                "conditions": trend_conditions.get("conditions") or [],
+                "config_hash": (decision.get("meta") or {}).get("config_hash"),
+            },
+        }
+    else:
+        decision["strategy_context"] = {}
     return decision
 
 
@@ -155,6 +213,7 @@ async def load_trade_decision(
         peak_equity=peak_equity or equity,
         prices=quotes.get("prices") or {},
         atrs=quotes.get("atrs") or {},
+        ema20s=quotes.get("ema20s") or {},
         price_dates=quotes.get("price_dates") or {},
         market_data_warnings=quotes.get("warnings") or [],
         workspace_id=workspace_id,
diff --git a/app/services/mcp_client.py b/app/services/mcp_client.py
index a53bd05..f39650a 100644
--- a/app/services/mcp_client.py
+++ b/app/services/mcp_client.py
@@ -436,6 +436,7 @@ async def fetch_order_preflight(
     codes: list[str],
     *,
     as_of: date | None = None,
+    execution_date: date | None = None,
     strategy_id: str = "trend_following",
     strategy_overrides: dict[str, Any] | None = None,
 ) -> dict:
@@ -448,6 +449,8 @@ async def fetch_order_preflight(
     }
     if as_of:
         body["date"] = as_of.isoformat()
+    if execution_date:
+        body["execution_date"] = execution_date.isoformat()
     async with httpx.AsyncClient(timeout=30.0) as client:
         return await _post(client, "/api/strategy/preflight-orders", body)
 
diff --git a/app/services/position_service.py b/app/services/position_service.py
index 3bd0a9b..51b1afd 100644
--- a/app/services/position_service.py
+++ b/app/services/position_service.py
@@ -95,17 +95,60 @@ def compute_size_payload(payload, config: dict | None = None) -> PositionSize:
     )
 
 
+def _executed_position_actions(session: Session | None, position: Position) -> set[str]:
+    """根据持仓当前阶段与历史减仓流水识别已执行的阶段性动作，防止重复减半。"""
+
+    done: set[str] = set()
+    stage = str(getattr(position, "stage", None) or "initial").lower()
+    if stage in {"realized", "trailing", "deviation"}:
+        done.add("realize_half")
+    if stage == "deviation":
+        done.add("deviation_reduce")
+    if stage == "time_stop":
+        done.add("time_stop_half")
+    if session is None or not hasattr(session, "execute") or not getattr(position, "id", None):
+        return done
+    try:
+        rows = (
+            session.execute(
+                select(TradeLog).where(
+                    TradeLog.position_id == position.id,
+                    TradeLog.action == "reduce",
+                )
+            )
+            .scalars()
+            .all()
+        )
+        for row in rows:
+            note = str(getattr(row, "note", "") or "").lower()
+            if "乖离" in note or "deviation" in note:
+                done.add("deviation_reduce")
+            elif "时间止损" in note or "time_stop" in note:
+                done.add("time_stop_half")
+            else:
+                done.add("realize_half")
+    except Exception:  # noqa: BLE001
+        pass
+    return done
+
+
 def advance_position(
-    session: Session, position: Position, *, current_price: float, atr: float | None = None,
-    held_days: int | None = None, apply: bool = False,
+    session: Session,
+    position: Position,
+    *,
+    current_price: float,
+    atr: float | None = None,
+    ema20: float | None = None,
+    held_days: int | None = None,
+    apply: bool = False,
 ) -> dict:
     """推进持仓阶段。默认只给建议；`apply=True` 时才把止损/阶段/峰值写回。"""
 
-    settings = get_settings()
     entry = float(position.entry_price)
     stop = float(position.current_stop)
     peak = max(float(position.peak_close or entry), current_price)
     days = held_days if held_days is not None else 0
+    executed_actions = _executed_position_actions(session, position)
     advice = progress_stage(
         entry_price=entry,
         initial_stop=float(position.initial_stop),
@@ -115,6 +158,9 @@ def advance_position(
         entry_atr=atr or (float(position.entry_atr) if position.entry_atr else None),
         peak_close=peak,
         current_stop=stop,
+        stage=position.stage,
+        ema20=ema20,
+        executed_actions=executed_actions,
     )
     advice["position_id"] = position.id
     advice["stock_code"] = position.stock_code
@@ -124,10 +170,14 @@ def advance_position(
     if apply:
         new_stop = advice.get("suggested_stop") or advice.get("target_stop")
         if new_stop is not None:
-            if new_stop < stop:
+            if new_stop < stop - 1e-6:
                 advice["rejected_reason"] = (
                     f"止损不允许下移（{stop:.3f} → {new_stop:.3f}），已忽略"
                 )
+            elif new_stop <= stop + 1e-6:
+                advice["rejected_reason"] = (
+                    f"止损已处于 {stop:.3f}，无需重复确认"
+                )
             else:
                 position.current_stop = new_stop
         if advice["action"] == "stop_out":
@@ -142,16 +192,19 @@ def advance_position(
             position.stage = STAGE_CLOSED
         elif advice["action"] == "realize_half":
             position.stage = "realized"
-        elif advice["action"] == "move_to_breakeven":
+        elif advice["action"] == "move_to_breakeven" and not advice.get("rejected_reason"):
             position.stage = "breakeven"
-        elif advice["action"] == "update_trailing":
-            position.stage = "trailing"
+        elif advice["action"] == "update_trailing" and not advice.get("rejected_reason"):
+            if position.stage in {"initial", "breakeven"}:
+                position.stage = "trailing"
         elif advice["action"] == "deviation_reduce":
             position.stage = "deviation"
+        elif advice["action"] == "time_stop_half":
+            position.stage = "time_stop"
         position.peak_close = peak
         session.commit()
         session.refresh(position)
-        advice["applied"] = True
+        advice["applied"] = not bool(advice.get("rejected_reason"))
         advice["stage"] = position.stage
         # 把真正生效的止损回传：调用方才知道系统把止损放到了哪
         advice["suggested_stop"] = float(position.current_stop)
diff --git a/app/services/risk.py b/app/services/risk.py
index 1a2112a..faa74f9 100644
--- a/app/services/risk.py
+++ b/app/services/risk.py
@@ -249,6 +249,9 @@ def progress_stage(
     entry_atr: float | None = None,
     peak_close: float | None = None,
     current_stop: float | None = None,
+    stage: str | None = None,
+    ema20: float | None = None,
+    executed_actions: Sequence[str] | set[str] | None = None,
 ) -> dict:
     """持仓状态机（v3.0 表 7）。返回建议动作，不直接改数据——改数据由服务层做。
 
@@ -262,6 +265,20 @@ def progress_stage(
     r_multiple = (current_close - entry_price) / risk_per_share
     peak = max(peak_close or current_close, current_close)
     stop = current_stop if current_stop is not None else initial_stop
+    norm_stage = str(stage or "initial").lower()
+    done = {str(item).lower() for item in (executed_actions or ())}
+    already_realized = (
+        norm_stage in {"realized", "trailing", "deviation"}
+        or "realize_half" in done
+    )
+    already_deviation = (
+        norm_stage == "deviation"
+        or "deviation_reduce" in done
+    )
+    already_time_half = (
+        norm_stage == "time_stop"
+        or "time_stop_half" in done
+    )
 
     # 1) 止损优先：跌破当前止损（含跳空）无条件离场
     if current_close <= stop:
@@ -270,36 +287,80 @@ def progress_stage(
             "r_multiple": round(r_multiple, 3),
             "reason": f"收盘 {current_close:.2f} 跌破止损 {stop:.2f}，无条件离场",
         }
-    # 2) 时间止损（第 5 日 <0.5R 减半；第 10 日 <1R 清仓）
+    # 2) 时间止损（第 10 日 <1R 清仓；第 5 日 <0.5R 首次减半）
     if held_days >= 10 and r_multiple < 1.0:
-        return {"action": "time_stop_exit", "r_multiple": round(r_multiple, 3),
-                "reason": f"第 {held_days} 个交易日浮盈仅 {r_multiple:.2f}R（<1R），时间止损清仓"}
-    if held_days >= 5 and r_multiple < 0.5:
-        return {"action": "time_stop_half", "r_multiple": round(r_multiple, 3),
-                "reason": f"第 {held_days} 个交易日浮盈仅 {r_multiple:.2f}R（<0.5R），先减一半"}
-    # 3) 2R 兑现一半
-    if r_multiple >= 2.0:
-        return {"action": "realize_half", "r_multiple": round(r_multiple, 3),
-                "reason": f"浮盈 {r_multiple:.2f}R 达到 2R，卖出一半（按 100 股取整）"}
-    # 4) 1R 保本
-    if r_multiple >= 1.0:
-        # v3.0 要求上移到"成本价**上方**可覆盖交易成本的位置"，不是刚好等于成本：
-        # 佣金+印花税+过户费+单边滑点约 0.15%（保守取 0.3% 缓冲区）
-        breakeven_stop = round(entry_price * 1.003, 3)
-        return {"action": "move_to_breakeven", "r_multiple": round(r_multiple, 3),
-                "target_stop": breakeven_stop,
-                "reason": f"浮盈 {r_multiple:.2f}R 达到 1R，止损上移到成本价上方（含费用）"}
-    # 5) 乖离减仓：收盘高于 EMA20 超过 4 倍 ATR（EMA20 由 MCP 提供，这里只做判断）
-    if entry_atr and peak > entry_price + 4 * entry_atr:
-        return {"action": "deviation_reduce", "r_multiple": round(r_multiple, 3),
-                "reason": f"价格偏离已达 4 倍 ATR（ATR={entry_atr:.3f}），可再减三分之一"}
-    if entry_atr:
-        return {"action": "update_trailing", "r_multiple": round(r_multiple, 3),
-                "suggested_stop": trailing_stop(
-                    peak_clo

... [Diff 已截断，原 diff 共 151529 字符；可按模块通过 --repo ai-finance-backend 单独导出]
```

### 仓库 `ai-finance-frontend` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M README.md
 M src/App.vue
 M src/api/backend.ts
 M src/api/types.ts
 M src/components/CandidateOperationDialog.vue
 M src/components/PullbackCandidatePool.vue
 M src/components/ScreenerCandidateDetail.vue
 M src/views/DashboardView.vue
 M src/views/IndicatorScreenerView.vue
 M src/views/SuggestionsView.vue
 D src/views/TrendBoardsView.vue
 D src/views/TrendConditionsView.vue
```
#### `git diff --stat`
```text
README.md                                   |   2 +-
 src/App.vue                                 |   6 +-
 src/api/backend.ts                          |   8 -
 src/api/types.ts                            |  33 +-
 src/components/CandidateOperationDialog.vue | 107 +++-
 src/components/PullbackCandidatePool.vue    |  26 +-
 src/components/ScreenerCandidateDetail.vue  | 151 ++++--
 src/views/DashboardView.vue                 |   3 +-
 src/views/IndicatorScreenerView.vue         | 731 +++++++++------------------
 src/views/SuggestionsView.vue               | 748 ++++++++++++++++++++++++----
 src/views/TrendBoardsView.vue               | 391 ---------------
 src/views/TrendConditionsView.vue           | 570 ---------------------
 12 files changed, 1162 insertions(+), 1614 deletions(-)
```
#### `git diff`
```diff
diff --git a/README.md b/README.md
index a365081..8b60aea 100644
--- a/README.md
+++ b/README.md
@@ -23,7 +23,7 @@ Vue 3 + TypeScript + Vite 实现的 A 股交易决策与复盘界面。产品规
 
 - [指标选股工作台重构说明](docs/指标选股工作台重构说明.md)：Dashboard 策略选股工作台现状、目标分区、兼容接口与 Front 硬约束。
 
-当前 `/indicator-screener` 已迁移为策略选股工作台：页面统一读取 Backend `/dashboard` 决策快照中的候选、市场闸门和账户组合风险，不再调用 Phase1 20 项规则配置和旧同步扫描接口。旧 `/screener/*` 和 `/indicator-screener/*` API、MCP MA/Phase1 扫描入口已从当前代码移除；历史扫描数据表保留，不在此轮清理。当前 Dashboard 聚合接口最多返回 50 条；服务端异步扫描 Job、多策略分页和完整候选池仍待后续实施。Front 不定义规则真相，不允许关闭系统硬门禁/策略必需条件，不将候选显示为交易授权。
+当前 `/indicator-screener` 已升级为 V2.0 实盘选股工作台：页面统一读取 Backend `/api/v1/trend-pullback/candidates` 与 `/api/v1/dashboard`，展示全市场扫描覆盖统计（`universe_coverage`）、5 阶段状态筛选（可执行 / 止跌确认 / 回踩 / 突破 / 平台 / 过期失效 / 缺失）、突破日冻结五组证据与当日复核分离、RSI 重叠区间及待确认规则提示（`pending_confirmations`）。旧 `marketTrendPool`（`/mcp/screener/trend-pool`）前端封装已移除。买入弹窗（`CandidateOperationDialog.vue`）强制先执行 Backend 预检，并在账户、报价、数量或手续费任一变动时立即失效旧预检结果；当 `plan_status !== "OFFICIAL"` 或预检未放行时禁用提交。Front 严禁直连 MCP、严禁本地计算指标/评分/止损/风险、严禁缺失值填零。
 
 ## 页面导航
 
diff --git a/src/App.vue b/src/App.vue
index 1fb6a1d..420025b 100644
--- a/src/App.vue
+++ b/src/App.vue
@@ -13,13 +13,11 @@ const route = useRoute()
 /**
  * 导航只有一处定义，侧栏与底部 tab 共用。
  *
- * 趋势板块后接指标选股；普通板块强度页仍可从板块详情链接访问。
+ * 实盘选股紧随大盘；普通板块强度页仍可从板块详情链接访问。
  */
 const navItems = [
   { to: '/', label: '大盘', short: '大盘', icon: '◎' },
-  { to: '/trend-boards', label: '趋势板块', short: '板块', icon: '▤' },
-  { to: '/indicator-screener', label: '指标选股', short: '指标', icon: '≋' },
-  { to: '/indicator-trades', label: '指标交易操作', short: '交易', icon: '↕' },
+  { to: '/indicator-screener', label: '实盘选股', short: '选股', icon: '≋' },
   { to: '/premarket', label: '盘前解读', short: '盘前', icon: '◐' },
   { to: '/focus', label: '关注清单与主题', short: '关注', icon: '◇' },
   { to: '/positions', label: '我的持仓', short: '持仓', icon: '▦' },
diff --git a/src/api/backend.ts b/src/api/backend.ts
index 9083f49..30d1b45 100644
--- a/src/api/backend.ts
+++ b/src/api/backend.ts
@@ -21,7 +21,6 @@ import type {
   TrendBoardOverviewResponse,
   TrendBoardStocksResponse,
   TrendConditionsResponse,
-  TrendPoolResponse,
   TrendPullbackCandidatesResponse,
   TradeDecision,
   UnifiedStrategyDecision,
@@ -573,13 +572,6 @@ export const backendApi = {
         strategy: params?.strategy,
       }),
     ),
-  marketTrendPool: (params?: {
-    date?: string
-    industry?: boolean
-    rs?: boolean
-    limit?: number
-    include_rejected?: boolean
-  }) => request<TrendPoolResponse>(withQuery('/mcp/screener/trend-pool', params || {})),
   marketIndustryStatus: (params?: { date?: string; top_n?: number }) =>
     request<Record<string, unknown>>(withQuery('/mcp/sectors/status', params || {})),
   trendPullbackCandidates: (params?: { as_of?: string; candidate_limit?: number }) =>
diff --git a/src/api/types.ts b/src/api/types.ts
index ee52908..117f848 100644
--- a/src/api/types.ts
+++ b/src/api/types.ts
@@ -162,18 +162,39 @@ export interface PremarketResponse extends ApiEnvelope {
   warnings: string[]
 }
 
+export interface UniverseCoverage {
+  expected_universe?: number
+  skipped?: Record<string, number>
+  min_list_date?: string | null
+}
+
+export interface PendingRuleConfirmation {
+  key: string
+  status: string
+  reason: string
+}
+
 export interface TrendPullbackCandidatesResponse extends ApiEnvelope {
-  as_of: string
+  as_of: string | null
+  strategy_version?: string
+  indicator_version?: string
+  strategy_status?: string
   strategy_context: Record<string, unknown>
   calculation_mode: 'persisted_daily_cache' | 'dynamic_full_scan' | string
+  universe_coverage?: UniverseCoverage
+  pending_confirmations?: PendingRuleConfirmation[]
   stats: {
     evaluated: number
     eligible: number
+    watching?: number
+    state_counts?: Record<string, number>
     unknown: number
     returned: number
   }
   candidates: DashboardCandidate[]
-  market_gate: TradeGate
+  watching?: DashboardCandidate[]
+  market_gate?: TradeGate
+  account_id?: number
   active_strategy_id?: string
   execution_enabled?: boolean
   warnings: string[]
@@ -460,6 +481,14 @@ export interface DashboardCandidate {
   grade: string
   eligible: boolean
   signal: string
+  state?: string
+  plan_status?: string
+  plan_missing_reasons?: string[]
+  price_scale?: string
+  price_scale_anchor_date?: string | null
+  tick_size?: string
+  pending_confirmations?: PendingRuleConfirmation[]
+  event_dates?: Record<string, string | null>
   evidence: Record<string, unknown>
   failures: string[]
   missing: string[]
diff --git a/src/components/CandidateOperationDialog.vue b/src/components/CandidateOperationDialog.vue
index 1914dd8..30b72a7 100644
--- a/src/components/CandidateOperationDialog.vue
+++ b/src/components/CandidateOperationDialog.vue
@@ -4,6 +4,7 @@ import { computed, ref, watch } from 'vue'
 import {
   backendApi,
   type StrategyOperationPayload,
+  type StrategyOperationPreflightResponse,
   type StrategyOperationType,
 } from '@/api/backend'
 import type { DashboardCandidate } from '@/api/types'
@@ -13,6 +14,7 @@ const props = defineProps<{
   candidate: DashboardCandidate | null
   open: boolean
   activeStrategyId?: string
+  accountId?: number | null
   configHash?: string | null
   defaultOperationType?: StrategyOperationType
   availableShares?: number
@@ -37,9 +39,24 @@ const brokerRef = ref('')
 const idempotencyKey = ref('')
 const busy = ref(false)
 const error = ref('')
+const preflightBusy = ref(false)
+const preflightResult = ref<StrategyOperationPreflightResponse | null>(null)
+const preflightStaleNotice = ref('')
 
 const plan = computed(() => props.candidate?.trade_plan)
-const blockedForNewRisk = computed(() => plan.value?.decision_status === 'NO_TRADE')
+const planStatus = computed(() =>
+  String(
+    props.candidate?.plan_status ||
+      (props.candidate?.evidence?.plan_status as string | undefined) ||
+      (props.candidate?.plan_id && plan.value ? 'OFFICIAL' : 'MISSING_CONFIRMED_RULE'),
+  ),
+)
+const missingOfficialPlan = computed(
+  () => !props.candidate?.plan_id || planStatus.value !== 'OFFICIAL',
+)
+const blockedForNewRisk = computed(
+  () => plan.value?.decision_status === 'NO_TRADE' || missingOfficialPlan.value,
+)
 const blockedForStrategy = computed(
   () =>
     Boolean(props.activeStrategyId) &&
@@ -47,6 +64,50 @@ const blockedForStrategy = computed(
 )
 const isTrailingStop = computed(() => operationType.value === 'trailing_stop')
 const requiresShares = computed(() => !isTrailingStop.value)
+const buyReadyToSubmit = computed(
+  () =>
+    operationType.value !== 'buy' ||
+    (!blockedForNewRisk.value &&
+      !blockedForStrategy.value &&
+      preflightResult.value?.executable === true),
+)
+
+// Invalidate prior preflight whenever account, shares, price, fee, or operationType changes!
+watch(
+  () => [props.accountId, operationType.value, price.value, shares.value, fee.value],
+  () => {
+    if (preflightResult.value !== null) {
+      preflightResult.value = null
+      preflightStaleNotice.value = '账户、股数或拟成交价已变更，旧预检结果已失效，请重新预检。'
+    }
+  },
+)
+
+async function runBuyPreflight(): Promise<void> {
+  const candidate = props.candidate
+  if (!candidate || preflightBusy.value) return
+  preflightBusy.value = true
+  error.value = ''
+  preflightStaleNotice.value = ''
+  try {
+    preflightResult.value = await backendApi.preflightStrategyOperation({
+      account_id: props.accountId ?? undefined,
+      candidate_date: candidate.trade_date,
+      stock_code: candidate.stock_code,
+      strategy_id: candidate.strategy_id,
+      price: price.value > 0 ? price.value : undefined,
+      shares: shares.value > 0 ? shares.value : undefined,
+      fee: fee.value || 0,
+      planned_stop_price: plannedStop.value ?? undefined,
+      entry_cap: candidate.trade_plan?.entry_cap ?? undefined,
+    })
+  } catch (caught) {
+    preflightResult.value = null
+    error.value = caught instanceof Error ? caught.message : '账户预检失败'
+  } finally {
+    preflightBusy.value = false
+  }
+}
 
 function defaultsFor(type: StrategyOperationType): number {
   if (type === 'take_profit') return plan.value?.take_profit_price || props.candidate?.indicator?.close || 0
@@ -76,17 +137,25 @@ function reset(): void {
   brokerRef.value = ''
   idempotencyKey.value = crypto.randomUUID()
   error.value = ''
+  preflightResult.value = null
+  preflightStaleNotice.value = ''
 }
 
 function updateOperation(): void {
   price.value = defaultsFor(operationType.value)
   shares.value = isTrailingStop.value ? 0 : 100
   error.value = ''
+  preflightResult.value = null
+  preflightStaleNotice.value = ''
 }
 
 async function submit(): Promise<void> {
   const candidate = props.candidate
   if (!candidate || busy.value) return
+  if (operationType.value === 'buy' && missingOfficialPlan.value) {
+    error.value = `正式交易计划缺失或待确认（${planStatus.value}），禁止执行买入。`
+    return
+  }
   if (operationType.value === 'buy' && blockedForNewRisk.value) {
     error.value = '当前市场门禁为 NO_TRADE，不能新增风险仓位；可记录卖出、止损或移动止损。'
     return
@@ -95,6 +164,10 @@ async function submit(): Promise<void> {
     error.value = '该候选不属于当前生效策略，不能作为新开仓执行。'
     return
   }
+  if (operationType.value === 'buy' && preflightResult.value?.executable !== true) {
+    error.value = '请先执行最新账户级买入预检并通过后再保存买入记录。'
+    return
+  }
   if (!candidate.plan_id || !candidate.rule_hash || !candidate.rule_version) {
     error.value = '候选缺少计划或规则审计字段，不能录入操作。'
     return
@@ -249,13 +322,41 @@ watch(
           </label>
         </div>
 
+        <p v-if="preflightStaleNotice" class="gate-warning">{{ preflightStaleNotice }}</p>
+        <div
+          v-if="operationType === 'buy' && preflightResult"
+          :class="preflightResult.executable ? 'gate-warning' : 'error'"
+        >
+          <strong>
+            {{
+              preflightResult.executable
+                ? `账户预检通过 · 追价上限 ${formatNumber(preflightResult.entry_cap, 2)}`
+                : '账户预检阻断（Fail-Closed）'
+            }}
+          </strong>
+          <p v-for="r in preflightResult.reasons" :key="r">{{ r }}</p>
+        </div>
         <p v-if="error" class="error">{{ error }}</p>
 
         <footer>
-          <span>规则 {{ candidate.rule_version }} · 计划 {{ candidate.plan_id?.slice(0, 12) || '—' }}</span>
+          <span>规则 {{ candidate.rule_version }} · 计划 {{ candidate.plan_id?.slice(0, 12) || '缺失/待确认' }}</span>
           <div>
             <button type="button" class="button secondary" @click="emit('close')">取消</button>
-            <button type="button" class="button primary" :disabled="busy" @click="submit">
+            <button
+              v-if="operationType === 'buy'"
+              type="button"
+              class="button secondary"
+              :disabled="preflightBusy || missingOfficialPlan"
+              @click="runBuyPreflight"
+            >
+              {{ preflightBusy ? '预检中…' : '执行账户预检' }}
+            </button>
+            <button
+              type="button"
+              class="button primary"
+              :disabled="busy || !buyReadyToSubmit"
+              @click="submit"
+            >
               {{ busy ? '保存中…' : '保存操作' }}
             </button>
           </div>
diff --git a/src/components/PullbackCandidatePool.vue b/src/components/PullbackCandidatePool.vue
index 0681ffa..235eb87 100644
--- a/src/components/PullbackCandidatePool.vue
+++ b/src/components/PullbackCandidatePool.vue
@@ -14,6 +14,7 @@ import {
 
 const props = defineProps<{
   candidates: DashboardCandidate[]
+  watching?: DashboardCandidate[]
   operations: StrategyOperationRow[]
   loading?: boolean
   error?: string
@@ -21,6 +22,8 @@ const props = defineProps<{
   stats?: {
     evaluated: number
     eligible: number
+    watching?: number
+    state_counts?: Record<string, number>
     unknown: number
     returned: number
   }
@@ -44,12 +47,20 @@ const operationLabels: Record<string, string> = {
 }
 
 const strategyLabels: Record<string, string> = {
-  trend_following: '趋势跟随策略',
-  trend_pullback_restart: '趋势回踩再启动策略',
+  trend_following: '趋势跟随（旧版已下线）',
+  trend_pullback_restart: '趋势突破—回踩—再启动 (V2.0)',
 }
 
 const signalLabels: Record<string, string> = {
-  BREAKOUT: '突破确认',
+  PLATFORM: '平台观察',
+  BREAKOUT: '有效突破',
+  PULLBACK: '健康回踩',
+  STOP_FALL: '止跌确认',
+  RESTART: '次日再启动',
+  EXPIRED: '已到期',
+  INVALID: '已失效',
+  DATA_MISSING: '数据缺失',
+  EXCLUDED: '入池排除',
   WAIT: '等待确认',
 }
 
@@ -102,13 +113,10 @@ function gradeLabel(grade: string | undefined): string {
         <p>独立于原趋势突破候选池计算；MA 回踩规则、评分、计划和历史回测均单独运行。</p>
       </div>
       <div class="head-actions">
-        <RouterLink
-          :to="{ path: '/trend-conditions', query: { strategy: 'trend_pullback_restart' } }"
-          class="rule-link"
-        >
-          查看独立规则 →
+        <RouterLink to="/indicator-screener" class="rule-link">
+          打开 V2.0 选股工作台 →
         </RouterLink>
-        <span class="count"><b>{{ candidates.length }}</b> / 10 只</span>
+        <span class="count"><b>{{ candidates.length }}</b> 可执行 / <b>{{ watching?.length ?? stats?.watching ?? 0 }}</b> 观察</span>
       </div>
     </div>
 
diff --git a/src/components/ScreenerCandidateDetail.vue b/src/components/ScreenerCandidateDetail.vue
index ae6079f..e114620 100644
--- a/src/components/ScreenerCandidateDetail.vue
+++ b/src/components/ScreenerCandidateDetail.vue
@@ -41,9 +41,19 @@ function yi(v: unknown): string {
   return v == null || !Number.isFinite(n) ? '—' : `${(n / 1e8).toFixed(2)} 亿`
 }
 
+const planStatus = computed(() =>
+  String(
+    props.item.plan_status ||
+      (props.item.evidence?.plan_status as string | undefined) ||
+      (props.item.plan_id && props.item.trade_plan ? 'OFFICIAL' : 'MISSING_CONFIRMED_RULE'),
+  ),
+)
+const isOfficialPlan = computed(() => Boolean(props.item.plan_id) && planStatus.value === 'OFFICIAL')
+
 const isExecutable = computed(() => {
   return (
     props.item.eligible &&
+    isOfficialPlan.value &&
     props.canOpen &&
     props.isOfficial &&
     Boolean(props.item.trade_plan) &&
@@ -53,6 +63,39 @@ const isExecutable = computed(() => {
   )
 })
 
+const eventDates = computed(
+  () =>
+    (props.item.event_dates ||
+      (props.item.evidence?.event_dates as Record<string, string | null> | undefined) ||
+      {}) as Record<string, string | null>,
+)
+
+const breakoutEvidence = computed(
+  () => (props.item.evidence?.breakout_evidence as Record<string, unknown> | undefined) || null,
+)
+
+const frozenScoreGroups = computed(() => {
+  const fromBreakout = breakoutEvidence.value?.score_groups
+  if (Array.isArray(fromBreakout) && fromBreakout.length) {
+    return fromBreakout as Array<Record<string, unknown>>
+  }
+  const fallback = props.item.evidence?.score_breakdown
+  return Array.isArray(fallback) ? (fallback as Array<Record<string, unknown>>) : []
+})
+
+const currentDayReview = computed(
+  () => (props.item.evidence?.current_day_review as Record<string, unknown> | undefined) || null,
+)
+
+const pendingConfirmations = computed(() => {
+  const list = props.item.pending_confirmations ?? props.item.evidence?.pending_confirmations
+  return Array.isArray(list) ? (list as Array<{ key: string; status: string; reason: string }>) : []
+})
+
+const auxiliary = computed(
+  () => (props.item.evidence?.auxiliary as Record<string, unknown> | undefined) || {},
+)
+
 const adxDirectionText = computed(() => {
   const dir = String(props.item.evidence?.adx_direction || '')
   const delta = props.item.evidence?.adx_delta
@@ -60,23 +103,17 @@ const adxDirectionText = computed(() => {
     typeof delta === 'number' && Number.isFinite(delta)
       ? ` (${delta >= 0 ? '+' : ''}${delta.toFixed(2)})`
       : ''
-  if (dir === 'RISING') return `上升${deltaText}`
-  if (dir === 'FALLING') return `下降${deltaText}`
-  if (dir === 'FLAT') return `走平${deltaText}`
-  return '未知'
+  if (dir === 'RISING') return `增强参考：上升${deltaText}`
+  if (dir === 'NOT_RISING' || dir === 'FALLING' || dir === 'FLAT') return `增强参考：未上升${deltaText}`
+  return '增强参考：未知'
 })
 
-const rsRankText = computed(() => {
-  const rank = props.item.evidence?.stock_rs_rank_60d
-  const total = props.item.evidence?.stock_rs_total
-  if (typeof rank === 'number' && typeof total === 'number' && total > 0) {
-    const p = ((rank / total) * 100).toFixed(1)
-    return `${rank}/${total} (前${p}%)`
-  }
-  return '—'
-})
-
-const closeLocationText = computed(() => pct(props.item.evidence?.close_location, 0))
+const closeLocationText = computed(() =>
+  pct(
+    breakoutEvidence.value?.close_position ?? props.item.evidence?.close_location,
+    0,
+  ),
+)
 
 const failedChecks = computed(() =>
   (props.item.indicator_checks ?? []).filter((c) => c.passed === false),
@@ -131,15 +168,15 @@ const otherChecks = computed(() =>
 
     <div class="actions">
       <button class="btn" type="button" :disabled="preflightBusy" @click="emit('preflight')">
-        {{ preflightBusy ? '正在预检…' : '执行账户买入预检' }}
+        {{ preflightBusy ? '正在试算…' : '执行账户买入预检（100股试算）' }}
       </button>
       <button
         class="btn primary"
         type="button"
-        :disabled="!item.plan_id"
+        :disabled="!isOfficialPlan"
         @click="emit('record')"
       >
-        录入实盘/模拟操作
+        {{ isOfficialPlan ? '录入实盘/模拟操作' : '正式计划缺失 · 禁买' }}
       </button>
       <button
         class="btn"
@@ -169,7 +206,7 @@ const otherChecks = computed(() =>
       <strong>
         {{
           preflight.executable
-            ? '账户级买入预检通过（服务端市场闸门与组合风险已复核）'
+            ? '账户级买入预检通过（按 100 股试算；正式录入请在弹窗按实际股数重新预检）'
             : '账户级买入预检阻断（Fail-Closed）'
         }}
       </strong>
@@ -225,47 +262,75 @@ const otherChecks = computed(() =>
     <p v-else class="faint">未返回服务端交易计划；严禁在前端自行推导买卖价格与止损位。</p>
 
     <section>
-      <h4>二、核心技术证据（双口径 RS + ADX 三独立证据 + 量价与均线）</h4>
-      <div class="grid two">
+      <h4>二、V2.0 状态时间线、突破日冻结五组证据与当日复核</h4>
+      <div class="grid three">
         <div>
-          <span>双口径相对强度（横截面排名 vs 相对基准收益）</span>
-          <b>横截面 60日排名：{{ rsRankText }}</b>
-          <small>
-            相对沪深300比值收益：60日 {{ pct(item.indicator?.rs_60d, 2, true) }}（门槛 &gt;3%） · 20日
-            {{ pct(item.indicator?.rs_20d, 2, true) }}（门槛 &gt;0%）
-          </small>
+          <span>平台观察</span>
+          <b>{{ eventDates.platform_start || '—' }} ~ {{ eventDates.platform_end || '—' }}</b>
+          <small>15–40 有效日 · 振幅 ≤15%</small>
+        </div>
+        <div>
+          <span>有效突破日（冻结五组）</span>
+          <b>{{ eventDates.breakout_date || '尚未突破' }}</b>
+          <small>前20日高点 {{ num(breakoutEvidence?.prior_high, 2) }} · 收盘位 {{ closeLocationText }}</small>
         </div>
         <div>
-          <span>ADX 三独立证据（强度 / 3日方向 / DI方向）</span>
-          <b>ADX14 {{ num(item.indicator?.adx14, 2) }} · {{ adxDirectionText }}</b>
+          <span>回踩 / 止跌 / 再启动</span>
+          <b>{{ eventDates.pullback_date || '—' }} / {{ eventDates.stop_fall_date || '—' }} / {{ eventDates.restart_date || '—' }}</b>
+          <small>失效/到期日：{{ eventDates.expired_or_invalid_date || '无' }}</small>
+        </div>
+      </div>
+
+      <div v-if="frozenScoreGroups.length" class="checks" style="margin-top:8px">
+        <div
+          v-for="g in frozenScoreGroups"
+          :key="String(g.group_key || g.key)"
+          class="check"
+          :class="g.status === 'PASS' ? 'pass' : 'fail'"
+        >
+          <div>
+            <strong>{{ g.status === 'PASS' ? '✓' : g.status === 'MISSING' ? '?' : '✕' }} {{ g.label }} ({{ g.score }}/2)</strong>
+            <small>证据日 {{ g.evidence_date || eventDates.breakout_date || item.trade_date }} · {{ g.missing_reason || g.status }}</small>
+          </div>
+          <span>{{ g.status }}</span>
+        </div>
+      </div>
+
+      <div class="grid two" style="margin-top:8px">
+        <div>
+          <span>当日复核：相对沪深300（端点严格对齐）</span>
+          <b>RS60 {{ pct(currentDayReview?.rs_60d ?? item.indicator?.rs_60d, 2, true) }}（&gt;3%） · RS20 {{ pct(currentDayReview?.rs_20d ?? item.indicator?.rs_20d, 2, true) }}（&gt;0%）</b>
+          <small>当日评核分：{{ currentDayReview?.score ?? '—' }}/10（不覆盖突破日冻结分）</small>
+        </div>
+        <div>
+          <span>ADX 强度与增强参考</span>
+          <b>ADX14 {{ num(currentDayReview?.adx14 ?? item.indicator?.adx14, 2) }} · {{ adxDirectionText }}</b>
           <small>
-            DI+ {{ num(item.indicator?.plus_di, 2) }} vs DI- {{ num(item.indicator?.minus_di, 2) }}（硬门禁：DI+&gt;DI- 且 ADX近3日上升）
+            +DI {{ num(item.indicator?.plus_di, 2) }} vs -DI {{ num(item.indicator?.minus_di, 2) }}（硬条件 ADX≥20 且 +DI&gt;-DI；3日增强为参考证据）
           </small>
         </div>
         <div>
-          <span>流动性与量价突破（V2.0 VMA50 排除当日）</span>
+          <span>量额与流动性（VMA50 排除当日 / 均额含当日）</span>
           <b>
-            量比(VMA50) {{ num(item.evidence?.volume_ratio50 ?? item.indicator?.volume_ratio50, 2) }}x · 额比 {{ num(item.indicator?.amount_ratio20 ?? item.evidence?.amount_ratio20, 2) }}x
+            量比(VMA50) {{ num(currentDayReview?.volume_ratio50 ?? item.evidence?.volume_ratio50, 2) }}x · 额比 {{ num(currentDayReview?.amount_ratio20 ?? item.evidence?.amount_ratio20, 2) }}x
           </b>
           <small>
-            20日日均成交额 {{ yi(item.evidence?.average_amount20) }}（硬门禁 ≥1.00亿） · 当日收盘位置
-            {{ closeLocationText }}（要求 ≥60%）
+            20日均额 {{ yi(currentDayReview?.avg_amount_20d ?? item.evidence?.average_amount20) }}（≥1.00亿） · 未复权收盘 {{ num(item.evidence?.unadjusted_close ?? item.indicator?.close, 2) }}
           </small>
         </div>
         <div>
-          <span>EMA 多头模板与行业准入</span>
-          <b>{{ num(item.indicator?.ema20, 2) }} / {{ num(item.indicator?.ema50, 2) }} / {{ num(item.indicator?.ema200, 2) }}</b>
+          <span>辅助证据（RSI 阶段重叠区间 / MACD / OBV）</span>
+          <b>RSI14 {{ num(auxiliary.rsi14 ?? item.indicator?.rsi14, 1) }}</b>
           <small>
-            趋势模板：{{ item.indicator?.template?.passed ? '通过' : '未通过' }} · 行业准入：{{
-              item.evidence?.industry_gate_passed === true
-                ? '通过'
-                : item.evidence?.industry_gate_passed === false
-                  ? '未通过'
-                  : '未知'
-            }}
+            突破[50,75]={{ auxiliary.rsi14_in_breakout_zone ?? '—' }} · 回踩[40,60]={{ auxiliary.rsi14_in_pullback_zone ?? '—' }} · OBV20新高={{ auxiliary.obv_new_high_20d ?? '—' }}
           </small>
         </div>
       </div>
+
+      <div v-if="pendingConfirmations.length" class="alert block" style="margin-top:8px">
+        <strong>待确认定量规则（Fail-Closed，正式计划缺失禁止执行）</strong>
+        <p v-for="p in pendingConfirmations" :key="p.key">· {{ p.key }}：{{ p.reason }}</p>
+      </div>
     </section>
 
     <section v-if="item.failures.length || item.missing.length">
diff --git a/src/views/DashboardView.vue b/src/views/DashboardView.vue
index 08091bc..9714855 100644
--- a/src/views/DashboardView.vue
+++ b/src/views/DashboardView.vue
@@ -651,7 +651,7 @@ onBeforeUnmount(() => window.removeEventListener('keydown', onKeydown))
               <p>只展示当日收盘全部条件通过的前 10 只，并附行业、概念与同规则回测。</p>
             </div>
             <div class="pool-actions">
-              <RouterLink to="/trend-conditions" class="rule-link">查看趋势确认条件 →</RouterLink>
+              <RouterLink to="/indicator-screener" class="rule-link">查看实盘选股条件 →</RouterLink>
               <div class="section-stat">
                 <strong>{{ Math.min(candidates.length, 10) }}</strong>
                 <span>/ 10 只</span>
@@ -903,6 +903,7 @@ onBeforeUnmount(() => window.removeEventListener('keydown', onKeydown))
 
         <PullbackCandidatePool
           :candidates="pullbackCandidates"
+          :watching="pullbackState.data.value?.watching"
           :operations="strategyOperations"
           :loading="pullbackState.loading.value"
           :error="pullbackState.error.value"
diff --git a/src/views/IndicatorScreenerView.vue b/src/views/IndicatorScreenerView.vue
index 201954d..5612d47 100644
--- a/src/views/IndicatorScreenerView.vue
+++ b/src/views/IndicatorScreenerView.vue
@@ -9,44 +9,40 @@ import {
 import type {
   DashboardCandidate,
   DashboardResponse,
+  PendingRuleConfirmation,
   TrendCondition,
-  TrendPoolCandidate,
-  TrendPoolResponse,
+  TrendPullbackCandidatesResponse,
 } from '@/api/types'
 import CandidateOperationDialog from '@/components/CandidateOperationDialog.vue'
 import ScreenerCandidateDetail from '@/components/ScreenerCandidateDetail.vue'
-import ScreenerFunnel from '@/components/ScreenerFunnel.vue'
 
-type Tab = 'candidates' | 'pool'
-type QuickFilter = 'ALL' | 'EXECUTABLE' | 'ELIGIBLE' | 'WATCH'
-type GradeFilter = 'ALL' | 'A' | 'B'
-type SortKey = 'score' | 'rs_60d' | 'volume_ratio20' | 'reward_risk'
+type StateFilter =
+  | 'ALL'
+  | 'EXECUTABLE'
+  | 'BREAKOUT'
+  | 'PULLBACK'
+  | 'STOP_FALL'
+  | 'PLATFORM'
+  | 'EXPIRED_INVALID'
+  | 'MISSING'
+type SortKey = 'score' | 'rs_60d' | 'volume_ratio50' | 'reward_risk'
 
-const tab = ref<Tab>('candidates')
 const asOf = ref('')
 const loading = ref(false)
 const error = ref('')
 const notice = ref('')
 const result = ref<DashboardResponse | null>(null)
+const pullback = ref<TrendPullbackCandidatesResponse | null>(null)
 const selected = ref<DashboardCandidate | null>(null)
 const showConditions = ref(false)
 
-const quick = ref<QuickFilter>('ALL')
-const gradeFilter = ref<GradeFilter>('ALL')
+const stateFilter = ref<StateFilter>('ALL')
 const industryFilter = ref('ALL')
 const keyword = ref('')
 const sortBy = ref<SortKey>('score')
 const hideHolding = ref(false)
 const onlyWatched = ref(false)
 
-const trendPool = ref<TrendPoolResponse | null>(null)
-const trendPoolLoading = ref(false)
-const trendPoolError = ref('')
-const poolRequireIndustry = ref(true)
-const poolRequireRs = ref(true)
-const poolIncludeRejected = ref(false)
-const selectedPoolRow = ref<TrendPoolCandidate | null>(null)
-
 const watchlistCodes = ref<Set<string>>(new Set())
 const watchBusy = ref('')
 const preflightBusy = ref('')
@@ -57,71 +53,53 @@ const dialogOpen = ref(false)
 const dialogCandidate = ref<DashboardCandidate | null>(null)
 const defaultOpType = ref<StrategyOperationType>('buy')
 
-const candidates = computed(() => result.value?.candidates ?? [])
-const tradeGate = computed(() => result.value?.trade_gate)
-const positionPlan = computed(() => result.value?.position_plan)
+const allCandidates = computed<DashboardCandidate[]>(() => {
+  const execRows = pullback.value?.candidates ?? []
+  const watchRows = pullback.value?.watching ?? []
+  const seen = new Set<string>()
+  const merged: DashboardCandidate[] = []
+  for (const row of [...execRows, ...watchRows]) {
+    if (!row?.stock_code || seen.has(row.stock_code)) continue
+    seen.add(row.stock_code)
+    merged.push({
+      ...row,
+      failures: row.failures ?? [],
+      missing: row.missing ?? [],
+      levels: row.levels ?? {},
+      evidence: row.evidence ?? {},
+    })
+  }
+  return merged
+})
+
+const tradeGate = computed(() => pullback.value?.market_gate ?? result.value?.trade_gate)
 const canOpen = computed(() => Boolean(tradeGate.value?.can_open))
 const isOfficial = computed(() => result.value?.meta?.is_official === true)
-const trendConditions = computed(() => result.value?.trend_conditions)
 const activeContext = computed(() => {
-  const ctx = result.value?.strategy_context ?? {}
-  return ((ctx.active || ctx) ?? {}) as Record<string, unknown>
+  const ctx = (pullback.value?.strategy_context || result.value?.strategy_context || {}) as Record<string, unknown>
+  return ((ctx.active as Record<string, unknown> | undefined) || ctx) as Record<string, unknown>
 })
 const strategyName = computed(() =>
-  String(
-    activeContext.value.strategy_name ||
-      activeContext.value.strategy_id ||
-      trendConditions.value?.strategy_id ||
-      '趋势跟随突破',
-  ),
-)
-const ruleVersion = computed(() =>
-  String(
-    activeContext.value.effective_rule_version ||
-      trendConditions.value?.rule_version ||
-      candidates.value[0]?.rule_version ||
-      activeContext.value.rule_version ||
-      '以候选快照为准',
-  ),
+  String(activeContext.value.strategy_name || '突破—回踩—再启动 (V2.0 基线)'),
 )
 const strategyRuleVersion = computed(() =>
-  String(
-    activeContext.value.strategy_rule_version ||
-      trendConditions.value?.strategy_rule_version ||
-      candidates.value[0]?.strategy_rule_version ||
-      'trend-following-v2.0',
-  ),
+  String(activeContext.value.strategy_rule_version || 'trend-pullback-restart-v2.1'),
 )
 const sharedScreeningVersion = computed(() =>
-  String(
-    activeContext.value.shared_screening_rule_version ||
-      trendConditions.value?.shared_screening_rule_version ||
-      candidates.value[0]?.shared_screening_rule_version ||
-      'screening-v2.0',
-  ),
+  String(activeContext.value.shared_screening_rule_version || 'screening-v2.0-baseline'),
 )
 const ruleHash = computed(() =>
-  String(
-    activeContext.value.rule_hash ||
-      activeContext.value.effective_rule_hash ||
-      trendConditions.value?.rule_hash ||
-      candidates.value[0]?.rule_hash ||
-      '—',
-  ),
+  String(activeContext.value.rule_hash || activeContext.value.effective_rule_hash || '—'),
 )
-const ruleBindingOk = computed(() => {
-  if (typeof trendConditions.value?.rule_binding_ok === 'boolean') {
-    return trendConditions.value.rule_binding_ok
-  }
-  if (typeof activeContext.value.rule_binding_ok === 'boolean') {
-    return Boolean(activeContext.value.rule_binding_ok)
-  }
-  return true
-})
 const conditionCatalogue = computed<TrendCondition[]>(() => {
-  const list = trendConditions.value?.conditions || activeContext.value.conditions
+  const list = activeContext.value.conditions
   return Array.isArray(list) ? (list as TrendCondition[]) : []
 })
+const universeCoverage = computed(() => pullback.value?.universe_coverage ?? null)
+const stateCounts = computed(() => pullback.value?.stats?.state_counts ?? {})
+const pendingConfirmations = computed<PendingRuleConfirmation[]>(
+  () => pullback.value?.pending_confirmations ?? [],
+)
 
 const holdingMap = computed(() => {
   const map = new Map<string, { stage?: string; action_label?: string }>()
@@ -130,64 +108,78 @@ const holdingMap = computed(() => {
       map.set(act.stock_code, { stage: act.stage, action_label: act.action_label })
     }
   }
-  for (const c of candidates.value) {
-    if (c.is_holding && !map.has(c.stock_code)) {
-      map.set(c.stock_code, {
-        stage: c.holding_stage ?? undefined,
-        action_label: c.holding_action_label ?? undefined,
-      })
-    }
-  }
   return map
 })
 
 const warnings = computed(() =>
   Array.from(
     new Set([
+      ...(pullback.value?.warnings ?? []),
+      ...(pullback.value?.data_quality?.warnings ?? []),
       ...(result.value?.meta?.quality?.warnings ?? []),
-      ...(result.value?.mcp_data_quality?.warnings ?? []),
       ...(result.value?.trade_gate?.warnings ?? []),
     ]),
   ),
 )
 
+function itemState(c: DashboardCandidate): string {
+  return String(c.state || (c.evidence?.state as string | undefined) || c.signal || 'WAIT')
+}
+
+function itemPlanStatus(c: DashboardCandidate): string {
+  return String(
+    c.plan_status ||
+      (c.evidence?.plan_status as string | undefined) ||
+      (c.plan_id && c.trade_plan ? 'OFFICIAL' : 'MISSING_CONFIRMED_RULE'),
+  )
+}
+
 function isExecutable(c: DashboardCandidate): boolean {
   return (
     c.eligible &&
+    itemPlanStatus(c) === 'OFFICIAL' &&
     canOpen.value &&
     isOfficial.value &&
-    Boolean(c.trade_plan) &&
-    c.trade_plan?.decision_status === 'PASS' &&
+    Boolean(c.plan_id) &&
     !holdingMap.value.has(c.stock_code) &&
     c.missing.length === 0
   )
 }
 
 function preflightKey(c: DashboardCandidate): string {
-  return `${c.stock_code}|${c.trade_date}|${c.plan_id || ''}|${c.rule_hash || ''}`
+  return `${pullback.value?.account_id ?? 'default'}|${c.stock_code}|${c.trade_date}|${c.plan_id || ''}|${c.rule_hash || ''}`
 }
 
-const executableCount = computed(() => candidates.value.filter(isExecutable).length)
-const eligibleCount = computed(() => candidates.value.filter((c) => c.eligible).length)
-const gradeACount = computed(
-  () => candidates.value.filter((c) => c.eligible && c.grade === 'A').length,
+const executableCount = computed(() => allCandidates.value.filter(isExecutable).length)
+const breakoutCount = computed(() => allCandidates.value.filter((c) => itemState(c) === 'BREAKOUT').length)
+const pullbackCount = computed(() => allCandidates.value.filter((c) => itemState(c) === 'PULLBACK').length)
+const stopFallCount = computed(() => allCandidates.value.filter((c) => itemState(c) === 'STOP_FALL').length)
+const platformCount = computed(() => allCandidates.value.filter((c) => itemState(c) === 'PLATFORM').length)
+const expiredInvalidCount = computed(
+  () => allCandidates.value.filter((c) => ['EXPIRED', 'INVALID'].includes(itemState(c))).length,
+)
+const missingCount = computed(
+  () => allCandidates.value.filter((c) => itemState(c) === 'DATA_MISSING' || c.missing.length > 0).length,
 )
+
 const industries = computed(() =>
-  Array.from(new Set(candidates.value.map((c) => c.industry?.name).filter(Boolean) as string[])).sort(),
+  Array.from(new Set(allCandidates.value.map((c) => c.industry?.name).filter(Boolean) as string[])).sort(),
 )
 
 const visibleCandidates = computed(() => {
   const q = keyword.value.trim().toLowerCase()
-  const rows = candidates.value.filter((c) => {
-    if (quick.value === 'EXECUTABLE' && !isExecutable(c)) return false
-    if (quick.value === 'ELIGIBLE' && !c.eligible) return false
-    if (quick.value === 'WATCH' && c.eligible) return false
-    if (gradeFilter.value !== 'ALL' && c.grade !== gradeFilter.value) return false
+  const rows = allCandidates.value.filter((c) => {
+    const st = itemState(c)
+    if (stateFilter.value === 'EXECUTABLE' && !isExecutable(c)) return false
+    if (stateFilter.value === 'BREAKOUT' && st !== 'BREAKOUT') return false
+    if (stateFilter.value === 'PULLBACK' && st !== 'PULLBACK') return false
+    if (stateFilter.value === 'STOP_FALL' && st !== 'STOP_FALL') return false
+    if (stateFilter.value === 'PLATFORM' && st !== 'PLATFORM') return false
+    if (stateFilter.value === 'EXPIRED_INVALID' && !['EXPIRED', 'INVALID'].includes(st)) return false
+    if (stateFilter.value === 'MISSING' && st !== 'DATA_MISSING' && c.missing.length === 0) return false
     if (hideHolding.value && holdingMap.value.has(c.stock_code)) return false
     if (onlyWatched.value && !watchlistCodes.value.has(c.stock_code)) return false
-    if (industryFilter.value !== 'ALL' && (c.industry?.name || '') !== industryFilter.value) {
-      return false
-    }
+    if (industryFilter.value !== 'ALL' && (c.industry?.name || '') !== industryFilter.value) return false
     if (q) {
       const hay = `${c.stock_code} ${c.stock_name || ''} ${c.industry?.name || ''}`.toLowerCase()
       if (!hay.includes(q)) return false
@@ -198,9 +190,9 @@ const visibleCandidates = computed(() =>

... [Diff 已截断，原 diff 共 149647 字符；可按模块通过 --repo ai-finance-frontend 单独导出]
```

### 仓库 `specs` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M README.md
 M "docs/mcp-finance-data\346\242\263\347\220\206/04-\351\205\215\347\275\256\346\225\260\346\215\256\344\270\216\344\273\273\345\212\241\344\275\223\347\263\273.md"
 M "docs/\344\270\211\344\273\223\345\272\223\345\205\250\351\223\276\350\267\257\346\236\266\346\236\204\345\256\241\346\237\245/02-Front-Backend-MCP\346\216\245\345\217\243\345\245\221\347\272\246\345\257\271\347\205\247\350\241\250.md"
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md"
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md"
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md"
 M infra/dev.local.finance-front.plist
 M infra/nginx/dev.local.finance-nginx.plist
 M infra/nginx/finance.conf
?? "docs/AI\351\207\221\350\236\215\346\225\260\346\215\256MCP\347\224\237\344\272\247\347\272\247\346\236\266\346\236\204\344\270\216\345\221\275\345\220\215\350\247\204\350\214\203.md"
?? docs/LATEST_TECHNICAL_RULES.md
?? docs/LATEST_TRADING_INDICATORS.md
?? docs/TASK-20261124-SCREENER-V2/20261126-baseline/
?? docs/TASK-20261124-SCREENER-V2/LATEST_CODE-REVIEW-R2.md
?? docs/TASK-20261124-SCREENER-V2/LATEST_DESIGN-REVIEW.md
?? docs/TASK-20261124-SCREENER-V2/LATEST_DESIGN.md
?? docs/TASK-20261124-SCREENER-V2/LATEST_FIX.md
?? docs/TASK-20261124-SCREENER-V2/LATEST_GATE.md
?? docs/TASK-20261124-SCREENER-V2/LATEST_IMPLEMENT.md
?? docs/TASK-20261124-SCREENER-V2/phase-0-1.patch
?? docs/TASK-20261124-SCREENER-V2/screener-contract-r2.examples.json
?? docs/TASK-20261124-SCREENER-V2/screener-contract-r2.schema.json
?? "docs/\345\274\200\345\217\221\350\277\220\347\273\264/"
?? "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/07-\351\200\211\350\202\241\345\211\215\347\253\257\345\267\245\344\275\234\345\217\260\351\207\215\346\236\204\346\226\271\346\241\210.md"
?? "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/08-\351\200\211\350\202\241\346\211\253\346\217\217500\351\224\231\350\257\257\346\216\222\346\237\245\344\270\216\351\252\214\350\257\201.md"
```
#### `git diff --stat`
```text
README.md                                          |  2 +
 ...273\273\345\212\241\344\275\223\347\263\273.md" |  8 ++-
 ...272\246\345\257\271\347\205\247\350\241\250.md" | 58 +++++++++++++++++++++-
 ...234\237\344\270\216\351\252\214\346\224\266.md" |  2 +
 ...207\215\346\236\204\350\256\276\350\256\241.md" | 20 +++++---
 ...273\243\347\240\201\350\257\204\345\256\241.md" | 35 +++++++------
 infra/dev.local.finance-front.plist                |  4 +-
 infra/nginx/dev.local.finance-nginx.plist          |  2 +-
 infra/nginx/finance.conf                           |  2 +-
 9 files changed, 103 insertions(+), 30 deletions(-)
```
#### `git diff`
```diff
diff --git a/README.md b/README.md
index 3a7fd02..a4ac5d8 100644
--- a/README.md
+++ b/README.md
@@ -79,6 +79,8 @@
 - [指标选股 MVP 全链路重构设计](docs/生产级重构总体方案/04-选股模块生产级全链路重构设计.md)
 - [指标选股 MVP 实现明细](docs/生产级重构总体方案/05-指标选股MVP实现明细.md)
 - [指标选股 MVP 全链路代码评审](docs/生产级重构总体方案/06-指标选股MVP全链路代码评审.md)
+- [选股前端工作台重构方案](docs/生产级重构总体方案/07-选股前端工作台重构方案.md)
+- [选股扫描 500 错误排查与验证](docs/生产级重构总体方案/08-选股扫描500错误排查与验证.md)
 
 ## 开发协作规范
 
diff --git "a/docs/mcp-finance-data\346\242\263\347\220\206/04-\351\205\215\347\275\256\346\225\260\346\215\256\344\270\216\344\273\273\345\212\241\344\275\223\347\263\273.md" "b/docs/mcp-finance-data\346\242\263\347\220\206/04-\351\205\215\347\275\256\346\225\260\346\215\256\344\270\216\344\273\273\345\212\241\344\275\223\347\263\273.md"
index 6ef2c31..768ae01 100644
--- "a/docs/mcp-finance-data\346\242\263\347\220\206/04-\351\205\215\347\275\256\346\225\260\346\215\256\344\270\216\344\273\273\345\212\241\344\275\223\347\263\273.md"
+++ "b/docs/mcp-finance-data\346\242\263\347\220\206/04-\351\205\215\347\275\256\346\225\260\346\215\256\344\270\216\344\273\273\345\212\241\344\275\223\347\263\273.md"
@@ -108,8 +108,14 @@ ORM 模型和 Repository 中覆盖以下实体类别：
 | 关注清单 | 关注标的、关注行业、关注复盘 |
 | 竞价 | 竞价快照及相关建议数据 |
 | 数据质量 | 质量问题日志和来源状态 |
+| 同步作业审计 | `sync_job_run`（覆盖率与就绪门禁状态）与 `sync_failed_item`（持久化失败与 `ADJ_PENDING` 复权回填队列） |
 
-数据库迁移文件为 `src/finance_data_mcp/storage/migrations/001_init.sql` 至 `013_ma_indicator_screener.sql`。
+数据库迁移文件为 `src/mcp_server_finance_data/infrastructure/db/migrations/001_init.sql` 至 `014_sync_job_audit.sql`（Alembic `0001`~`0002`）。
+
+> **实盘选股同步与重试契约（2026-11-23）**：
+> - `scripts/daily_sync.py` 为唯一权威日终同步入口（`scripts/daily_pipeline.py` 已收敛委托至此），启用进程互斥锁、证券主数据刷新、540 自然日回看、全市场批量同步 + 自动多轮缺口补偿（滞后多日按缺口区间补齐，每轮真正关闭并重建 Baostock 会话）及末尾实盘选股就绪门禁（`000300.SH` 到位、当日 K 线覆盖率 ≥ 85%、指标横截面 RS 覆盖率 ≥ 80%、行业序列与正式市场环境快照到位；未达标返回非 0 退出码）。
+> - 无独立复权因子的备源（如 AkShare）不得向已存在复权因子的股票写入 `adj_factor=1.0`；仅未除权日继承前一日因子并登记 `ADJ_PENDING` 待主源回填核验，疑似除权或无历史基准一律 fail-closed 拒写。
+> - `validate_bar` 使用北京时间当日校验日期并在复权归一化价格上做异常跳变校验，避免除权日与跨日时段误丢合法 K 线。
 
 注意：表名/字段的最终权威是 ORM 和 SQL 迁移，不应仅依据本文类别描述编写 SQL。旧表、历史表和当前 ORM 创建表可能不同，删除前需审计生产数据库和所有消费者。
 
diff --git "a/docs/\344\270\211\344\273\223\345\272\223\345\205\250\351\223\276\350\267\257\346\236\266\346\236\204\345\256\241\346\237\245/02-Front-Backend-MCP\346\216\245\345\217\243\345\245\221\347\272\246\345\257\271\347\205\247\350\241\250.md" "b/docs/\344\270\211\344\273\223\345\272\223\345\205\250\351\223\276\350\267\257\346\236\266\346\236\204\345\256\241\346\237\245/02-Front-Backend-MCP\346\216\245\345\217\243\345\245\221\347\272\246\345\257\271\347\205\247\350\241\250.md"
index 36a005e..0e853c7 100644
--- "a/docs/\344\270\211\344\273\223\345\272\223\345\205\250\351\223\276\350\267\257\346\236\266\346\236\204\345\256\241\346\237\245/02-Front-Backend-MCP\346\216\245\345\217\243\345\245\221\347\272\246\345\257\271\347\205\247\350\241\250.md"
+++ "b/docs/\344\270\211\344\273\223\345\272\223\345\205\250\351\223\276\350\267\257\346\236\266\346\236\204\345\256\241\346\237\245/02-Front-Backend-MCP\346\216\245\345\217\243\345\245\221\347\272\246\345\257\271\347\205\247\350\241\250.md"
@@ -61,7 +61,11 @@ Front `src/api/backend.ts` 统一添加 Backend Bearer Session；存在活动账
 | GET/POST | `/accounts` | 账户列表/新增 |
 | GET | `/trade-decision` | 市场决策、持仓动作、风险计划 |
 | GET | `/dashboard` | 大盘决策与账户汇总 |
-| GET | `/suggestions` | 持仓/关注清单建议 |
+| GET | `/dashboard/trend-conditions` | 账户鉴权下的趋势确认条件目录与当日执行统计 |
+| GET | `/trend-boards/overview`、`/trend-boards/stocks` | 趋势确认行业/概念板块与成分股策略筛选 |
+| GET | `/suggestions` | 持仓/关注清单/行业策略池操作建议（含 `submit_item` 与 `stop_operation`） |
+| GET/POST | `/strategy-operations` | 候选与持仓人工执行流水查询 / 录入（含买入服务端重预检与止损条件推进） |
+| POST | `/strategy-operations/preflight` | 账户级买入预检（结合账户生效策略覆盖、MCP 订单预检与 Backend 组合硬风控） |
 | GET/POST | `/submissions/status`、`/submissions` | 今日提交 |
 | GET | `/performance` | 绩效统计 |
 | GET/PUT | `/config` | 风控配置 |
@@ -81,6 +85,9 @@ Front 页面现在调用 Backend 客户端的 `backendApi.market*` 方法；浏
 | marketThemeStocks | GET | `/mcp/themes/stocks` | `/api/themes/stocks` |
 | marketStockList | GET | `/mcp/stocks/list` | `/api/stocks/list` |
 | marketWatchlistAnalysis | GET | `/mcp/analysis/watchlist` | `/api/analysis/watchlist` |
+| marketTrendPool | GET | `/mcp/screener/trend-pool` | `/api/screener/trend-pool` |
+| marketIndustryStatus | GET | `/mcp/sectors/status` | `/api/sectors/status`（静态路由优先于 `/api/sectors/{sector_code}`） |
+| trendConditions (Gateway 备用) | GET | `/mcp/dashboard/trend-conditions` | `/api/dashboard/trend-conditions` |
 | marketSectors / marketSectorDetail | GET | `/mcp/sectors`、`/mcp/sectors/{code}` | 对应 `/api/sectors` |
 | marketSearchStocks | GET | `/mcp/stocks` | `/api/stocks` |
 | marketReports / marketReport | GET | `/mcp/reports`、`/mcp/reports/{YYYY-MM-DD}` | 对应 `/api/reports` |
@@ -99,10 +106,15 @@ Backend `mcp_proxy.py` 仅开放以上页面实际需要的路径/方法。未
 |---|---|---|---|
 | fetch_market_decision | GET | `/api/market/decision` | 市场决策 |
 | fetch_dashboard_overview | GET | `/api/dashboard/overview` | 大盘概览 |
-| fetch_position_market_data | GET × 2 | `/api/stocks/profile`、`/api/indicators` | 持仓价格/ATR |
+| fetch_position_market_data | GET × 2 | `/api/stocks/profile`、`/api/indicators` | 持仓价格/ATR14/EMA20 |
 | fetch_watchlist_analysis | GET | `/api/analysis/watchlist` | 关注清单分析 |
 | fetch_watchlist | GET | `/api/watchlist` | 关注清单 |
 | fetch_stock_dimensions | GET | `/api/analysis/stocks/dimensions` | 个股十维度 |
+| fetch_operation_opportunities | POST | `/api/strategy/opportunities` | 持仓策略证据 + 行业准入 + 行业过滤策略候选 |
+| fetch_order_preflight | POST | `/api/strategy/preflight-orders` | 账户级订单预检与正式市场门禁复核 |
+| fetch_trend_pool | GET | `/api/screener/trend-pool` | 趋势标的池、淘汰原因与横截面 RS 覆盖统计 |
+| fetch_trend_conditions | GET | `/api/dashboard/trend-conditions` | 趋势确认条件目录与当日执行统计 |
+| fetch_trend_board_overview / fetch_trend_board_stocks | GET / POST | `/api/trend-boards/overview`、`/api/trend-boards/stocks` | 趋势确认板块与板块内策略通过个股 |
 | trigger_auction_snapshot | POST | `/api/auction/sync` | 竞价采集 |
 | fetch_ma_indicator_stocks | — | `/api/indicator-screener/stocks` | 已退役 Backend Client 与 MCP REST 路由已删除 |
 | fetch_ma_cross_backtest | — | `/api/indicator-screener/backtest` | 已退役 旧 MA 回测入口已删除 |
@@ -150,3 +162,45 @@ GitHub Actions 最终验证结果：Front `npm run typecheck` 与 production bui
 Front 不再暴露旧 screener API 客户端；Backend 已移除 `/screener/*`、`/indicator-screener/*` 路由及对应 MCP Client 方法；MCP 已移除 `/api/indicator-screener/*` REST 路由、`screen_ma_stocks` / `backtest_ma_cross_signals` 工具及 MA/Phase1 专属计算模块。
 
 保留 Backend 历史扫描 ORM 映射和数据库表，不在本轮删除数据或历史迁移。共享 `screening_rules.py`、趋势股票池 `screener.py` 与证券池 `universe.py` 是当前趋势策略依赖，明确不属于删除范围。
+
+---
+
+## 10. 选股、预检与持仓七阶段状态机生产级闭环契约（2026-11-21 TASK-20261121-01）
+
+### 10.1 持仓阶段与动作优先级表（`app/services/risk.py:progress_stage`）
+
+| 优先级 | 动作 (`action`) | 触发条件 | 去重与前置约束 | 股数 / 止损计算规则 |
+|---|---|---|---|---|
+| 1 | `stop_out` | `current_close <= current_stop` | 硬止损最高优先级，无条件触发 | 清仓 `min(shares, available_shares)`；受 T+1 限制 `available_shares <= 0` 时仅提示原因 |
+| 2 | `time_stop_exit` | `held_days >= 10` 且 `r_multiple < 1.0` | 强制时间退出 | 清仓 `min(shares, available_shares)` |
+| 3 | `time_stop_half` | `held_days >= 5` 且 `r_multiple < 0.5` | 仅在 `stage != 'time_stop'` 且未执行过 `time_stop_half` 时触发 | 减半 `(min(max(100, (shares // 200) * 100), available_shares) // 100) * 100` |
+| 4 | `realize_half` | `r_multiple >= 2.0` | 仅在 `stage not in {'realized', 'trailing', 'deviation'}` 且无已执行 `realize_half` 减仓记录时触发（消除 `realized + 2.5R` 重复减半） | 减半 `(min(max(100, (shares // 200) * 100), available_shares) // 100) * 100` |
+| 5 | `deviation_reduce` | `current_close > EMA20 + 4 * ATR14` | 独立判定（不被 1R 或已执行 2R 遮蔽）；`EMA20` 或 `ATR14` 缺失时绝不触发；`stage == 'deviation'` 或已执行过 `deviation_reduce` 时不再重复触发 | 减仓 1/3：`(min(shares // 3, available_shares) // 100) * 100`；取整后 `< 100` 股时不生成 `submit_item` |
+| 6 | `move_to_breakeven` | `r_multiple >= 1.0` | 仅在 `stage == 'initial'`、未执行 2R 减半且 `current_stop < round(entry_price * 1.003, 3) < current_close` 时触发 | 目标止损 `round(entry_price * 1.003, 3)`；生成 `stop_operation` |
+| 7 | `update_trailing` | `entry_atr > 0` 且 `peak_close - 3 * entry_atr > current_stop` | 仅在目标吊灯止损严格高于 `current_stop` 且低于 `current_close` 时触发；止损相等或更高时降级为 `hold` | 目标止损 `round(peak_close - 3 * entry_atr, 3)`；生成 `stop_operation` |
+| 8 | `hold` | 其余正常持仓状态 | 无交易或止损调整提交项 | `submit_item = null`, `stop_operation = null` |
+
+### 10.2 错误与安全门禁语义
+
+1. **上游行业状态路由顺序**：MCP `interfaces/rest/app.py` 中静态路由 `GET /api/sectors/status` 固定注册于动态路由 `GET /api/sectors/{sector_code}` 之前，防止 `status` 被误解析为板块代码。
+2. **账户级买入预检与零写入保证**：
+   - `POST /api/v1/strategy-operations/preflight` 与 `POST /api/v1/strategy-operations` (`operation_type="buy"`) 共用 `_evaluate_buy_preflight`。
+   - 服务端通过 `resolve_account` 校验账户归属（越权返回 `HTTP 404`），读取账户生效策略与风控参数调用 MCP `POST /api/strategy/preflight-orders`。
+   - MCP 超时或内部双凭证缺失返回 `HTTP 503`；市场门禁 `can_open=False`、非正式快照、请求标的未返回、行情日期与 `candidate_date` 不匹配、成交价高于 `entry_cap`、可用现金不足、持仓数达上限或新增后总开放风险超上限时返回 `HTTP 422`，数据库写入行数为 `0`。
+3. **止损确认幂等与并发防回退**：
+   - 仅当 `suggested_stop > current_stop + 1e-6` 时在 `/api/v1/suggestions` 生成 `stop_operation`。
+   - 复用 `POST /api/v1/strategy-operations` (`operation_type="trailing_stop"`)：相同 `idempotency_key` 双击幂等返回同一流水；不同 `idempotency_key` 并发或重复提交时，服务端重算目标止损并在事务内执行条件更新 `UPDATE position SET current_stop = :new_stop ... WHERE id = :id AND closed_at IS NULL AND current_stop < :new_stop`，`rowcount == 0` 时拒绝写入并返回 `HTTP 422`，刷新后建议卡片确认项消失。
+
+### 10.3 六层选股漏斗与交易员「先持仓后开仓」决策契约（2026-11-22 增量闭环）
+
+1. **MCP 趋势池六层漏斗与淘汰样本诊断（`GET /api/screener/trend-pool`）**：
+   - 新增 `funnel` 六层统计（`universe_gate` 可交易股票池 → `liquidity_volume_gate` 流动性与量比硬门禁 → `trend_structure_gate` 趋势模板与 EMA 多头结构 → `rs_rank_gate` 60 日横截面 RS 前 30% → `industry_gate` 行业趋势与 20 日超额准入 → `strategy_breakout_gate` 趋势突破策略确认）。
+   - 新增 `rejected_candidates`（按失败项最少与横截面 RS 排序的落选样本）与可选参数 `include_rejected=true|false`（默认 `false` 保持向后兼容）。
+2. **动态指标与订单预检横截面证据对齐（`stock_dimensions.py:build_codes_analysis`）**：
+   - `get_dynamic_indicators` 与 `get_order_preflight` 动态评估 `trend_following` 时，自动从当日 `build_trend_pool(..., include_rejected=True)`（或已落库 `strategy_scores` 证据）注入 `stock_rs_rank`、`stock_rs_total`、`industry_gate_passed`、`industry_gate_note`，避免动态预检因未传横截面排名参数而误报 `missing: ["stock_rs_rank_60d", "industry_strength"]`。
+3. **操作建议「先管持仓、后看开仓」分级与四道门禁分解（`GET /api/v1/suggestions`）**：
+   - `holding_items` 新增 `action_group`（`urgent_exit` 今日必做止损/减仓、`stop_upgrade` 今日必做止损上移保护、`review` 待复核、`hold` 正常持有观察）与 `action_group_label`。
+   - `candidate_items` 新增 `action_group`（`executable` 今日可执行、`blocked_by_risk` 策略突破但门禁/风控受限、`watch_wait` 观察池待突破）、`is_holding`、`in_watchlist` 及 `gate_breakdown`（`market_gate_ok`、`industry_gate_ok`、`strategy_breakout_ok`、`account_risk_ok`、`blocking_stage`）。
+   - 顶层新增 `summary_counts` 汇总各档持仓与候选计数，前端 `SuggestionsView.vue` 与 `IndicatorScreenerView.vue` 直接渲染服务端分级与门禁证据，不在浏览器重算。
+
+
diff --git "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md" "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md"
index a78ea86..71124af 100644
--- "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md"
+++ "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md"
@@ -9,6 +9,8 @@ MCP Token、MCP REST Key、Strategy Config Internal Token 是三种不同凭证
 - MCP REST BFF 使用 X-Internal-API-Key，并有内网来源限制。
 - MCP 读取 Backend active strategy rules 使用 X-Internal-Config-Token。
 
+独立 Agent 接入 MCP Streamable HTTP `/mcp` 可使用外部 OAuth/OIDC 授权服务器 + MCP OAuth Resource Server；资源端校验 issuer、resource audience、JWT 签名与工具 scope。该授权只作用于 `/mcp`，不替代 Backend → MCP REST BFF 的双凭证和私网边界，也不授权 Front 直连 MCP。ChatGPT/Claude 入口只能经受控 TLS Tunnel/反向代理转发 `/mcp`，REST `/api/*` 不得进入公网代理；MCP 用户 scope 不代表 Backend 用户/租户数据隔离。
+
 当前 Backend MCP Proxy 只发送 Bearer，但 MCP REST 要求独立 REST Key；当前代理接受 GET/POST/PUT/DELETE 动态 path，源码未见精确 allowlist。Phase 1 必须对齐凭证并改为显式接口映射。
 
 ## 2. 当前与目标接口契约
diff --git "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md" "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md"
index aa3b587..45cf407 100644
--- "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md"
+++ "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md"
@@ -101,7 +101,9 @@ Front：读取规则 / 选择规则 / 执行扫描
 → Backend：计算候选计数，保存 rule_version/rule_hash/data_quality
 → Front：扫描统计 / 候选列表 / 候选详情 / 扫描历史
 
-任务状态：RUNNING、COMPLETED、PARTIAL、FAILED。分页超过 Backend 扫描上限时，任务必须为 PARTIAL 并给出覆盖警告。
+历史回测：Front 选择当前扫描通过结果集或单只候选 → Backend 校验工作区/任务/候选归属并读取规则快照 → MCP 按相同规则回放历史信号 → Front 显示样本区间、统计、近期信号和偏差说明。
+
+任务状态：RUNNING、COMPLETED、PARTIAL、FAILED。Backend 接收扫描请求后返回 202，由进程内后台任务读取 MCP 并持久化；Front 轮询任务详情。Backend 重启时遗留 RUNNING 任务标为 FAILED。分页超过 Backend 扫描上限时，任务必须为 PARTIAL 并给出覆盖警告。
 
 ## 6. Backend API
 
@@ -113,6 +115,7 @@ Front：读取规则 / 选择规则 / 执行扫描
 | GET | /api/v1/screener/runs/{run_id} | 扫描任务详情 |
 | GET | /api/v1/screener/runs/{run_id}/candidates | 候选分页/状态过滤 |
 | GET | /api/v1/screener/candidates/{candidate_id} | 候选证据详情 |
+| POST | /api/v1/screener/runs/{run_id}/backtest | 按任务规则回测通过结果集或指定股票 |
 
 扫描请求只接受日期、Profile 和已知规则 ID。MVP 禁止用户传入账户权益、仓位或自定义表达式作为筛选权威。
 
@@ -145,13 +148,15 @@ Front：读取规则 / 选择规则 / 执行扫描
 
 第一期单页包含：
 - 交易日期选择；留空使用 MCP 最新完成日线。
-- 20 项规则开关；默认全选。
+- 20 项筛选条件分为两组：均线排列、流动性、长期趋势、相对强度排名、偏离均线幅度、成交量比、成交额比、收盘位置等 8 项硬性筛选默认选中；其余 12 项指标筛选默认未选中。
 - 执行全市场扫描。
 - 评估数量、严格通过、未通过、数据不足统计。
 - 数据质量、覆盖率、分页和警告。
 - 候选状态筛选和表格。
-- 候选详情：收盘价、RS、ADX、量比、成交额比、逐条规则 value/threshold/status、failures、missing。
+- 候选列表支持按策略评分、股票代码、收盘价、60 日涨幅和任一筛选条件的实际指标值进行服务端排序。
+- 候选详情：中文展示股票指标、逐条筛选条件的实际值/筛选标准/匹配状态，以及未通过条件和缺失指标。
 - 当前工作区最近扫描历史。
+- 统一历史回测：扫描结果集按钮仅回测严格通过股票；行内个股回测只使用被选候选。日期范围和交易日窗口统一，规则从扫描快照读取。
 
 ## 9. 分阶段实施
 
@@ -159,13 +164,13 @@ Front：读取规则 / 选择规则 / 执行扫描
 读取三个仓库最新 main；确认筛选条件、统一指标证据、MCP REST path；冻结 MVP 规则 ID、状态语义和数据质量处理。
 
 ### 阶段 A：MCP 证据扩展
-增加 include_rejected 可选参数；对每个评估行生成 screen_status；输出通过、拒绝、数据不足计数；默认行为不变，旧调用方不受影响。
+增加 include_rejected 可选参数；对每个评估行生成 screen_status；输出通过、拒绝、数据不足计数；回测增加 symbols 范围参数，保留全市场相对强度排名口径；默认行为不变，旧调用方不受影响。
 
 ### 阶段 B：Backend 任务与快照
-补齐 MCP 指标选股与回测 client adapter；注册原有指标选股路由；增加 screener run/candidate 模型与 Alembic 0008；新增配置、扫描、历史、候选查询 API；强制 workspace 过滤，固化 MCP 证据。
+补齐 MCP 指标选股与回测 client adapter；注册原有指标选股路由；增加 screener run/candidate 模型与 Alembic 0008；新增配置、扫描、历史、候选查询和任务回测 API；强制 workspace 过滤，固化 MCP 证据。
 
 ### 阶段 C：Front 工作台
-增加 DTO 与 Backend API client；实现指标选股单页；连接规则、扫描、统计、候选和历史接口；候选详情展示原始证据，不在前端重算。
+增加 DTO 与 Backend API client；实现指标选股单页；连接规则、扫描、统计、候选、历史和统一回测接口；移除即时指标筛选；候选详情展示原始证据，不在前端重算。
 
 ### 阶段 D：全链路评审
 对照路由、DTO、数据库、规则、证据、权限和错误处理；记录阻断项、风险项和未验证项；输出独立评审文件。
@@ -178,9 +183,10 @@ Front：读取规则 / 选择规则 / 执行扫描
 - 同一工作区可查询历史；跨工作区访问返回 404。
 - rule_version、rule_hash、config_snapshot、trade_date、quality_status 可追溯。
 - Front 能完成配置、扫描、候选列表和详情查看。
+- Front 能对一次扫描的严格通过结果集或单只股票启动回测，Backend 用任务规则快照调用 MCP。
 - 页面不直连 MCP，不计算指标或评分。
 - 候选不会被标记为交易授权或自动下单信号。
 
 ## 11. 非目标与后续事项
 
-MVP 不含账户 Gate、MarketGate 审批、自动下单、策略编辑器、复杂异步任务调度、回测参数寻优。全市场扫描当前由 Backend 同步聚合 MCP 分页，正式生产大规模扫描前应迁移为后台 Job + 进度轮询，避免 HTTP 请求时间过长。历史快照保留周期、压缩策略和大规模 JSON 索引属于后续容量治理事项。
+MVP 不含账户 Gate、MarketGate 审批、自动下单、策略编辑器、分布式任务队列、回测参数寻优。当前扫描由单个 Backend 进程内后台任务执行并通过任务详情轮询；多实例/高并发部署前仍需迁移到共享队列与 worker。历史快照保留周期、压缩策略和大规模 JSON 索引属于后续容量治理事项。
diff --git "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md" "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md"
index 3f905b2..cc91468 100644
--- "a/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md"
+++ "b/docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md"
@@ -1,17 +1,17 @@
 # 指标选股 MVP 全链路代码评审报告
 
-评审类型：基于本次变更内容的静态代码评审。
+评审类型：三仓库实现审查、针对性自动化验证与静态代码评审。
 评审范围：mcp-finance-data、ai-finance-backend、ai-finance-front。
 CI/CD：按要求未运行、未触发。
-运行时结论：未执行真实数据库迁移、接口联调或浏览器验收；不得将静态评审等同于运行验收。
+运行时结论：已在本机 Postgres 应用选股迁移并完成一次 Backend → MCP → Backend 快照 API 实扫；未执行生产数据库迁移，未进行浏览器手工验收。
 
 ## 1. 评审结论
 
-静态评审通过，带部署前置条件。
+实现审查通过，带部署前置条件。已修复 MCP 状态模式的未定义统计量、无效候选状态值、扫描规则 hash 在空结果时不可追溯、Backend 重复注册旧指标选股路由，以及 Alembic 双头迁移图等问题。
 
-本次变更形成 Front → Backend → MCP → Backend 快照 → Front 展示的 MVP 主链路。代码边界基本符合约定：指标公式与规则判定在 MCP，扫描任务与多租户快照在 Backend，Front 只做交互与展示。
+实现形成 Front → Backend → MCP → Backend 快照 → Front 展示的 MVP 主链路。指标公式与规则判定在 MCP，扫描任务与工作区隔离快照在 Backend，Front 通过 Backend 展示扫描状态、分页候选和逐条证据。
 
-本次未触发 CI/CD，也未运行测试，因此不能声明构建、测试或生产运行通过。部署前必须完成迁移和接口联调。
+针对性单测、Backend API 测试和 Front 构建通过。本机全链路扫描返回 HTTP 200 并固化 4,998 条候选证据。未触发 CI/CD、未迁移生产数据库、未进行浏览器手工验收；因此本结论不代表生产部署验收。
 
 ## 2. 评审发现与处理
 
@@ -25,7 +25,10 @@ CI/CD：按要求未运行、未触发。
 | R-06 | High | 候选查询必须避免跨工作区泄露 | run/candidate 查询均按 workspace_id 过滤 |
 | R-07 | Blocker | Front router 引用 IndicatorScreenerView.vue，但当前 main 不存在该页面文件 | 新增页面实现并复用现有路由 |
 | R-08 | Medium | 缺失指标可能被错误地解释为筛选失败或通过 | 统一为 INSUFFICIENT_DATA，缺失不允许通过 |
-| R-09 | Medium | 大规模全市场扫描采用同步分页请求，存在请求耗时和网关超时风险 | MVP 设置分页读取上限并将截断标记为 PARTIAL；后续应迁移后台 Job |
+| R-09 | High | 大规模全市场扫描采用同步分页请求；本机全市场扫描约 85 秒 | Backend/MCP 扫描页大小提升至 500，截断仍标记 PARTIAL；生产规模应迁移后台 Job |
+| R-10 | Blocker | MCP include_rejected 分支未初始化统计计数，且输出 PASS 这一非契约状态 | 按全部评估行计算状态计数，统一使用 ELIGIBLE / REJECTED / INSUFFICIENT_DATA |
+| R-11 | High | 没有候选时扫描级 rule_hash 为空，规则身份无法追溯 | MCP 在筛选元数据返回基于版本、启用规则和阈值快照的 SHA-256；Backend 优先保存该值 |
+| R-12 | High | 后端重复挂载 indicator_screener，且 0008 扫描迁移未接入另一条活动迁移分支 | 移除重复路由挂载；扫描迁移同时依赖 0007 配置分支和 0010 终端分支 |
 
 ## 3. 全链路核对
 
@@ -54,10 +57,10 @@ CI/CD：按要求未运行、未触发。
 ## 4. 仍需关注的风险
 
 ### P1 — 同步扫描耗时
-Backend 当前同步读取 MCP 分页，最大读取 500 页。大型股票池或 MCP 单页计算耗时可能触发上游 HTTP 超时。MVP 已对分页截断标记 PARTIAL；生产规模使用前应改为后台 Job、进度轮询和可恢复分页。
+Backend 当前同步读取 MCP 分页，单页 500 条、最多 500 页。本机 4,998 条全市场扫描约 85 秒并成功固化，但此耗时仍可能触发较短的公网代理超时。MVP 对分页截断标记 PARTIAL；正式规模应改为后台 Job、进度轮询和可恢复分页。
 
 ### P1 — 规则 Hash 可用性
-MCP 返回的 rule_hash 取自实际策略证据。如果当日没有任何候选携带策略版本证据，run.rule_hash 可能为空。不能用 Front 自行计算 Hash 伪造规则身份。后续应由 MCP 在扫描级 meta 中始终返回规则版本/hash。
+扫描级 hash 已由 MCP 返回，不依赖某一条候选是否存在。hash 覆盖 MCP 规则版本、启用规则和阈值快照；后续若 MCP 增加新的生效参数，也必须纳入规范化快照哈希。
 
 ### P1 — 配置权威来源
 当前 MVP 配置 API 暴露规则 ID 与默认 Profile；实际阈值仍以 MCP 扫描响应中的 phase1_thresholds 为准。后续应让 Backend 规则发布服务成为统一权威，并由 MCP 返回完整 rule snapshot/hash。
@@ -72,15 +75,15 @@ MVP 未实现任务取消、重试、幂等键、队列和进度事件。用户
 
 | 项目 | 本次状态 |
 |---|---|
-| MCP 新增状态纯函数测试 | 已新增，未运行 |
-| Backend 新增 API/数据库测试 | 本次未新增端到端测试 |
-| Front TypeScript 检查 | 未运行 |
-| MCP pytest | 未运行 |
-| Backend pytest | 未运行 |
-| Alembic upgrade | 未运行 |
-| 三仓库接口联调 | 未运行 |
+| MCP 状态与指标选股测试 | 23 passed：`tests/unit/test_screener_mvp_status.py`、`tests/unit/test_ma_screener.py` |
+| Backend 选股 API 测试 | 10 passed：`tests/test_screener_runs.py`、`tests/test_indicator_screener.py` |
+| Front TypeScript 检查 | `npm run typecheck` 通过 |
+| Alembic 图检查 | `.venv/bin/alembic heads` 显示唯一 head：`0008_screener_runs` |
+| Alembic upgrade | 已对本机 Postgres 执行 `alembic upgrade heads`，当前唯一 head 为 `0008_screener_runs` |
+| Alembic downgrade | 未运行 |
+| Backend → MCP → Backend 快照 API 实扫 | 本机返回 HTTP 200，4,998 条候选、10 页，状态 PARTIAL（缺少策略评分/风险计划证据） |
 | 浏览器手工验收 | 未运行 |
-| CI/CD | 明确未触发 |
+| CI/CD | 未触发 |
 
 ## 6. 部署前必须完成
 
diff --git a/infra/dev.local.finance-front.plist b/infra/dev.local.finance-front.plist
index 93d73c3..1137800 100644
--- a/infra/dev.local.finance-front.plist
+++ b/infra/dev.local.finance-front.plist
@@ -8,12 +8,12 @@
   <key>ProgramArguments</key>
   <array>
     <string>/usr/local/bin/node</string>
-    <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-front/node_modules/vite/bin/vite.js</string>
+    <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/node_modules/vite/bin/vite.js</string>
     <string>--strictPort</string>
   </array>
 
   <key>WorkingDirectory</key>
-  <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-front</string>
+  <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend</string>
 
   <!-- 开发前端：常驻并随登录启动；公网 8080 仍由 nginx 提供 dist 静态产物。 -->
   <key>RunAtLoad</key>
diff --git a/infra/nginx/dev.local.finance-nginx.plist b/infra/nginx/dev.local.finance-nginx.plist
index 5308ed5..29317fe 100644
--- a/infra/nginx/dev.local.finance-nginx.plist
+++ b/infra/nginx/dev.local.finance-nginx.plist
@@ -23,7 +23,7 @@
   <array>
     <string>/usr/local/opt/nginx/bin/nginx</string>
     <string>-p</string>
-    <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-assistant/infra/nginx</string>
+    <string>/Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/specs/infra/nginx</string>
     <string>-c</string>
     <string>nginx.conf</string>
     <string>-g</string>
diff --git a/infra/nginx/finance.conf b/infra/nginx/finance.conf
index 7cfe2a9..abd9d3d 100644
--- a/infra/nginx/finance.conf
+++ b/infra/nginx/finance.conf
@@ -12,7 +12,7 @@ server {
     server_name _;
 
     # ── 静态根目录（绝对路径；改这里即可换前端）─────────────────────────
-    root  /Users/xiaozhe/lksharing/ai-assistant/ai-finance-front/dist;
+    root  /Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/dist;
     index index.html;
 
     # ── /mcp：MCP Streamable HTTP ─────────────────────────────────────
```


---

## 5. 关联上下游调用链补充证据

_如需补充未修改的上下游调用方源码，可通过 `--files path1,path2` 附加_
