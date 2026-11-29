# R7 复审缺陷全量收口与重建主键清单报告（交 GPT 做 R8 独立复审）

- **任务标识**：`TASK-20260417-SCREENER-V22-V30-EVOLUTION`
- **日期**：2026-11-29
- **执行引擎**：Engine G（Gemini，唯一代码写者）
- **下一阶段引擎**：Engine C（GPT，R8 独立盲审）
- **统一状态（与 state.json 完全一致）**：`task_status: WAITING_APPROVAL`、`stage_status: PASS`、`requires_human: true`（代码 R7-01 至 R7-10 收口验证通过；**本地目标 PostgreSQL 保持严格只读，受控重建继续冻结**，待 GPT R8 独立复审通过且数据责任人确认主键清单与目标日估值来源后方可执行受控重建）
- **四仓基线 HEAD**：MCP `092c095`、Backend `2b31727`、Front `adadfc1`、specs `78aa64d`（未执行自动提交、构建或部署）

---

## 一、R7-01 至 R7-10 逐项修复与验证矩阵

| 项 | 级别 | 根因与修复要点（源码路径相对于 `mcp-server-finance-data/`） | 验证用例与结果 |
| --- | --- | --- | --- |
| **R7-01** | P0 | `jobs/sync_financials_pit.py` 新增 `GoodwillRecord(tuple)` 显式区分 `VALUE` / `MISSING` / `CONFLICT` 并保留每只股全历史版本；`fetch_goodwill_akshare` 同日出现多条明显冲突值（如 0% vs 45%）标记 `CONFLICT`；`_compute_goodwill_ratio_verified` 见 `gw_status == "CONFLICT"` 无条件返回 `None`，严禁用同日 F10 低值补证消解冲突。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_01_goodwill_same_day_conflict_never_dissolved_by_f10_low_value`（原始 DataFrame 双序 `[0%, 45%]` 与 `[45%, 0%]` + 同日 F10=0%，单独断言 `goodwill_impairment_veto=False` 且 `solvency_liquidity_veto=True`） **PASS** |
| **R7-02** | P0 | `jobs/sync_financials_pit.py` `_fetch_f10_single_stock` 保留 `f10_z_versions` / `f10_fy_z_versions` / `f10_l_cur_versions` / `f10_l_fy_versions` / `f10_l_yoy_versions` 全量历史列表；新增 `_slice_f10_as_of(f10_full, cutoff_d=..., is_annual=...)` 在每个重放截止日独立选取资产负债、年报审计意见及研发各期原始值重算 TTM 与有效公告日。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_02_historical_replay_isolates_audit_opinion_and_rd_expense`（真实 F10 解析与双版主表同夹具联合运行；10-28 断言“保留意见”否决 `audit_opinion_veto` 且研发=50.0，11-10 断言“标准无保留意见”通过且研发=80.0） **PASS** |
| **R7-03** | P1 | `jobs/sync_financials_pit.py` `_compute_cash_to_short_debt_verified` 接入生效偿债门槛 `min_cash_short_threshold`（默认 0.50）：同日 F10 与数据中心现金存在差异时，若两份证据分别落于门槛两侧（如 0.501 vs 0.499）或差异超 1%（非显式 0.0）一律 fail-closed 返回 `None`；仅同侧 <=1% 舍入误差取保守较小值。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_03_same_day_cash_diff_straddling_solvency_threshold_blocks`（覆盖 5010 万 vs 4990 万跨门槛阻断、6020 万 vs 6000 万同侧通过，独立断言 `solvency_liquidity_veto`） **PASS** |
| **R7-04** | P1 | `jobs/sync_financials_pit.py` 主循环以全部实际依赖组件（当期/比较期资产负债表、利润表、现金流、CPD、F10 各期版本及商誉历史版本）的可核验披露日作为版本事件集合，逐事件以 `cutoff_d = ver_date` 组装落库，彻底消除单组件修订导致的修订前历史断档。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_04_cashflow_comparative_and_goodwill_only_revisions_replay`（单版主表 + 仅现金流与商誉修订，10-28 查回旧版现金流与 5% 商誉，11-10 查回新版现金流与 42% 商誉） **PASS** |
| **R7-05** | P1 | `domain/models.py` 增加 `valuation_verified` 与 `legacy_inline_valuation`；`repository.py` `query_latest_financial_pit(require_verified_valuation=True)` 仅消费带日期的 `external_metric_daily`（`pit_val:<code>`）显式字段，绝不把存量行内 PE 混入部分字段快照或放行正式评估（存量值仅留存于 `legacy_inline_valuation` 供稽核）；`scripts/sync_financials_pit.py` 文件导入自动剥离无 `valuation_as_of` 的行内估值。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_05_unverified_legacy_inline_and_partial_snapshot_valuation_hygiene`（覆盖存量行内 PE 阻断、仅含 PB 快照不混入旧 PE、文件导入剥离无日期 PE 与带 `valuation_as_of` 合法入库） **PASS** |
| **R7-06** | P1 | `jobs/sync_financials_pit.py` `fetch_push2_valuations` 增采 `f2,f124,f297` 并解析逐股可核验报价交易日 `_parse_push2_quote_date` 与停牌状态；`run_sync_financials_pit_eastmoney` 支持冻结时钟 `today_fn`，开启 `--attach-live-valuation` 时拒绝历史日、周末及非开市日，逐股要求 `quote_trade_date == ref_date` 且非停牌，异常股计入 `valuation_skipped_codes`。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_06_live_valuation_rejects_weekend_suspended_stale_quote_and_historical`（覆盖周末 2026-11-29 拒写、历史日拒写、工作日停牌股与昨日过期报价跳过登记） **PASS** |
| **R7-07** | P1 | `jobs/sync_financials_pit.py` `_resolve_active_veto_cfg` 移除静默降级 `({}, "default")`，规则加载异常或缺少 `fundamental_baseline.veto_gate` 时直接抛 `RuntimeError("ACTIVE_VETO_RULE_UNAVAILABLE: ...")`，拒绝有损去重与发布（两表零写入）。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_07_rule_load_failure_aborts_lossy_dedup_and_recovers`（注入规则加载异常验证抛错且两表零写入） **PASS** |
| **R7-08** | P1 | `application/market_data/market_tools.py` `get_trend_pullback_candidates` 在存在冻结 `fundamental_snapshot` 时同时核验当前 `fin_by_code.get(code).partial_coverage_gap`：若同日后续部分发布已标缺口，立即重算基本面使冻结通过失效并撤销 `eligible`/交易计划，同时保留 `superseded_frozen_snapshot` 供追溯；完整发布解除缺口后自动恢复。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_08_partial_publish_invalidates_already_frozen_same_day_candidate`（“先评分冻结通过 → 再部分发布不重算 → 立即读候选与预检均失效 → 完整覆盖恢复”） **PASS** |
| **R7-09** | P1 | `repository.py` `upsert_financial_pit_batch` 支持同事务原子写入 `audit_record` 至 `sync_job_run`；`scripts/sync_financials_pit.py` 由 `(evidence_ref, content_sha256)` 派生确定性幂等 `audit_run_id`，按实际入库/拒收情况准确分类 `SUCCESS` / `PARTIAL_PROTECTED` / `SKIPPED_PROTECTED` / `PARTIAL` / `REJECTED` 与 `readiness_passed`；README 明确登记表独立维护控制边界。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_09_atomic_file_import_audit_rollback_and_status_accuracy`（注入审计写失败验证财报与审计整批回滚、重试幂等单条确定性审计、含拒收行报 `PARTIAL` 且 `readiness_passed=False`） **PASS** |
| **R7-10** | P1 | `repository.py` `query_latest_financial_pit` 在同报告期截至 `as_of` 已披露记录间引入一致权威来源优先排序（`CASE WHEN lower(data_source)='eastmoney_datacenter' THEN 0 ELSE 1 END, pub_date DESC`），使“自动先提交”与“文件先提交”在任意查询日读回完全一致；同时通过伪 PG 会话实测生产 `upsert_financial_pit_batch` 发出的 `pg_advisory_xact_lock` 与 `ON CONFLICT DO UPDATE WHERE` SQL。 | `tests/unit/test_sync_financials_pit_r7.py::test_r7_10_consistent_source_priority_both_commit_orders_and_pg_lock_sql`（双连接控制两种提交顺序在 10-26/11-01 断言财报与预告一致，并实测生产 PG 锁与守卫 SQL） **PASS** |
| **R6-10 补齐** | P2 | `application/securities/stock_profile.py::board_label` 改为直接复用 `universe.py::is_star_board` / `is_chinext_board`，与 README 表述完全一致。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_10_unified_302_689_master_sync_universe_limits_regime` **PASS** |

