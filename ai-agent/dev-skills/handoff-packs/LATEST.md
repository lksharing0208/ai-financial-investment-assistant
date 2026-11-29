# [Stage 4 代码实现总结与独立盲审文件] CODE_REVIEW_PACK (`LATEST_CODE-REVIEW.md`)

> **写入引擎**：`Gemini`
> **读取引擎**：`GPT`
> **生成时间**：`2026-11-28 22:51:49`
> **检测到变更文件数**：`151`

---

## 1. 任务目标与实现总结（审查基准）

- **任务标识 (`task_id`)**：`TASK-20260417-SCREENER-V22-V30-EVOLUTION`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **涉及模块 (`module`)**：`mcp+backend+frontend+specs`
- **本次改动目标 (`goal`)**：完成F01-F13全量修复与复验、本地PostgreSQL备份与0003正式迁移、14大核心板块/ETF/规则落库与161.6万行非核心股票数据清理
- **设计参考 (`design`)**：`.agents/handoff-packs/LATEST_DESIGN.md`
- **验收标准 (`acceptance`)**：无 Blocker/Major (P0/P1) 缺陷；边界条件、异常路径、权限隔离与三仓契约完全对齐

### 实现方总结说明
已完成代码修改，请对下方真实 git diff 进行独立红队盲审。

---