---

## 二、隔离验证回执与边界说明

执行命令：
```bash
cd ai-finance-investment-assistant/mcp-server-finance-data && .venv/bin/pytest \
  tests/unit/test_sync_financials_pit_r7.py \
  tests/unit/test_sync_financials_pit_r6.py \
  tests/unit/test_sync_financials_pit_r3.py \
  tests/test_screener_v2_baseline.py \
  tests/unit/test_core_theme_etf_fundamental_v22.py \
  tests/unit/test_universe_and_screener.py -v
```
结果：**`48 passed in 33.87s`**，退出码 **`0`**（R7 专项 10 + R6 专项 10 + 原 PIT 专项 11 + 选股基线 9 + 核心主题/基本面 3 + 证券池及筛选 5 = 48 条全绿）。

- **未执行与环境边界声明**：
  1. **目标 PostgreSQL 严格只读**：未对本地目标 PostgreSQL 执行任何写入、DDL、清表、临时 schema 创建或数据重建；因此 R7-10 的双连接并发测试运行于隔离 SQLite 文件库，PostgreSQL 路径验证通过生产代码拦截 PG 方言编译 SQL 完成（未在真实 PG 实例执行双连接写竞争；若数据责任人提供独立测试 PG 实例，可即时补跑真 PG 双连接验证）。
  2. **历史目标日（2026-11-27）估值来源说明**：当前本地库 `stock_financial_pit` 的 430 行仅含行内未核验 `pe_ttm`，无 `external_metric_daily`（`pit_val:<code>`）历史估值快照；且 `2026-11-27` 已成为历史日，`--attach-live-valuation` 按 R7-06 红线已禁止向历史日写入今日实时报价。**拟受控重建方案明确两条路径供数据责任人选择**：
     - **路径 A（推荐，面向最新交易日实盘重建）**：在下一个开市交易日（`as_of == 当日`）执行 `--sync-eastmoney --as-of YYYY-MM-DD --attach-live-valuation` 获取逐股带 `f297/f124` 交易日证明的当日估值与 430 股 PIT 财报/预告，并重跑当日 `run_strategy_daily`；
     - **路径 B（若须回溯重建 2026-11-27 历史日）**：须先由数据责任人通过带独立登记表/签名的 `--from-file` 提供明确标注 `valuation_as_of="2026-11-27"` 与来源的历史估值清单（或接受 2026-11-27 缺失历史估值、按第一层门禁 fail-closed 阻断，绝不用今日实时报价冒充 2026-11-27 估值）。
  3. 未执行真实东财联网拉数、未执行 Backend/Front 构建、Git 提交、CI 或部署。

---

## 三、拟受控重建三表主键清单与候选跟踪核验（`SET TRANSACTION READ ONLY`）

完整主键清单已导出并冻结至：
- **清单文件**：`.agents/handoff-packs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/rebuild-pk-manifest-r7.json`
- **SHA-256**：`a612858709b6eb224dca21580097c6cacf539efdac10c1ad5a24f5a9ce4c1f96`

| 表名 | 拟清理/覆盖范围与主键字段 | 实测行数 | 说明 |
| --- | --- | ---: | --- |
| `stock_financial_pit` | `(stock_code, report_date, pub_date, data_source)` 全量清单见 JSON | 430 | 430 只核心股、`report_date='2026-09-30'`、`data_source='eastmoney_datacenter'`；多版本重放后重建验收将同时报告**证券覆盖数（430）与版本总行数** |
| `stock_earnings_forecast_pit` | `(stock_code, report_date, announce_date, forecast_type, data_source, kind)` 全量清单见 JSON | 216 | 快报 15 行（`summary LIKE '业绩快报%'`）+ 预告 201 行 |
| `strategy_score_daily` | `(stock_code, trade_date='2026-11-27', rule_version='tf-6e3c3cdbb681')` 全量清单见 JSON | 429 | 缺 `302132.SZ`，120 只基本面通过、0 只 `eligible` |
| `strategy_candidate_forward` | **不纳入重建清理**（已只读核验归属） | 1 | 唯一 1 行为 `003816.SZ`（中国广核），`signal_date=2026-10-29`、`strategy_id='trend_following'`、`rule_version='tf-7882d5eb5415'`、`exit_date=2026-11-03`，与 `2026-11-27` `trend_pullback_restart` PIT 批次无关 |