## 2. 多仓 Git 基线状态

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | `4e33b41` | 83 |
| `ai-finance-backend` | `main` | `2b31727` | `7b84c68` | 29 |
| `ai-finance-frontend` | `main` | `adadfc1` | `ee5c3d8` | 13 |
| `specs` | `main` | `78aa64d` | `16ec2bf` | 26 |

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
 M config/etf_map.json
 M config/reference/theme_info.csv
 M config/reference/theme_stock.csv
 M infra/dev.local.finance-mcp.plist
 M scripts/compensate.py
 M scripts/daily_pipeline.py
 M scripts/daily_sync.py
 M scripts/sync_concepts_ths.py
 M scripts/sync_daily.py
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
 M src/mcp_server_finance_data/domain/models.py
 M src/mcp_server_finance_data/infrastructure/db/database.py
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
 M src/mcp_server_finance_data/jobs/theme_seed.py
 M src/mcp_server_finance_data/research/candidate_backtest.py
 M src/mcp_server_finance_data/settings.py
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
?? .sync_daily.lock
?? backups/
?? config/rules/screening_v2.0.json
?? config/rules/strategy_trend-pullback-restart-v2.1.json
?? config/rules/strategy_trend-pullback-restart-v2.2.json
?? infra/dev.local.finance-daily-catchup.plist
?? infra/dev.local.finance-daily-compensate.plist
?? infra/dev.local.finance-daily-sync.plist
?? infra/dev.local.finance-sync-watchdog.plist
?? infra/install_sync_jobs.sh
?? infra/setup_pmset_wake.sh
?? migrations/versions/0002_sync_job_audit.py
?? migrations/versions/0003_core_theme_etf_fundamental_pit.py
?? scripts/purge_non_core_theme_stocks.py
?? scripts/run_job.sh
?? scripts/sync_financials_pit.py
?? scripts/sync_watchdog.py
?? src/mcp_server_finance_data/application/screening/fundamental_engine.py
?? src/mcp_server_finance_data/infrastructure/db/migrations/014_sync_job_audit.sql
?? src/mcp_server_finance_data/infrastructure/db/migrations/015_core_theme_etf_fundamental_pit.sql
?? src/mcp_server_finance_data/jobs/readiness.py
?? tests/test_screener_v2_baseline.py
?? tests/unit/test_core_theme_etf_fundamental_v22.py
?? tests/unit/test_sync_reliability.py
```
#### `git diff --stat`
```text
README.md                                          |    8 +-
 config/etf_map.json                                |  113 +-
 config/reference/theme_info.csv                    |    1 -
 config/reference/theme_stock.csv                   |   40 -
 infra/dev.local.finance-mcp.plist                  |    3 +-
 scripts/compensate.py                              |    4 +-
 scripts/daily_pipeline.py                          |   94 +-
 scripts/daily_sync.py                              |  478 +++++---
 scripts/sync_concepts_ths.py                       |   49 +-
 scripts/sync_daily.py                              |   19 +-
 src/mcp_server_finance_data/application/context.py |    3 +-
 .../application/data_ops/quality.py                |   38 +-
 .../application/indicators/indicator_checks.py     |  332 ++---
 .../application/market_data/market_tools.py        | 1058 ++++++++++++++--
 .../application/screening/screener.py              |    6 +-
 .../application/screening/screening_rules.py       |  102 +-
 .../application/screening/stock_dimensions.py      |  211 +++-
 .../application/screening/strategy_config.py       |   67 +-
 .../application/screening/strategy_engine.py       | 1271 +++++++++++++++-----
 .../domain/indicators/core.py                      |  103 +-
 .../domain/indicators/kline_patterns.py            |  209 +++-
 src/mcp_server_finance_data/domain/models.py       |  124 ++
 .../infrastructure/db/database.py                  |   50 +
 .../infrastructure/db/models.py                    |  191 ++-
 .../infrastructure/db/repository.py                | 1044 +++++++++++++++-
 .../infrastructure/providers/akshare_provider.py   |   31 +-
 .../infrastructure/providers/baostock_provider.py  |  136 ++-
 .../infrastructure/providers/eastmoney.py          |   43 +-
 .../infrastructure/providers/eastmoney_provider.py |    3 +
 .../infrastructure/providers/factory.py            |    4 +-
 .../infrastructure/routing/router.py               |   58 +-
 .../interfaces/mcp/toolsets/screening.py           |   24 +-
 src/mcp_server_finance_data/interfaces/rest/app.py |   41 +-
 src/mcp_server_finance_data/jobs/__init__.py       |   10 +
 src/mcp_server_finance_data/jobs/commands.py       |    8 +-
 .../jobs/compute_indicators.py                     |   57 +-
 .../jobs/data_compensation.py                      |  231 +++-
 src/mcp_server_finance_data/jobs/strategy_daily.py |  324 ++---
 src/mcp_server_finance_data/jobs/sync_daily.py     |  148 ++-
 src/mcp_server_finance_data/jobs/sync_etfs.py      |   68 +-
 src/mcp_server_finance_data/jobs/sync_industry.py  |   78 +-
 .../jobs/sync_market_bulk.py                       |  213 ++--
 src/mcp_server_finance_data/jobs/theme_seed.py     |  263 +++-
 .../research/candidate_backtest.py                 |   75 +-
 src/mcp_server_finance_data/settings.py            |   50 +-
 tests/indicators/test_core.py                      |    8 +
 tests/indicators/test_kline_patterns.py            |   79 +-
 tests/integration/test_market_sector_report.py     |   46 +-
 tests/integration/test_pipeline_offline.py         |   15 +-
 .../test_strategy_candidate_consumer.py            |    4 +-
 tests/integration/test_strategy_closed_loop.py     |   30 +-
 tests/integration/test_strategy_daily.py           |   41 +-
 tests/test_strategy_engine.py                      |  230 +---
 tests/unit/test_candidate_backtest.py              |    2 +-
 tests/unit/test_indicator_checks.py                |  120 +-
 tests/unit/test_strategy_config_labels.py          |    2 +-
 tests/unit/test_trend_boards.py                    |  177 +++
 tests/unit/test_universe_and_screener.py           |   25 +-
 .../test_v2_indicators_patterns_state_machine.py   |   25 +-
 59 files changed, 6405 insertions(+), 1882 deletions(-)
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
diff --git a/config/etf_map.json b/config/etf_map.json
index d756b16..e897692 100644
--- a/config/etf_map.json
+++ b/config/etf_map.json
@@ -1,130 +1,105 @@
 {
-  "version": "v1.0",
-  "as_of": "2026-10-18",
+  "version": "v2.0",
+  "as_of": "2026-11-28",
   "notes": [
-    "主题/板块到 ETF 的可解释映射；relation=direct 表示名称直接对应，proxy 表示用相近宽基/行业 ETF 代理。",
-    "ETF 日线来自新浪 fund_etf_hist_sina，当前报价来自新浪实时行情；不把 ETF 当作个股买卖信号。"
+    "十五五 14 大核心板块到场内 ETF 的权威映射；已移除消费银发(THEME_CONSUMPTION)与农业等非核心方向。",
+    "is_primary=true 表示该核心板块的首选基准 ETF；relation=direct 为直属主题 ETF，proxy 为代表性行业 ETF。"
   ],
   "themes": {
     "THEME_AI": [
-      { "code": "159819.SZ", "name": "人工智能ETF", "relation": "direct" },
-      { "code": "512930.SH", "name": "AI ETF", "relation": "direct" }
+      { "code": "159819.SZ", "name": "人工智能ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "512930.SH", "name": "AI ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_SEMICONDUCTOR": [
-      { "code": "512480.SH", "name": "半导体ETF", "relation": "direct" },
-      { "code": "159995.SZ", "name": "芯片ETF", "relation": "direct" }
+      { "code": "512480.SH", "name": "半导体ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159995.SZ", "name": "芯片ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_ROBOT": [
-      { "code": "159770.SZ", "name": "机器人ETF", "relation": "direct" },
-      { "code": "562500.SH", "name": "机器人ETF", "relation": "direct" }
+      { "code": "562500.SH", "name": "机器人ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159770.SZ", "name": "机器人ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_ADVANCED_MFG": [
-      { "code": "516800.SH", "name": "智能制造ETF", "relation": "direct" },
-      { "code": "159663.SZ", "name": "机床ETF", "relation": "direct" }
+      { "code": "516800.SH", "name": "智能制造ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159663.SZ", "name": "机床ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_AEROSPACE": [
-      { "code": "159227.SZ", "name": "航天航空ETF", "relation": "direct" },
-      { "code": "512660.SH", "name": "军工ETF", "relation": "proxy" }
+      { "code": "159227.SZ", "name": "航天航空ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "512660.SH", "name": "军工ETF", "relation": "proxy", "is_primary": false, "priority": 2 }
     ],
     "THEME_LOW_ALTITUDE": [
-      { "code": "159230.SZ", "name": "通用航空ETF", "relation": "direct" },
-      { "code": "159218.SZ", "name": "卫星产业ETF", "relation": "proxy" }
+      { "code": "159230.SZ", "name": "通用航空ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159218.SZ", "name": "卫星产业ETF", "relation": "proxy", "is_primary": false, "priority": 2 }
     ],
     "THEME_POWER_GRID": [
-      { "code": "159611.SZ", "name": "电力ETF", "relation": "proxy" }
+      { "code": "159611.SZ", "name": "电力ETF", "relation": "proxy", "is_primary": true, "priority": 1 }
     ],
     "THEME_ENERGY_STORAGE": [
-      { "code": "159566.SZ", "name": "储能电池ETF", "relation": "direct" },
-      { "code": "516160.SH", "name": "新能源ETF", "relation": "direct" }
+      { "code": "159566.SZ", "name": "储能电池ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "516160.SH", "name": "新能源ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_NEW_MATERIAL": [
-      { "code": "159763.SZ", "name": "新材料ETF", "relation": "direct" },
-      { "code": "516360.SH", "name": "新材料ETF", "relation": "direct" }
+      { "code": "159763.SZ", "name": "新材料ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "516360.SH", "name": "新材料ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_BIOMEDICINE": [
-      { "code": "512010.SH", "name": "医药ETF", "relation": "direct" },
-      { "code": "159992.SZ", "name": "创新药ETF", "relation": "direct" }
+      { "code": "159992.SZ", "name": "创新药ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "512010.SH", "name": "医药ETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_SOFTWARE": [
-      { "code": "562930.SH", "name": "软件ETF", "relation": "direct" },
-      { "code": "159998.SZ", "name": "计算机ETF", "relation": "proxy" }
+      { "code": "562930.SH", "name": "软件ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159998.SZ", "name": "计算机ETF", "relation": "proxy", "is_primary": false, "priority": 2 }
     ],
     "THEME_6G": [
-      { "code": "515050.SH", "name": "5G通信ETF", "relation": "direct" },
-      { "code": "159994.SZ", "name": "5GETF", "relation": "direct" }
+      { "code": "515050.SH", "name": "5G通信ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159994.SZ", "name": "5GETF", "relation": "direct", "is_primary": false, "priority": 2 }
     ],
     "THEME_GREEN": [
-      { "code": "512580.SH", "name": "环保ETF", "relation": "direct" },
-      { "code": "159639.SZ", "name": "碳中和ETF", "relation": "proxy" }
+      { "code": "512580.SH", "name": "环保ETF", "relation": "direct", "is_primary": true, "priority": 1 },
+      { "code": "159639.SZ", "name": "碳中和ETF", "relation": "proxy", "is_primary": false, "priority": 2 }
     ],
     "THEME_NUCLEAR": [
-      { "code": "159611.SZ", "name": "电力ETF", "relation": "proxy" }
-    ],
-    "THEME_CONSUMPTION": [
-      { "code": "159928.SZ", "name": "消费ETF", "relation": "direct" },
-      { "code": "512690.SH", "name": "酒ETF", "relation": "proxy" }
+      { "code": "159611.SZ", "name": "电力ETF", "relation": "proxy", "is_primary": true, "priority": 1 }
     ]
   },
   "sectors": {
-    "CSI_A01": [{ "code": "159825.SZ", "name": "农业ETF", "relation": "direct" }],
-    "CSI_A03": [{ "code": "159825.SZ", "name": "农业ETF", "relation": "proxy" }],
-    "CSI_B06": [{ "code": "515220.SH", "name": "煤炭ETF", "relation": "direct" }],
-    "CSI_B07": [{ "code": "159148.SZ", "name": "石油天然气ETF", "relation": "direct" }],
-    "CSI_C13": [{ "code": "159843.SZ", "name": "食品饮料ETF", "relation": "proxy" }],
-    "CSI_C14": [{ "code": "159843.SZ", "name": "食品饮料ETF", "relation": "direct" }],
-    "CSI_C15": [{ "code": "512690.SH", "name": "酒ETF", "relation": "proxy" }],
-    "CSI_C26": [{ "code": "516120.SH", "name": "化工ETF", "relation": "direct" }],
+    "CSI_C26": [{ "code": "159763.SZ", "name": "新材料ETF", "relation": "proxy" }],
     "CSI_C27": [{ "code": "512010.SH", "name": "医药ETF", "relation": "direct" }],
-    "CSI_C30": [{ "code": "159745.SZ", "name": "建材ETF", "relation": "direct" }],
-    "CSI_C31": [{ "code": "515210.SH", "name": "钢铁ETF", "relation": "direct" }],
-    "CSI_C32": [{ "code": "512400.SH", "name": "有色金属ETF", "relation": "direct" }],
+    "CSI_C28": [{ "code": "159763.SZ", "name": "新材料ETF", "relation": "proxy" }],
+    "CSI_C30": [{ "code": "159763.SZ", "name": "新材料ETF", "relation": "proxy" }],
+    "CSI_C31": [{ "code": "159763.SZ", "name": "新材料ETF", "relation": "proxy" }],
+    "CSI_C32": [{ "code": "516360.SH", "name": "新材料ETF", "relation": "proxy" }],
     "CSI_C34": [
       { "code": "516800.SH", "name": "智能制造ETF", "relation": "proxy" },
       { "code": "159663.SZ", "name": "机床ETF", "relation": "proxy" }
     ],
     "CSI_C35": [{ "code": "516800.SH", "name": "智能制造ETF", "relation": "proxy" }],
-    "CSI_C36": [{ "code": "516840.SH", "name": "汽车ETF", "relation": "direct" }],
     "CSI_C37": [
       { "code": "159227.SZ", "name": "航天航空ETF", "relation": "direct" },
       { "code": "512660.SH", "name": "军工ETF", "relation": "proxy" }
     ],
     "CSI_C38": [
-      { "code": "159611.SZ", "name": "电力ETF", "relation": "proxy" },
+      { "code": "159566.SZ", "name": "储能电池ETF", "relation": "proxy" },
       { "code": "516160.SH", "name": "新能源ETF", "relation": "proxy" }
     ],
     "CSI_C39": [
+      { "code": "512480.SH", "name": "半导体ETF", "relation": "proxy" },
       { "code": "159995.SZ", "name": "芯片ETF", "relation": "proxy" },
       { "code": "515050.SH", "name": "5G通信ETF", "relation": "proxy" }
     ],
     "CSI_C40": [{ "code": "516800.SH", "name": "智能制造ETF", "relation": "proxy" }],
+    "CSI_C42": [{ "code": "512580.SH", "name": "环保ETF", "relation": "proxy" }],
     "CSI_D44": [{ "code": "159611.SZ", "name": "电力ETF", "relation": "direct" }],
-    "CSI_E48": [{ "code": "516970.SH", "name": "基建ETF", "relation": "direct" }],
-    "CSI_F51": [{ "code": "159928.SZ", "name": "消费ETF", "relation": "proxy" }],
-    "CSI_F52": [{ "code": "159928.SZ", "name": "消费ETF", "relation": "proxy" }],
-    "CSI_G53": [{ "code": "516910.SH", "name": "物流ETF", "relation": "proxy" }],
-    "CSI_G54": [{ "code": "516910.SH", "name": "物流ETF", "relation": "proxy" }],
-    "CSI_G55": [{ "code": "516910.SH", "name": "物流ETF", "relation": "proxy" }],
-    "CSI_G58": [{ "code": "516910.SH", "name": "物流ETF", "relation": "proxy" }],
-    "CSI_G59": [{ "code": "516910.SH", "name": "物流ETF", "relation": "proxy" }],
-    "CSI_H61": [{ "code": "159766.SZ", "name": "旅游ETF", "relation": "proxy" }],
-    "CSI_H62": [{ "code": "159766.SZ", "name": "旅游ETF", "relation": "proxy" }],
+    "CSI_D46": [{ "code": "512580.SH", "name": "环保ETF", "relation": "proxy" }],
+    "CSI_G56": [{ "code": "159230.SZ", "name": "通用航空ETF", "relation": "proxy" }],
     "CSI_I63": [{ "code": "515050.SH", "name": "5G通信ETF", "relation": "proxy" }],
-    "CSI_I64": [
-      { "code": "159805.SZ", "name": "传媒ETF", "relation": "proxy" },
-      { "code": "159869.SZ", "name": "游戏ETF", "relation": "proxy" }
-    ],
+    "CSI_I64": [{ "code": "159819.SZ", "name": "人工智能ETF", "relation": "proxy" }],
     "CSI_I65": [
       { "code": "562930.SH", "name": "软件ETF", "relation": "direct" },
       { "code": "159998.SZ", "name": "计算机ETF", "relation": "proxy" }
     ],
-    "CSI_J66": [{ "code": "512800.SH", "name": "银行ETF", "relation": "direct" }],
-    "CSI_J67": [{ "code": "512000.SH", "name": "券商ETF", "relation": "direct" }],
-    "CSI_J68": [{ "code": "515630.SH", "name": "保险证券ETF", "relation": "direct" }],
-    "CSI_K70": [{ "code": "512200.SH", "name": "房地产ETF", "relation": "direct" }],
+    "CSI_M73": [{ "code": "159992.SZ", "name": "创新药ETF", "relation": "proxy" }],
     "CSI_N77": [{ "code": "512580.SH", "name": "环保ETF", "relation": "direct" }],
-    "CSI_Q84": [{ "code": "512010.SH", "name": "医药ETF", "relation": "proxy" }],
-    "CSI_R86": [{ "code": "159805.SZ", "name": "传媒ETF", "relation": "proxy" }],
-    "CSI_R87": [{ "code": "159805.SZ", "name": "传媒ETF", "relation": "direct" }],
-    "CSI_R88": [{ "code": "159805.SZ", "name": "传媒ETF", "relation": "proxy" }]
+    "CSI_N78": [{ "code": "512580.SH", "name": "环保ETF", "relation": "proxy" }],
+    "CSI_Q84": [{ "code": "512010.SH", "name": "医药ETF", "relation": "proxy" }]
   }
 }
diff --git a/config/reference/theme_info.csv b/config/reference/theme_info.csv
index bfbedcc..0c7b477 100644
--- a/config/reference/theme_info.csv
+++ b/config/reference/theme_info.csv
@@ -13,4 +13,3 @@ THEME_SOFTWARE,v1.0,国产软件与自主可控,1,操作系统/数据库/中间
 THEME_6G,v1.0,6G与新一代通信,3,通信设备/光通信/射频/卫星通信,十五五：前瞻布局第六代移动通信（6G）,"['C39', 'I63']","['CSI_C39', 'CSI_I63']",80,2026-10-14 21:00:53.297682+08:00
 THEME_GREEN,v1.0,绿色低碳,1,节能环保/资源循环/绿色制造/碳管理,十五五：推进绿色低碳转型,"['N77', 'C42', 'D46', 'N78']","['CSI_C42', 'CSI_D46', 'CSI_N77', 'CSI_N78']",7,2026-10-14 21:00:53.299978+08:00
 THEME_NUCLEAR,v1.0,核能与未来能源,1,核电/核电设备/核燃料（核聚变属远期未来产业）,十五五：能源安全、核聚变能未来产业布局,['D44'],['CSI_D44'],32,2026-10-14 21:00:53.302902+08:00
-THEME_CONSUMPTION,v1.0,消费与国内大市场,1,服务消费/食品饮料/零售/养老医疗,十五五：建设强大国内市场、扩大内需,"['C13', 'C14', 'C15', 'F51', 'F52']","['CSI_C13', 'CSI_C14', 'CSI_C15', 'CSI_F51', 'CSI_F52']",40,2026-10-14 21:00:53.307407+08:00
diff --git a/config/reference/theme_stock.csv b/config/reference/theme_stock.csv
index 9cdae43..42c825d 100644
--- a/config/reference/theme_stock.csv
+++ b/config/reference/theme_stock.csv
@@ -862,43 +862,3 @@ THEME_NUCLEAR,600863.SH,v1.0,华能蒙电,industry_index,D44,2026-10-14
 THEME_NUCLEAR,600995.SH,v1.0,南网储能,industry_index,D44,2026-10-14
 THEME_NUCLEAR,601016.SH,v1.0,节能风电,industry_index,D44,2026-10-14
 THEME_NUCLEAR,601991.SH,v1.0,大唐发电,industry_index,D44,2026-10-14
-THEME_CONSUMPTION,600519.SH,v1.0,贵州茅台,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,600809.SH,v1.0,山西汾酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,600887.SH,v1.0,伊利股份,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,000568.SZ,v1.0,泸州老窖,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,000596.SZ,v1.0,古井贡酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,000858.SZ,v1.0,五粮液,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,000895.SZ,v1.0,双汇发展,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,000963.SZ,v1.0,华东医药,industry_index,F52,2026-10-14
-THEME_CONSUMPTION,002304.SZ,v1.0,洋河股份,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,002311.SZ,v1.0,海大集团,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,300999.SZ,v1.0,金龙鱼,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,600600.SH,v1.0,青岛啤酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,601607.SH,v1.0,上海医药,industry_index,F52,2026-10-14
-THEME_CONSUMPTION,603288.SH,v1.0,海天味业,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,603369.SH,v1.0,今世缘,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,605499.SH,v1.0,东鹏饮料,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,000034.SZ,v1.0,神州数码,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,000062.SZ,v1.0,深圳华强,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,000729.SZ,v1.0,燕京啤酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,002299.SZ,v1.0,圣农发展,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,002461.SZ,v1.0,珠江啤酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,002568.SZ,v1.0,百润股份,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,300146.SZ,v1.0,汤臣倍健,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,300475.SZ,v1.0,香农芯创,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,300972.SZ,v1.0,万辰集团,industry_index,F52,2026-10-14
-THEME_CONSUMPTION,301498.SZ,v1.0,乖宝宠物,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,600132.SH,v1.0,重庆啤酒,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,600298.SH,v1.0,安琪酵母,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,600299.SH,v1.0,安迪苏,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,600511.SH,v1.0,国药股份,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,600655.SH,v1.0,豫园股份,industry_index,F52,2026-10-14
-THEME_CONSUMPTION,600704.SH,v1.0,物产中大,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,600737.SH,v1.0,中粮糖业,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,600873.SH,v1.0,梅花生物,industry_index,C14,2026-10-14
-THEME_CONSUMPTION,600998.SH,v1.0,九州通,industry_index,F51,2026-10-14
-THEME_CONSUMPTION,603156.SH,v1.0,养元饮品,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,603233.SH,v1.0,大参林,industry_index,F52,2026-10-14
-THEME_CONSUMPTION,603345.SH,v1.0,安井食品,industry_index,C13,2026-10-14
-THEME_CONSUMPTION,603589.SH,v1.0,口子窖,industry_index,C15,2026-10-14
-THEME_CONSUMPTION,603939.SH,v1.0,益丰药房,industry_index,F52,2026-10-14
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
index 2c3155c..0484907 100644
--- a/scripts/daily_sync.py
+++ b/scripts/daily_sync.py
@@ -1,73 +1,59 @@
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
-
-    codes: list[str] = list(repository.theme_stock_codes()) + list(
-        item.item_code for item in repository.list_watchlist_items("stock")
-    )
-
-    seen: set[str] = set()
-    ordered: list[str] = []
-    for code in codes:
-        if code and code not in seen:
-            seen.add(code)
-            ordered.append(code)
-    return ordered
+    """个股同步范围：严格锁定十五五 14 大核心板块成分股白名单（严禁混入非核心板块自选股或退回全市场）。"""
+    core_codes = list(repository.list_core_theme_stock_codes())
+    if not core_codes:
+        raise RuntimeError(
+            "十五五 14 大核心板块关联股票白名单为空，日终同步已 fail-closed 阻断；请先执行核心板块种子"
+        )
+    return core_codes
 
 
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
@@ -80,60 +66,69 @@ def main() -> None:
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
 
         result["theme_seed"] = seed_themes_from_csv(
             repository,
-            tables_dir=settings.project_root
-            / "archive"
-            / "2026-10-14_pre_v3_rebuild"
-            / "tables",
+            tables_dir=settings.project_root / "config" / "reference",
+        )
+    core_stock_whitelist = set(repository.list_core_theme_stock_codes())
+    if not core_stock_whitelist:
+        raise RuntimeError(
+            "数据库中十五五 14 大核心板块关联股票白名单为空，拒绝执行日更同步以防写回非核心股票"
         )
 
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
@@ -142,8 +137,8 @@ def main() -> None:
             result["calendar_refreshed"] = repository.upsert_trade_calendar(
                 calendar.data
             ).processed
-        except FinanceDataError as exc:
-            result["calendar_refresh_failed"] = exc.message
+        except (DataUnavailable, FinanceDataError) as exc:
+            result["calendar_refresh_failed"] = str(exc)
 
     if args.previous_trade_day:
         previous = repository.last_open_trade_date(target - timedelta(days=1))
@@ -151,7 +146,7 @@ def main() -> None:
             result["skipped"] = True
             result["reason"] = "交易日历中没有上一交易日"
             print(json.dumps(result, ensure_ascii=False, indent=2, default=str))
-            return
+            return 0
         target = previous
         result["trade_date"] = target.isoformat()
         result["previous_trade_day"] = True
@@ -162,155 +157,248 @@ def main() -> None:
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
+
+    try:
+        start = target - timedelta(days=args.days)
 
-    # ---- 1. 大盘指数
-    if not args.no_index:
-        result["index"] = run_sync_market(
-            repository, router, start=start, end=target, settings=settings
-        ).as_dict()
+        # ---- 0.2 刷新证券主数据（仅保留十五五 14 大核心板块白名单关联证券，严禁重新写回非核心股票）
+        try:
+            sec_res = router.query_security_list()
+            core_sec_rows = [
+                sec for sec in (sec_res.data or []) if sec.stock_code in core_stock_whitelist
+            ]
+            result["securities_refreshed"] = repository.upsert_securities(core_sec_rows).processed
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
+            ).as_dict()
 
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
+        # ---- 2. 首次运行补行业分类与指数成分
+        if not args.no_sector and not repository.index_members():
+            result["sector_bootstrap"] = run_sync_industry(
+                repository,
+                router,
+                index_pools=INDEX_POOLS,
+                build_boards=False,
             ).as_dict()
-        elif not args.no_universe:
-            result["stocks"] = run_sync_market_bulk(
+
+        # ---- 3. 个股日线（严格限定在十五五 14 大核心板块白名单内增量 + 检查点 + 重连 + 失败重试）
+        raw_explicit = [c.strip() for c in (args.codes or "").split(",") if c.strip()]
+        explicit_codes = [c for c in raw_explicit if c in core_stock_whitelist]
+        if raw_explicit and not explicit_codes:
+            raise ValueError("传入的 --codes 均不属于十五五 14 大核心板块股票白名单，已阻断同步")
+        target_sync_codes = explicit_codes or sorted(core_s

... [Diff 已截断，原 diff 共 516484 字符；可按模块通过 --repo mcp-server-finance-data 单独导出]
```

### 仓库 `ai-finance-backend` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M .env.example
 M README.md
 M app/api/v1/dashboard.py
 M app/api/v1/mcp_proxy.py
 M app/api/v1/strategy_operations.py
 M app/api/v1/trend_pullback.py
 M app/core/config.py
 M app/main.py
 M app/schemas/config.py
 M app/schemas/decision.py
 D app/services/auction_scheduler.py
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
 M tests/test_auction_job.py
 M tests/test_dashboard.py
 M tests/test_mcp_proxy.py
 M tests/test_risk.py
 M tests/test_strategy_operations.py
 M tests/test_suggestions.py
 M tests/test_trend_pullback.py
```
#### `git diff --stat`
```text
.env.example                          |   3 -
 README.md                             |  13 +-
 app/api/v1/dashboard.py               |  22 +-
 app/api/v1/mcp_proxy.py               |   1 -
 app/api/v1/strategy_operations.py     | 238 +++++----
 app/api/v1/trend_pullback.py          |  67 ++-
 app/core/config.py                    |   7 -
 app/main.py                           |  20 +-
 app/schemas/config.py                 |   2 +-
 app/schemas/decision.py               |   6 +
 app/services/auction_scheduler.py     | 148 -----
 app/services/decision_loader.py       |  61 ++-
 app/services/mcp_client.py            |  37 +-
 app/services/position_service.py      |  69 ++-
 app/services/risk.py                  | 119 ++++-
 app/services/strategy_config.py       |   2 +-
 app/services/strategy_rule_service.py |  26 +-
 app/services/submission.py            |   9 +-
 app/services/suggestions.py           | 979 +++++++++++++++++++++++++++++-----
 app/services/trade_decision.py        |  32 +-
 infra/dev.local.finance-backend.plist |   4 +-
 tests/conftest.py                     |  16 +
 tests/test_auction_job.py             |  21 -
 tests/test_dashboard.py               |  13 +
 tests/test_mcp_proxy.py               |  46 +-
 tests/test_risk.py                    | 104 ++++
 tests/test_strategy_operations.py     | 331 +++++++++++-
 tests/test_suggestions.py             | 785 +++++++++++++++++++++++++++
 tests/test_trend_pullback.py          |  50 +-
 29 files changed, 2697 insertions(+), 534 deletions(-)
```
#### `git diff`
```diff
diff --git a/.env.example b/.env.example
index d6ff935..c39f9cf 100644
--- a/.env.example
+++ b/.env.example
@@ -12,8 +12,5 @@ MCP_REST_TOKEN=replace-with-a-separate-rest-only-secret
 # Backend -> MCP 内部策略配置读取凭证；必须与 MCP 的 BACKEND_STRATEGY_CONFIG_TOKEN 一致
 STRATEGY_CONFIG_INTERNAL_TOKEN=replace-with-a-long-random-secret
 
-# 09:26 集合竞价调度（默认开启；时区固定北京时间）
-AUCTION_JOB_ENABLED=true
-
 # 前端地址（CORS 白名单，逗号分隔）
 CORS_ORIGINS=http://127.0.0.1:5173,http://127.0.0.1:8080
diff --git a/README.md b/README.md
index 011ee45..fa1c180 100644
--- a/README.md
+++ b/README.md
@@ -64,7 +64,7 @@ tail -f /tmp/finance-backend.err                                  # 看日志
 
 - [指标选股扫描服务说明](docs/指标选股扫描服务重构说明.md)：当前 Dashboard 聚合入口、旧扫描 API 退役范围、历史表保留边界和异步 Job 目标。
 
-当前 Front 策略选股工作台只消费 `/api/v1/dashboard`。旧 `/screener/*`、`/indicator-screener/*` API 及对应 MCP Client 调用已从当前 Backend 代码删除；不再支持旧 Phase1/unified 同步扫描。Dashboard 候选上限为 50，不等于全市场扫描任务。
+当前 Front 实盘选股工作台（`/indicator-screener`）统一消费 `/api/v1/trend-pullback/candidates`（透传当前账户的 `strategy_overrides`）与 `/api/v1/dashboard`；新账户/默认策略已切换为 `trend_pullback_restart`（旧账户如仍绑定已下线的 `trend_following`，买入预检 fail-closed 提示切换，不静默修改历史配置）。买入预检 `/api/v1/strategy-operations/preflight` 向 MCP 透传 `execution_date`，按执行日前一交易日收盘价与执行日最新复权因子强制复核正式计划状态（`plan_status == "OFFICIAL"`）、未复权价格尺度（`price_scale == "unadjusted"`）、除权因子一致性、停牌状态、`Decimal("0.01")` 报价单位、A 股主板/双创/ST 涨跌停边界、`S < E < T` 且 ≥ 2R 与按含执行日的市场交易日历的 3 交易日有效期。旧 `/screener/*`、`/indicator-screener/*` 及浏览器代理白名单中的 `screener/trend-pool` 已退役。
 
 历史 `screener_run/screener_candidate` 表及 ORM 映射暂时保留，不在本轮删除或迁移数据；详见 [专项架构文档](https://github.com/lksharing0208/ai-finance-assistant/tree/main/docs/指标选股模块专项审计与正式重构设计)。
 
@@ -79,16 +79,9 @@ tail -f /tmp/finance-backend.err                                  # 看日志
 
 完整契约与部署说明见 [Front → Backend → MCP 统一调用链路](docs/Front-Backend-MCP统一调用链路.md)。
 
-## 09:26 集合竞价调度
+## 集合竞价
 
-业务后端在启动时注册一个轻量调度器：工作日 09:26（Asia/Shanghai）调用
-MCP 的本机接口 `POST /api/auction/sync`。采集、交易日校验、行情新鲜度校验和
-写行情库全部在 MCP 内完成，业务后端不直接访问行情库。
-
-- 容错窗口：09:26-09:30；服务恰好在此窗口重启会补跑一次，晚于窗口不会把盘中价误存为竞价；
-- 多 worker 安全：用文件锁保证只有一个进程执行；
-- 配置：`AUCTION_JOB_ENABLED`（默认开启）、`MCP_INTERNAL_URL`（默认 `http://127.0.0.1:8765`）；
-- 日志：`/tmp/finance-backend.err` 中搜索“09:26 集合竞价”。
+业务后端**不再内置 09:26 定时调度**（已移除）。竞价数据仅可通过手动接口 `POST /api/v1/jobs/auction-snapshot` 触发 MCP 采集。
 
 ## 关注清单建议 → 今日提交
 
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
index 0d7135b..52bd40e 100644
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
@@ -182,50 +160,89 @@ async def _evaluate_buy_preflight(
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
-        levels = matched_item.get("levels") if isinstance(matched_item.get("levels"), dict) else {}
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
+        if matched_item.get("is_suspended") is True:
+            reasons.append("标的在评估日停牌或无有效行情，禁止买入")
+        if active_strategy == "trend_pullback_restart":
+            if matched_item.get("in_core_theme") is not True:
+                reasons.append("标的不属于十五五 14 大核心板块股票池（或缺少板块归属证据），禁止开仓买入")
+            if matched_item.get("fundamental_passed") is not True:
                 reasons.append(
-                    f"提交止损价 {float(planned_stop_price):.3f} 与权威计划止损 {auth_stop:.3f} 不一致"
+                    str(
+                        matched_item.get("fundamental_failure_reason")
+                        or "标的未通过基本面与财务排雷准入（或财务证据缺失），禁止开仓买入"
+                    )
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
+        else:
+            if matched_item.get("in_core_theme") is False:
+                reasons.append("标的不属于十五五核心板块股票池，禁止开仓买入")
+            if matched_item.get("fundamental_passed") is False:
+                reasons.append(
+                    str(
+                        matched_item.get("fundamental_failure_reason")
+                        or "标的未通过基本面与财务排雷准入，禁止开仓买入"
+                    )
+                )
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
+        levels = matched_item.get("levels") if isinstance(matched_item.get("levels"), dict) else {}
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
+                )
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
@@ -428,6 +445,11 @@ async def create_operation(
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
index 5ad7f14..396abf5 100644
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
 
@@ -15,21 +19,70 @@ router = APIRouter(prefix="/trend-pullback", tags=["trend-pullback"])
 
 @router.get("/candidates")
 async def candidates(
-    as_of: date | None = Query(default=None, alias="date"),
-    candidate_limit: int = Query(default=20, ge=1, le=100),
+    date_param: date | None = Query(default=None, alias="date"),
+    as_of_param: date | None = Query(default=None, alias="as_of"),
+    candidate_limit: int = Query(default=50, ge=1, le=200),
+    watching_limit: int = Query(default=300, ge=1, le=1000),
+    theme_id: str | None = Query(default=None),
+    layer: int | None = Query(default=None, ge=1, le=3),
+    state_filter: str | None = Query(default=None),
+    fundamental_filter: str | None = Query(default=None),
+    only_fundamental_passed: bool | None = Query(default=None),
+    keyword: str | None = Query(default=None),
+    sort_by: str | None = Query(default=None),
+    include_watching: bool = Query(default=True),
+    include_funnel: bool = Query(default=True),
+    account_id: int | None = None,
     user: User = Depends(get_current_user),
+    session: Session = Depends(get_session),
 ) -> dict:
-    """返回 MCP V2.0 突破—回踩—再启动状态机候选列表与交易计划证据。"""
+    """返回 MCP 突破—回踩—再启动状态机候选列表、观察态、六关漏斗、覆盖范围与交易计划证据。"""
+    effective_as_of = as_of_param or date_param
     try:
-        return await fetch_trend_pullback_candidates(
-            as_of=as_of,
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
+            as_of=effective_as_of,
             candidate_limit=candidate_limit,
+            watching_limit=watching_limit,
+            strategy_overrides=overrides,
+            theme_id=theme_id,
+            layer=layer,
+            state_filter=state_filter,
+            fundamental_filter=fundamental_filter,
+            only_fundamental_passed=only_fundamental_passed,
+            keyword=keyword,
+            sort_by=sort_by,
+            include_watching=include_watching,
+            include_funnel=include_funnel,
         )
     except McpUnavailable as exc:
         raise HTTPException(
             status_code=503,
             detail={
                 "code": "MCP_UNAVAILABLE",
-                "message": f"无法获取 V2.0 突破-回踩-再启动候选池：{exc}",
+                "message": f"无法获取趋势突破—回踩—再启动选股候选池：{exc}",
             },
         ) from exc
+    return {
+        **payload,
+        "account_id": account.id,
+        "active_strategy_id": active_strategy,
+        "execution_enabled": active_strategy == "trend_pullback_restart",
+    }
diff --git a/app/core/config.py b/app/core/config.py
index 0f13790..302d8fd 100644
--- a/app/core/config.py
+++ b/app/core/config.py
@@ -26,13 +26,6 @@ class Settings(BaseSettings):
 
     cors_origins: str = "http://127.0.0.1:5173,http://127.0.0.1:8080"
 
-    # 09:26 集合竞价：后端只负责调度，采集与写库由 MCP 完成
-    auction_job_enabled: bool = True
-    auction_job_timezone: str = "Asia/Shanghai"
-    auction_job_hour: int = 9
-    auction_job_minute: int = 26
-    auction_job_window_minutes: int = 4
-
     # v3.0 默认风控参数（主板/双创分开），可在持仓计算时覆盖
     default_equity: float = 1_000_000.0
     risk_pct_main: float = 0.012
diff --git a/app/main.py b/app/main.py
index 5cea884..133e7c6 100644
--- a/app/main.py
+++ b/app/main.py
@@ -10,13 +10,14 @@ from contextlib import asynccontextmanager
 
 from fastapi import FastAPI
 from fastapi.middleware.cors import CORSMiddleware
+from sqlalchemy import update
 
 from . import __version__
 from .api.router import api_router
 from .core.bootstrap import ensure_default_workspace
 from .core.config import get_settings
 from .core.db import get_session_factory
-from .services.auction_scheduler import start_auction_scheduler, stop_auction_scheduler
+from .models.screener import ScreenerRun
 
 
 @asynccontextmanager
@@ -28,11 +29,20 @@ async def lifespan(app: FastAPI):
             ensure_default_workspace(session)
     except Exception:  # noqa: BLE001 - 数据库不可用时也要能起服务（健康检查会如实报 degraded）
         pass
-    scheduler_task, scheduler_stop = start_auction_scheduler()
     try:
-        yield
-    finally:
-        await stop_auction_scheduler(scheduler_task, scheduler_stop)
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
+    yield
 
 
 def create_app() -> FastAPI:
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
diff --git a/app/services/auction_scheduler.py b/app/services/auction_scheduler.py
deleted file mode 100644
index 54480b4..0000000
--- a/app/services/auction_scheduler.py
+++ /dev/null
@@ -1,148 +0,0 @@
-"""09:26 集合竞价调度。
-
-调度器只做一件事：在交易日 09:26 触发 MCP 的竞价采集接口。
-采集、校验、写库全部在 MCP 内完成，业务后端不接触行情库。
-"""
-
-from __future__ import annotations
-
-import asyncio
-import fcntl
-import logging
-import tempfile
-from datetime import datetime, timedelta
-from pathlib import Path
-from zoneinfo import ZoneInfo
-
-from ..core.config import get_settings
-from .mcp_client import McpUnavailable, trigger_auction_snapshot
-
-logger = logging.getLogger("uvicorn.error")
-_lock_handle = None
-
-
-def next_run_at(now: datetime, *, hour: int, minute: int) -> datetime:
-    """返回严格晚于 now 的下一个工作日调度时间。"""
-
-    candidate = now.replace(hour=hour, minute=minute, second=0, microsecond=0)
-    while candidate <= now or candidate.weekday() >= 5:
-        candidate = (candidate + timedelta(days=1)).replace(
-            hour=hour, minute=minute, second=0, microsecond=0
-        )
-    return candidate
-
-
-async def _run_once() -> bool:
-    try:
-        payload = await trigger_auction_snapshot()
-    except McpUnavailable as exc:
-        logger.warning("09:26 竞价采集失败：%s", exc)
-        return False
-    except Exception:  # noqa: BLE001 - 调度线程不能因单次异常退出
-        logger.exception("09:26 竞价采集出现未预期异常")
-        return False
-    if payload.get("skipped"):
-        logger.info("09:26 竞价采集跳过：%s", payload.get("reason"))
-        return True
-    logger.info(
-        "09:26 竞价采集完成：%s 条，交易日 %s，数据源 %s",
-        payload.get("inserted"),
-        payload.get("trade_date"),
-        payload.get("source"),
-    )
-    return True
-
-
-async def _sleep_until(stop: asyncio.Event, target: datetime) -> None:
-    delay = max(0.0, (target - datetime.now(target.tzinfo)).total_seconds())
-    try:
-        await asyncio.wait_for(stop.wait(), timeout=delay)
-    except asyncio.TimeoutError:
-        pass
-
-
-async def _loop(stop: asyncio.Event) -> None:
-    settings = get_settings()
-    tz = ZoneInfo(settings.auction_job_timezone)
-    window = timedelta(minutes=settings.auction_job_window_minutes)
-    last_run_date = None
-
-    while not stop.is_set():
-        now = datetime.now(tz)
-        target = now.replace(
-            hour=settings.auction_job_hour,
-            minute=settings.auction_job_minute,
-            second=0,
-            microsecond=0,
-        )
-        window_end = target + window
-
-        if now.weekday() < 5 and target <= now < window_end:
-            if last_run_date != now.date():
-                for attempt in range(2):
-                    if await _run_once():
-                        break
-                    remaining = (window_end - datetime.now(tz)).total_seconds()
-                    if attempt == 1 or remaining <= 5:
-                        break
-                    await asyncio.sleep(min(15.0, remaining - 2))
-                last_run_date = now.date()
-            next_target = next_run_at(
-                now, hour=settings.auction_job_hour, minute=settings.auction_job_minute
-            )
-        elif now.weekday() < 5 and now < target:
-            next_target = target
-        else:
-            next_target = next_run_at(
-                now, hour=settings.auction_job_hour, minute=settings.auction_job_minute
-            )
-        await _sleep_until(stop, next_target)
-
-
-def start_auction_scheduler() -> tuple[asyncio.Task | None, asyncio.Event | None]:
-    """启动调度任务；多 worker 时用文件锁保证只有一个进程执行。"""
-
-    settings = get_settings()
-    if not settings.auction_job_enabled:
-        return None, None
-
-    global _lock_handle
-    lock_path = Path(tempfile.gettempdir()) / "finance-auction-scheduler.lock"
-    handle = lock_path.open("w")
-    try:
-        fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
-    except OSError:
-        handle.close()
-        logger.info("竞价调度器已由其他 worker 启动，本进程跳过")
-        return None, None
-    _lock_handle = handle
-    stop = asyncio.Event()
-    task = asyncio.create_task(_loop(stop), name="auction-scheduler")
-    logger.info(
-        "09:26 集合竞价调度已启动：%s 工作日 %02d:%02d，窗口 %d 分钟",
-        settings.auction_job_timezone,
-        settings.auction_job_hour,
-        settings.auction_job_minute,
-        settings.auction_job_window_minutes,
-    )
-    return task, stop
-
-
-async def stop_auction_scheduler(
-    task: asyncio.Task | None, stop: asyncio.Event | None
-) -> None:
-    if stop is not None:
-        stop.set()
-    if task is not None:
-        try:
-            await asyncio.wait_for(task, timeout=5)
-        except (asyncio.TimeoutError, asyncio.CancelledError):
-            task.cancel()
-
-    global _lock_handle
-    if _lock_handle is not None:
-        try:
-            fcntl.flock(_lock_handle.fileno(), fcntl.LOCK_UN)
-        finally:
-            _lock_handle.close()
-            _lock_handle = None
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
+                "rule

... [Diff 已截断，原 diff 共 168743 字符；可按模块通过 --repo ai-finance-backend 单独导出]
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
 M src/components/ScreenerFunnel.vue
 M src/views/DashboardView.vue
 M src/views/IndicatorScreenerView.vue
 M src/views/SuggestionsView.vue
 D src/views/TrendBoardsView.vue
 D src/views/TrendConditionsView.vue
```
#### `git diff --stat`
```text
README.md                                   |    2 +-
 src/App.vue                                 |    6 +-
 src/api/backend.ts                          |   32 +-
 src/api/types.ts                            |  144 +++-
 src/components/CandidateOperationDialog.vue |  111 ++-
 src/components/PullbackCandidatePool.vue    |   61 +-
 src/components/ScreenerCandidateDetail.vue  |  812 +++++++++++++++-----
 src/components/ScreenerFunnel.vue           |   94 +--
 src/views/DashboardView.vue                 |    3 +-
 src/views/IndicatorScreenerView.vue         | 1069 ++++++++++++++-------------
 src/views/SuggestionsView.vue               |  748 ++++++++++++++++---
 src/views/TrendBoardsView.vue               |  391 ----------
 src/views/TrendConditionsView.vue           |  570 --------------
 13 files changed, 2169 insertions(+), 1874 deletions(-)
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
index 9083f49..42f44b1 100644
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
@@ -573,17 +572,30 @@ export const backendApi = {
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
-  trendPullbackCandidates: (params?: { as_of?: string; candidate_limit?: number }) =>
-    request<TrendPullbackCandidatesResponse>(withQuery('/trend-pullback/candidates', params || {})),
+  trendPullbackCandidates: (params?: {
+    as_of?: string
+    date?: string
+    candidate_limit?: number
+    watching_limit?: number
+    theme_id?: string
+    layer?: number
+    state_filter?: string
+    fundamental_filter?: string
+    only_fundamental_passed?: boolean
+    keyword?: string
+    sort_by?: string
+    include_watching?: boolean
+    include_funnel?: boolean
+  }) =>
+    request<TrendPullbackCandidatesResponse>(
+      withQuery('/trend-pullback/candidates', {
+        ...params,
+        date: params?.date || params?.as_of,
+        as_of: params?.as_of || params?.date,
+      }),
+    ),
   premarket: (params?: { as_of?: string; account_size?: number; risk_pct?: number; candidate_limit?: number }) =>
     request<PremarketResponse>(withQuery('/premarket/overview', params || {})),
   focusOverview: (params?: { top_n?: number; theme_limit?: number; account_size?: number; risk_pct?: number }) =>
diff --git a/src/api/types.ts b/src/api/types.ts
index ee52908..903c2c1 100644
--- a/src/api/types.ts
+++ b/src/api/types.ts
@@ -162,18 +162,135 @@ export interface PremarketResponse extends ApiEnvelope {
   warnings: string[]
 }
 
+export interface UniverseCoverage {
+  expected_universe?: number
+  core_theme_stock_count?: number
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
+export interface CandidateThemeItem {
+  theme_id: string
+  name: string
+  layer?: number
+  layer_label?: string
+  direction?: string | null
+  policy_source?: string | null
+}
+
+export interface CandidateLinkedEtf {
+  etf_code: string
+  etf_name: string
+  theme_id?: string
+  theme_name?: string
+  relation_type?: string
+  relation_label?: string
+  is_primary?: boolean
+  trade_date?: string | null
+  close?: number | null
+  change_pct?: number | null
+  return_5d?: number | null
+  return_20d?: number | null
+  turnover?: number | null
+  ema20?: number | null
+  ema50?: number | null
+  above_ema20?: boolean | null
+  above_ema50?: boolean | null
+  trend_label?: string
+  rs_20d_vs_etf?: number | null
+}
+
+export interface CoreThemeCatalogItem {
+  theme_id: string
+  name: string
+  layer: number
+  layer_label: string
+  direction?: string | null
+  policy_source?: string | null
+  stock_count?: number | null
+  candidate_count?: number
+  primary_etf?: CandidateLinkedEtf | null
+  etfs?: CandidateLinkedEtf[]
+}
+
+export interface ScreenerFunnelStep {
+  key: string
+  step_label?: string
+  label: string
+  requirement: string
+  input_count: number
+  passed_count: number
+  rejected_count: number
+}
+
+export interface FundamentalCheckItem {
+  key: string
+  label: string
+  requirement: string
+  reading: string
+  passed: boolean
+  status_label: string
+}
+
+export interface FundamentalHighlight {
+  key: string
+  label: string
+  reading: string
+}
+
+export interface CandidateFundamental {
+  status: string
+  passed: boolean
+  veto_passed: boolean
+  layer_passed: boolean
+  verdict: string
+  summary: string
+  layer: number
+  layer_label: string
+  report_date: string | null
+  report_period_label: string
+  pub_date: string | null
+  veto_checks: FundamentalCheckItem[]
+  layer_checks: FundamentalCheckItem[]
+  alpha_highlights: FundamentalHighlight[]
+  alpha_count: number
+  failures: string[]
+  missing_reasons: string[]
+  earnings_window_warning?: string | null
+  metrics: Record<string, unknown>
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
+  core_themes?: CoreThemeCatalogItem[]
+  funnel?: ScreenerFunnelStep[]
+  pending_confirmations?: PendingRuleConfirmation[]
   stats: {
     evaluated: number
     eligible: number
+    watching?: number
+    watching_returned?: number
+    fundamental_passed?: number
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
@@ -460,6 +577,18 @@ export interface DashboardCandidate {
   grade: string
   eligible: boolean
   signal: string
+  state?: string
+  state_label?: string
+  plan_status?: string
+  plan_status_label?: string
+  quality_grade?: string
+  quality_grade_label?: string
+  plan_missing_reasons?: string[]
+  price_scale?: string
+  price_scale_anchor_date?: string | null
+  tick_size?: string
+  pending_confirmations?: PendingRuleConfirmation[]
+  event_dates?: Record<string, string | null>
   evidence: Record<string, unknown>
   failures: string[]
   missing: string[]
@@ -483,10 +612,11 @@ export interface DashboardCandidate {
     name: string
     source: string
   }>
-  themes: Array<{
-    theme_id: string
-    name: string
-  }>
+  themes: CandidateThemeItem[]
+  primary_theme?: CandidateThemeItem | null
+  linked_etfs?: CandidateLinkedEtf[]
+  primary_etf?: CandidateLinkedEtf | null
+  fundamental?: CandidateFundamental | null
   concept_source: 'concept' | 'theme_fallback' | 'missing' | string
   concept_note: string | null
   patterns?: KlinePatternEvidence | null
@@ -945,6 +1075,8 @@ export interface IndicatorSnapshotDetail {
   ema20?: number | null
   ema50?: number | null
   ema200?: number | null
+  ema_bull_alignment?: boolean | null
+  ema20_slope_positive?: boolean | null
   weekly_ema20?: number | null
   adx14?: number | null
   adx_delta_3d?: number | null
diff --git a/src/components/CandidateOperationDialog.vue b/src/components/CandidateOperationDialog.vue
index 1914dd8..286550d 100644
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
@@ -76,25 +137,37 @@ function reset(): void {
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
+    error.value = '尚未生成正式交易计划，禁止执行买入。'
+    return
+  }
   if (operationType.value === 'buy' && blockedForNewRisk.value) {
-    error.value = '当前市场门禁为 NO_TRADE，不能新增风险仓位；可记录卖出、止损或移动止损。'
+    error.value = '当前市场交易闸门禁止新增风险仓位；仅可记录卖出、止损或移动止损。'
     return
   }
   if (operationType.value === 'buy' && blockedForStrategy.value) {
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
@@ -180,7 +253,7 @@ watch(
         </header>
 
         <p v-if="blockedForNewRisk" class="gate-warning">
-          当前市场门禁为 NO_TRADE，仅允许记录已有仓位的卖出、止损和移动止损。
+          当前市场交易总闸门处于防守限仓状态，仅允许记录既有持仓的卖出、止损和移动止损。
         </p>
 
         <div class="plan-strip">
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
+                ? `账户买入预检通过 · 最高允许追价上限 ${formatNumber(preflightResult.entry_cap, 2)} 元`
+                : '账户买入预检未通过（安全阻断）'
+            }}
+          </strong>
+          <p v-for="r in preflightResult.reasons" :key="r">{{ r }}</p>
+        </div>
         <p v-if="error" class="error">{{ error }}</p>
 
         <footer>
-          <span>规则 {{ candidate.rule_version }} · 计划 {{ candidate.plan_id?.slice(0, 12) || '—' }}</span>
+          <span>{{ candidate.primary_theme?.name || '十五五核心板块' }} · 正式交易计划复核</span>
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
index 0681ffa..648f732 100644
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
@@ -44,19 +47,27 @@ const operationLabels: Record<string, string> = {
 }
 
 const strategyLabels: Record<string, string> = {
-  trend_following: '趋势跟随策略',
-  trend_pullback_restart: '趋势回踩再启动策略',
+  trend_following: '趋势跟随（已停用）',
+  trend_pullback_restart: '趋势突破—回踩—再启动选股策略',
 }
 
 const signalLabels: Record<string, string> = {
-  BREAKOUT: '突破确认',
-  WAIT: '等待确认',
+  PLATFORM: '平台横盘整理',
+  BREAKOUT: '五组满分突破',
+  PULLBACK: '健康缩量回踩',
+  STOP_FALL: '止跌确认',
+  RESTART: '次日再启动',
+  EXPIRED: '观察期届满',
+  INVALID: '形态结构破位',
+  DATA_MISSING: '数据缺失阻断',
+  EXCLUDED: '未达入池门槛',
+  WAIT: '趋势观察中',
 }
 
 const gradeLabels: Record<string, string> = {
-  A: 'A级',
-  B: 'B级',
-  REJECT: '未通过',
+  A: '甲级',
+  B: '乙级',
+  REJECT: '未达标',
 }
 
 function checkTone(check: IndicatorCheck): string {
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
+          打开实盘选股工作台 →
         </RouterLink>
-        <span class="count"><b>{{ candidates.length }}</b> / 10 只</span>
+        <span class="count"><b>{{ candidates.length }}</b> 可执行 / <b>{{ watching?.length ?? stats?.watching ?? 0 }}</b> 观察</span>
       </div>
     </div>
 
@@ -169,12 +177,12 @@ function gradeLabel(grade: string | undefined): string {
           </div>
 
           <div class="metric-grid num">
-            <span>收盘 <b>{{ formatNumber(item.indicator?.close, 2) }}</b></span>
-            <span>VMA50量比 <b>{{ formatNumber((item.evidence?.volume_ratio50 as number | null | undefined) ?? item.indicator?.volume_ratio50, 2) }}</b></span>
-            <span>额比 <b>{{ formatNumber(item.indicator?.amount_ratio20 ?? (item.evidence?.amount_ratio20 as number | null | undefined), 2) }}</b></span>
-            <span>RSI14 <b>{{ formatNumber(item.indicator?.rsi14, 1) }}</b></span>
-            <span>RS20 <b :class="toneClass(item.indicator?.rs_20d)">{{ formatSigned(item.indicator?.rs_20d, 2) }}</b></span>
-            <span>RR <b>{{ formatNumber(item.reward_risk, 2) }}</b></span>
+            <span>收盘价 <b>{{ formatNumber(item.indicator?.close, 2) }}</b></span>
+            <span>50日量比 <b>{{ formatNumber((item.evidence?.volume_ratio50 as number | null | undefined) ?? item.indicator?.volume_ratio50, 2) }}倍</b></span>
+            <span>20日额比 <b>{{ formatNumber(item.indicator?.amount_ratio20 ?? (item.evidence?.amount_ratio20 as number | null | undefined), 2) }}倍</b></span>
+            <span>14日强弱 <b>{{ formatNumber(item.indicator?.rsi14, 1) }}</b></span>
+            <span>20日超额 <b :class="toneClass(item.indicator?.rs_20d)">{{ formatSigned(item.indicator?.rs_20d, 2) }}</b></span>
+            <span>盈亏比 <b>{{ formatNumber(item.reward_risk, 2) }}倍</b></span>
           </div>
 
           <div v-if="item.evidence?.event_dates" class="ma-line num">
@@ -185,11 +193,11 @@ function gradeLabel(grade: string | undefined): string {
           </div>
 
           <div class="ma-line num">
-            <span>MA5 {{ formatNumber(item.indicator?.ma5, 2) }}</span>
-            <span>MA10 {{ formatNumber(item.indicator?.ma10, 2) }}</span>
-            <span>MA20 {{ formatNumber(item.indicator?.ma20, 2) }}</span>
-            <span>MA30 {{ formatNumber(item.indicator?.ma30, 2) }}</span>
-            <span>MA60 {{ formatNumber(item.indicator?.ma60, 2) }}</span>
+            <span>5日均线 {{ formatNumber(item.indicator?.ma5, 2) }}</span>
+            <span>10日均线 {{ formatNumber(item.indicator?.ma10, 2) }}</span>
+            <span>20日均线 {{ formatNumber(item.indicator?.ma20, 2) }}</span>
+            <span>30日均线 {{ formatNumber(item.indicator?.ma30, 2) }}</span>
+            <span>60日均线 {{ formatNumber(item.indicator?.ma60, 2) }}</span>
           </div>
 
           <div class="plan-grid num">
@@ -199,7 +207,7 @@ function gradeLabel(grade: string | undefined): string {
             <span>移动止损 <b>{{ formatNumber(item.trade_plan?.trailing_stop_price, 2) }}</b></span>
           </div>
           <p class="execution">
-            进场上限 {{ formatNumber(item.trade_plan?.entry_cap, 2) }} · T+1 ·
+            追价上限 {{ formatNumber(item.trade_plan?.entry_cap, 2) }} 元 · 次日交割制度 ·
             计划有效 {{ item.trade_plan?.plan_valid_sessions ?? 3 }} 个交易日
           </p>
 
@@ -229,8 +237,7 @@ function gradeLabel(grade: string | undefined): string {
 
           <footer>
             <span>{{ strategyLabel(item.strategy_id) }}</span>
-            <span>规则 {{ item.rule_version }}</span>
-            <span v-if="item.plan_id">计划 {{ item.plan_id.slice(0, 8) }}</span>
+            <span>{{ item.primary_theme?.name || item.themes?.[0]?.name || '十五五核心板块' }}</span>
           </footer>
         </article>
       </div>
diff --git a/src/components/ScreenerCandidateDetail.vue b/src/components/ScreenerCandidateDetail.vue
index ae6079f..5042ede 100644
--- a/src/components/ScreenerCandidateDetail.vue
+++ b/src/components/ScreenerCandidateDetail.vue
@@ -1,7 +1,12 @@
 <script setup lang="ts">
-import { computed } from 'vue'
+import { computed, ref } from 'vue'
 import { RouterLink } from 'vue-router'
-import type { DashboardCandidate } from '@/api/types'
+import type {
+  CandidateFundamental,
+  CandidateLinkedEtf,
+  CandidateThemeItem,
+  DashboardCandidate,
+} from '@/api/types'
 import type { StrategyOperationPreflightResponse } from '@/api/backend'
 
 const props = defineProps<{
@@ -24,6 +29,9 @@ const emit = defineEmits<{
   watch: []
 }>()
 
+type DetailTab = 'plan' | 'indicators' | 'fundamental' | 'themes'
+const activeTab = ref<DetailTab>('plan')
+
 function num(v: unknown, d = 2): string {
   if (v === null || v === undefined || v === '') return '—'
   const n = typeof v === 'number' ? v : Number(v)
@@ -38,12 +46,49 @@ function pct(v: unknown, d = 1, signed = false): string {
 
 function yi(v: unknown): string {
   const n = typeof v === 'number' ? v : Number(v)
-  return v == null || !Number.isFinite(n) ? '—' : `${(n / 1e8).toFixed(2)} 亿`
+  return v == null || !Number.isFinite(n) ? '—' : `${(n / 1e8).toFixed(2)} 亿元`
+}
+
+const stateChineseMap: Record<string, string> = {
+  RESTART: '次日再启动',
+  STOP_FALL: '止跌确认',
+  PULLBACK: '健康缩量回踩',
+  BREAKOUT: '五组满分突破',
+  PLATFORM: '平台横盘整理',
+  EXPIRED: '观察期届满',
+  INVALID: '形态结构破位',
+  DATA_MISSING: '数据缺失阻断',
+  EXCLUDED: '未达入池门槛',
+  WAIT: '趋势观察中',
 }
 
+const groupStatusChineseMap: Record<string, string> = {
+  PASS: '达标',
+  FAIL: '未达标',
+  MISSING: '数据缺失',
+}
+
+const currentState = computed(() =>
+  String(props.item.state || (props.item.evidence?.state as string | undefined) || props.item.signal || 'WAIT'),
+)
+
+const currentStateLabel = computed(
+  () => props.item.state_label || stateChineseMap[currentState.value] || '趋势观察中',
+)
+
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
@@ -53,30 +98,124 @@ const isExecutable = computed(() => {
   )
 })
 
+const qualityGradeLabel = computed(() => {
+  if (props.item.quality_grade_label) return props.item.quality_grade_label
+  if (props.item.score >= 10 && props.item.fundamental?.passed) return '甲级（主线重仓）'
+  if (props.item.score >= 10) return '乙级（标准配置）'
+  return '丙级（轻仓试错）'
+})
+
+const primaryTheme = computed<CandidateThemeItem | null>(
+  () => props.item.primary_theme ?? props.item.themes?.[0] ?? null,
+)
+
+const allThemes = computed<CandidateThemeItem[]>(() => props.item.themes ?? [])
+
+const linkedEtfs = computed<CandidateLinkedEtf[]>(() => props.item.linked_etfs ?? [])
+const primaryEtf = computed<CandidateLinkedEtf | null>(
+  () => props.item.primary_etf ?? linkedEtfs.value[0] ?? null,
+)
+
+const fundamental = computed<CandidateFundamental | null>(() => props.item.fundamental ?? null)
+const finMetrics = computed<Record<string, unknown>>(() => fundamental.value?.metrics ?? {})
+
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
+const auxiliary = computed(
+  () => (props.item.evidence?.auxiliary as Record<string, unknown> | undefined) || {},
+)
+
 const adxDirectionText = computed(() => {
   const dir = String(props.item.evidence?.adx_direction || '')
   const delta = props.item.evidence?.adx_delta
   const deltaText =
     typeof delta === 'number' && Number.isFinite(delta)
-      ? ` (${delta >= 0 ? '+' : ''}${delta.toFixed(2)})`
+      ? `（3日变化 ${delta >= 0 ? '+' : ''}${delta.toFixed(2)}）`
       : ''
-  if (dir === 'RISING') return `上升${deltaText}`
-  if (dir === 'FALLING') return `下降${deltaText}`
-  if (dir === 'FLAT') return `走平${deltaText}`
-  return '未知'
+  if (dir === 'RISING') return `趋向增强：上升${deltaText}`
+  if (dir === 'NOT_RISING' || dir === 'FALLING' || dir === 'FLAT') return `趋向增强：未上升${deltaText}`
+  return '趋向增强：观察中'
+})
+
+const rsiBreakoutZoneText = computed(() => {
+  const v = auxiliary.value.rsi14_in_breakout_zone
+  return v === true ? '是（处于50–75区间）' : v === false ? '否' : '—'
+})
+
+const rsiPullbackZoneText = computed(() => {
+  const v = auxiliary.value.rsi14_in_pullback_zone
+  return v === true ? '是（处于40–60区间）' : v === false ? '否' : '—'
+})
+
+const obvNewHighText = computed(() => {
+  const v = auxiliary.value.obv_new_high_20d ?? props.item.indicator?.obv_new_high_20d
+  return v === true ? '创20日新高' : v === false ? '未创新高' : '—'
 })
 
-const rsRankText = computed(() => {
-  const rank = props.item.evidence?.stock_rs_rank_60d
-  const total = props.item.evidence?.stock_rs_total
-  if (typeof rank === 'number' && typeof total === 'number' && total > 0) {
-    const p = ((rank / total) * 100).toFixed(1)
-    return `${rank}/${total} (前${p}%)`
+const macdDoubleCrossText = computed(() => {
+  const raw =
+    (auxiliary.value.macd_double_golden_cross_above_zero as Record<string, unknown> | boolean | undefined) ??
+    props.item.indicator?.macd_double_golden_cross_above_zero
+  if (raw === true || (typeof raw === 'object' && raw !== null && raw.detected === true)) {
+    return '已触发零轴上方二次金叉'
   }
-  return '—'
+  return '未触发'
 })
 
-const closeLocationText = computed(() => pct(props.item.evidence?.close_location, 0))
+const closeLocationText = computed(() =>
+  pct(
+    breakoutEvidence.value?.close_position ?? props.item.evidence?.close_location,
+    0,
+  ),
+)
+
+const confirmHighPrice = computed(() => {
+  const v = props.item.evidence?.confirm_high ?? props.item.trade_plan?.entry_price ?? props.item.levels?.buy1
+  return typeof v === 'number' && Number.isFinite(v) ? v : null
+})
+
+const chaseCapPrice = computed(() => {
+  const v =
+    props.item.trade_plan?.entry_cap ??
+    props.item.levels?.chase_cap ??
+    (props.item.evidence?.chase_price_cap as number | undefined)
+  return typeof v === 'number' && Number.isFinite(v) ? v : null
+})
+
+const stopLossPrice = computed(() => {
+  const v =
+    props.item.trade_plan?.initial_stop_price ??
+    props.item.trade_plan?.stop_loss_price ??
+    props.item.levels?.risk
+  return typeof v === 'number' && Number.isFinite(v) ? v : null
+})
+
+const targetProfitPrice = computed(() => {
+  const v = props.item.trade_plan?.take_profit_price ?? props.item.levels?.sell1
+  return typeof v === 'number' && Number.isFinite(v) ? v : null
+})
 
 const failedChecks = computed(() =>
   (props.item.indicator_checks ?? []).filter((c) => c.passed === false),
@@ -87,6 +226,48 @@ const passedChecks = computed(() =>
 const otherChecks = computed(() =>
   (props.item.indicator_checks ?? []).filter((c) => c.passed == null),
 )
+
+function groupStatusText(status: unknown): string {
+  const key = String(status || '')
+  return groupStatusChineseMap[key] || '待核验'
+}
+
+function localizeRuntimeMessage(text: unknown): string {
+  const raw = String(text ?? '').trim()
+  if (!raw) return ''
+  return raw
+    .replace(/\btrend_pullback_restart\b/g, '趋势突破—回踩—再启动选股策略')
+    .replace(/\btrend_following\b/g, '旧版趋势跟随策略')
+    .replace(/\bMISSING_CONFIRMED_RULE\b/g, '待回踩再启动确认')
+    .replace(/\bDATA_MISSING\b/g, '数据缺失安全阻断')
+    .replace(/\bNOT_ELIGIBLE\b/g, '未达正式计划条件')
+    .replace(/\bOFFICIAL\b/g, '正式交易计划')
+    .replace(/\bRESTART\b/g, '次日再启动')
+    .replace(/\bSTOP_FALL\b/g, '止跌确认')
+    .replace(/\bPULLBACK\b/g, '健康缩量回踩')
+    .replace(/\bBREAKOUT\b/g, '五组满分突破')
+    .replace(/\bPLATFORM\b/g, '平台横盘整理')
+    .replace(/\bEXPIRED\b/g, '观察期届满')
+    .replace(/\bINVALID\b/g, '形态结构破位')
+    .replace(/\(PASS\)/g, '（达标）')
+    .replace(/\(FAIL\)/g, '（未达标）')
+    .replace(/\(MISSING\)/g, '（数据缺失）')
+    .replace(/\bPASS\b/g, '达标')
+    .replace(/\bFAIL\b/g, '未达标')
+    .replace(/\bMISSING\b/g, '数据缺失')
+    .replace(/\bNO_TRADE\b/g, '禁止新开仓')
+    .replace(/\bV2\.[0-9]+\b/gi, '')
+    .replace(/\bv1\.[0-9]+\b/gi, '')
+    .replace(/tf-[0-9a-f]{8,16}/gi, '当前生效基线')
+}
+
+const localizedFailures = computed(() =>
+  (props.item.failures ?? []).map(localizeRuntimeMessage).filter(Boolean),
+)
+
+const localizedMissing = computed(() =>
+  (props.item.missing ?? []).map(localizeRuntimeMessage).filter(Boolean),
+)
 </script>
 
 <template>
@@ -96,50 +277,77 @@ const otherChecks = computed(() =>
         <div class="title-row">
           <h3>{{ item.stock_name || item.stock_code }}</h3>
           <code>{{ item.stock_code }}</code>
+          <span class="tag theme" v-if="primaryTheme">
+            {{ primaryTheme.name }} · {{ primaryTheme.layer_label || '战略支柱' }}
+          </span>
+          <span class="tag grade">{{ qualityGradeLabel }}</span>
           <span v-if="isHolding" class="tag hold">
             已持仓 · {{ holdingActionLabel || '持有中' }}
           </span>
           <span v-if="watched" class="tag watch">已关注</span>
         </div>
         <p>
-          {{ item.industry?.name || '行业未分类' }} · 交易日 {{ item.trade_date }} · 评分
-          <strong>{{ item.score }}/10</strong>（{{ item.grade }}级） · 规则
-          <code>{{ item.rule_version }}</code>
+          {{ item.industry?.name || '十五五核心产业' }} · 评估交易日 {{ item.trade_date }} · 五组技术评分
+          <strong>{{ item.score }} / 10 分</strong> · 当前阶段：<strong>{{ currentStateLabel }}</strong>
         </p>
       </div>
       <button class="x" type="button" aria-label="关闭详情" @click="emit('close')">✕</button>
     </header>
 
+    <!-- 股票核心行情与估值速览栏 -->
+    <div class="stock-overview-strip">
+      <div>
+        <span>最新收盘价</span>
+        <b>{{ num(item.evidence?.unadjusted_close ?? item.indicator?.close, 2) }} 元</b>
+      </div>
+      <div>
+        <span>20日均成交额</span>
+        <b>{{ yi(currentDayReview?.avg_amount_20d ?? item.evidence?.average_amount20) }}</b>
+      </div>
+      <div>
+        <span>关联板块基金</span>
+        <b>{{ primaryEtf ? `${primaryEtf.etf_name} (${pct(primaryEtf.change_pct, 2, true)})` : '—' }}</b>
+      </div>
+      <div>
+        <span>基本面准入</span>
+        <b :class="fundamental?.passed ? 'up' : 'down'">
+          {{ fundamental?.verdict || '待核验' }}
+        </b>
+      </div>
+    </div>
+
     <div class="verdict" :class="isExecutable ? 'ok' : item.eligible ? 'warn' : 'off'">
       <strong>
         {{
           isExecutable
-            ? '突破确认 · 允许进入账户买入预检与复核'
-            : isHolding && item.eligible
-              ? '已持仓标的 · 请按持仓阶段规则管理止损/止盈'
-              : item.eligible
-                ? '策略研究通过 · 受市场总闸门或非正式快照限制（NO_TRADE）'
-                : item.missing.length
-                  ? '关键数据缺失（Fail-Closed 阻断）'
-                  : '观察等待 · 尚未形成有效突破触发'
+            ? '次日再启动确认 · 允许进入账户买入预检与复核'
+            : currentState === 'STOP_FALL'
+              ? '止跌确认完成 · 请按次日盘前作战计划盯盘突破'
+              : isHolding && item.eligible
+                ? '已持仓标的 · 请按持仓阶段规则管理止损与止盈'
+                : item.eligible
+                  ? '选股标准达标 · 当前受市场交易总闸门限制（禁止新增开仓）'
+                  : item.missing.length
+                    ? '关键数据缺失（安全阻断）'
+                    : `${currentStateLabel} · 尚未触发次日再启动买点`
         }}
       </strong>
-      <small v-if="!isOfficial">当前为预览/非正式快照，禁止作为新开仓依据</small>
-      <small v-else-if="!canOpen">交易总闸门当前禁止新开仓，仅管理既有持仓</small>
-      <small v-else-if="item.plan_id">计划ID：{{ item.plan_id.slice(0, 16) }}</small>
+      <small v-if="!isOfficial">当前为预览快照，禁止作为新开仓依据</small>
+      <small v-else-if="!canOpen">市场交易总闸门当前禁止新开仓，仅管理既有持仓</small>
+      <small v-else>所有指标与基本面均基于收盘确定性数据计算，不自动下单</small>
     </div>
 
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
+        {{ isOfficialPlan ? '录入实盘或模拟操作' : '未生成正式计划 · 禁买' }}
       </button>
       <button
         class="btn"
@@ -158,7 +366,7 @@ const otherChecks = computed(() =>
     </div>
 
     <div v-if="preflightError" class="alert block">
-      <strong>账户预检服务失败</strong>
+      <strong>账户预检服务提示</strong>
       <p>{{ preflightError }}</p>
     </div>
     <div
@@ -169,166 +377,417 @@ const otherChecks = computed(() =>
       <strong>
         {{
           preflight.executable
-            ? '账户级买入预检通过（服务端市场闸门与组合风险已复核）'
-            : '账户级买入预检阻断（Fail-Closed）'
+            ? '账户级买入预检通过（按 1

... [Diff 已截断，原 diff 共 210036 字符；可按模块通过 --repo ai-finance-frontend 单独导出]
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
?? "docs/\346\214\207\346\240\207\351\200\211\350\202\241\345\237\272\347\272\277\346\242\263\347\220\206\344\270\216\345\256\236\347\233\230\346\274\224\350\277\233\350\256\241\345\210\222-V2.2-V3.0.md"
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