---

## 四、最新源码、测试与文档 SHA-256 指纹（相对于 `mcp-server-finance-data/`）

| 文件 | SHA-256 |
| --- | --- |
| `src/mcp_server_finance_data/jobs/sync_financials_pit.py` | `144dae8120d2d1bdffa498b4ea64f535c5d5bf958a8aa04c78cf95f0e2429eef` |
| `scripts/sync_financials_pit.py` | `264a2837e6578a7ec05b65ec022a76531986e0de11c7913cf60eeec7f4e40d24` |
| `src/mcp_server_finance_data/infrastructure/db/repository.py` | `c0acf5c2582cab907a916de6b3c909bcdf5b883003fef71b3a489483f3f2d92c` |
| `src/mcp_server_finance_data/domain/models.py` | `caeefff3e72bbafd0e9531d5d1be47305eb8765001cac0c5ef817045bc31f1de` |
| `src/mcp_server_finance_data/application/screening/fundamental_engine.py` | `0d6cb9046e8935aa3707b7cd54044e6d43f7a667949b05711a07d30471858288` |
| `src/mcp_server_finance_data/application/screening/evidence.py` | `a9c6acb1ee80e23cac1d9a2270271312afc1a6dca1ccb0b440b1c7d4ced488b7` |
| `src/mcp_server_finance_data/application/securities/universe.py` | `60bf4763853f6d825b2ab09a8600928cc01af6fa58578356d47d4ce60571730f` |
| `src/mcp_server_finance_data/application/securities/stock_profile.py` | `5afb33b3c044b8b74bb8dff8a42e7015be7fb562763b28386c2fa8c02628151d` |
| `src/mcp_server_finance_data/application/market_data/limits.py` | `957a90b83428bba1434cb60989c6bb16f9b47fb485673bbf6cc5d6f2aff4a484` |
| `src/mcp_server_finance_data/application/market_data/market_tools.py` | `d0eec4aa88ee7813f0490e96595da5fe707946a230d8f35012253e332ed7ff9c` |
| `src/mcp_server_finance_data/application/market_regime/market_regime.py` | `bed702a649b291bfbade5dc35a38b61bfc349da15bfa7902b921d95429b63e18` |
| `tests/unit/test_sync_financials_pit_r3.py` | `9efffa4c5512625c643b237205af6842daa432d44e33716684faf7c85da99591` |
| `tests/unit/test_sync_financials_pit_r6.py` | `b58a95a7fbd0da66a5580b54771f381f7e3e461a94d5f1fe113be5f369da7c62` |
| `tests/unit/test_sync_financials_pit_r7.py` | `29864e9355baf4bb7bd25aa6472c0f36bcfb60586f7e0642330b391575d22b00` |
| `tests/unit/test_core_theme_etf_fundamental_v22.py` | `a6c1a51c62d92cc5d68cb9f183ce9c033b36f7e477e6ff8cf2bd7a2dbbc1c241` |
| `README.md` | `17398de342064cd77c54bd910dacacaaf09fa6d7615e83f1f435e87877d31391` |
