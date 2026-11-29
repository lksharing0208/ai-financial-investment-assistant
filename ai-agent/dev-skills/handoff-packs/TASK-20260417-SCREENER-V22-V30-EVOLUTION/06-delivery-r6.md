# R6 复审缺陷全量收口与逐股只读核验报告（交 GPT 做 R7 独立复审）

- **任务标识**：`TASK-20260417-SCREENER-V22-V30-EVOLUTION`
- **日期**：2026-11-29
- **执行引擎**：Engine G（Gemini，唯一代码写者）
- **下一阶段引擎**：Engine C（GPT，R7 独立盲审）
- **任务状态**：`task_status: WAITING_APPROVAL`、`stage_status: PASS`（代码收口已完成并验证；**本地目标库保持只读、数据重建继续暂停**，待 GPT R7 独立复审通过且数据责任人确认拟重建范围后方可执行受控重建）
- **四仓基线 HEAD**：MCP `092c095`、Backend `2b31727`、Front `adadfc1`、specs `78aa64d`（均未执行自动提交、构建或部署）

---

## 一、R6-01 至 R6-10 逐项修复与验证矩阵

| 项 | 级别 | 根因与修复要点（源码路径相对于 `mcp-server-finance-data/`） | 验证用例与结果 |
| --- | --- | --- | --- |
| **R6-01** | P0 | `jobs/sync_financials_pit.py` 新增 `_compute_cash_to_short_debt_verified`：分子分母强制来自同一可验证披露版本（要求 F10 存在可核验公告日 `f10_z_notice` 且 `>= b_notice`）；较旧 F10 不得放行较新资产负债表、F10 缺现金绝不拿数据中心现金拼算、同日显著低现金冲突置 `None`、显式 `0.0` 保留 `0.0`、缺任一短债分项返回 `None`。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_01_solvency_veto_independent_blocking`（覆盖新旧互换、明确零、缺现金、同日冲突、缺短债项、同版一致 6 条路径，商誉置 0 单独断言入库比率与 `solvency_liquidity_veto`） **PASS** |
| **R6-02** | P0 | `jobs/sync_financials_pit.py` 修改 `fetch_goodwill_akshare` 返回 `dict[str, tuple[float \| None, date]]`：不再跳过缺比率行，先按公告日识别最新披露并保留 `(None, notice_d)`；新增 `_compute_goodwill_ratio_verified` 先取 `{b_notice, f10_z_notice, gw_notice_date}` 最新日，仅从该日来源求归母口径比例，新版缺比率且无同版 F10 补证时返回 `None` 触发排雷，绝不沿用旧零。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_02_goodwill_veto_independent_blocking`（原始多版本 DataFrame 双序 `[Nov5(None), Oct25(0)]` 与反序；分别验证缺补证阻断、同版 F10 补证通过，偿债置通过单独断言 `goodwill_impairment_veto`） **PASS** |
| **R6-03** | P1 | `jobs/sync_financials_pit.py` 新增 `_effective_disclosure_date`（同存 `NOTICE_DATE`/`UPDATE_DATE` 取 `max`，均缺返回 `None`）与 `_select_f10_rows_as_of`（先按可核验可见日 `<= as_of` 过滤再按日期升序选版，缺日期一律拒采，后行未来修订不遮盖已可见旧版）；`fetch_datacenter_report` 保留 `_versions` 多版本列表，主同步循环逐披露版本组装落库并记录 `single_version_only_count`。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_03_f10_undated_rejected_and_historical_pre_revision_replay`（验证 F10 缺日期审计/研发拒采、末尾未来修订不遮盖旧版；空库按 11-10 导入双版后，10-28 查回原披露 10-25 版、11-10 查回修订 11-05 版） **PASS** |
| **R6-04** | P1 | 估值与财报行解耦（零 DDL）：`jobs/sync_financials_pit.py` 财报行不再直接写 `pe_ttm/pb_mrq/ps_ttm/total_mv/circ_mv`，`--attach-live-valuation` 仅限 `as_of == 今日` 并将报价来源与估值指标按 `(pit_val:<code>, trade_date=valuation_as_of)` 同事务原子写入 `external_metric_daily`；`repository.py` `query_latest_financial_pit` 按 `trade_date <= as_of` 匹配并填充 `valuation_as_of`/`valuation_source`（`domain/models.py`）。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_04_valuation_as_of_isolation_and_rerun_recovery`（两交易日 PE=20/35 互不串染、11-01 旧日不可见未来报价、默认无估值重跑不抹除目标日估值、干净库缺正 PE 触发第一层阻断） **PASS** |
| **R6-05** | P1 | `jobs/sync_financials_pit.py` 新增 `_resolve_active_veto_cfg`，复用与 `strategy_daily` 相同的 `RuleSet(PROJECT_ROOT/"config"/"rules", repository=repository)` + `rule_for_strategy(..., "trend_pullback_restart")` 读取正式生效 `fundamental_baseline.veto_gate`，传入 `deduplicate_forecasts` 与部分发布过滤并在回执记录 `veto_rule_version`。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_05_production_sync_uses_active_rule_veto_cfg_both_orders`（DB 写入自定义阈值 60%/35%，由正式同步入口跑双序，仓储读回送真实 `evaluate_fundamental_baseline` 断言保留“预减”并触发 `earnings_forecast_veto` 阻断） **PASS** |
| **R6-06** | P1 | `jobs/sync_financials_pit.py` `_iter_datacenter_pages` 改用完整业务字段规范化键，同时检测页内重复（`len(page_key_set) != len(row_keys)`）、跨页重叠与总唯一条数（`len(seen_row_keys) != expected_count`），异常直接抛错使两表均不发布。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_06_in_page_duplicate_and_distinct_same_day_and_empty`（覆盖页内重复 `[A,A]+[B,C]` 声明 4 行拒发、同股同日合法不同公告放行、末页缺行拒发、合法空集返回 `[]`） **PASS** |
| **R6-07** | P1 | `repository.py` `upsert_financial_pit_batch` 在同事务向 `external_metric_daily` 写入部分发布缺口标记 `(pit_gap:<code>, trade_date=as_of, value=1.0)`（完整覆盖时写 `0.0` 解除）；`query_latest_financial_pit` 附加 `partial_coverage_gap`；`fundamental_engine.py` 识别后阻断旧财报与旧正向预告准入（`passed=False, status=MISSING`）同时保留负面预告 `VETOED`。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_07_partial_publish_blocks_stale_positive_in_daily_score_and_precheck`（预置旧有效财报+乐观“预增”后再部分发布，端到端验证 `run_strategy_daily` 与 `get_order_preflight` 均阻断，且叠加“首亏”仍保持 `VETOED`） **PASS** |
| **R6-08** | P1 | `scripts/sync_financials_pit.py` 新增 `_verify_independent_manifest_attestation` 与 `compute_manifest_signature`：拒绝仅凭自声明摘要的清单，强制通过独立凭据登记表（`--evidence-registry` / `PIT_EVIDENCE_REGISTRY_PATH`）或独立密钥 HMAC-SHA256 签名（`PIT_MANIFEST_SIGNING_KEY`）绑定凭据、版本、时间、允许来源与正文摘要；通过后在 `sync_job_run` 持久化导入审计轨迹。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_08_independent_manifest_registry_and_hmac_verification`（覆盖无独立核验拒收、摘要对但凭据不存在拒收、挪用他人公告凭据拒收、合法登记表入库+`sync_job_run` 留痕、HMAC 签名通过） **PASS** |
| **R6-09** | P1 | `repository.py` `_upsert` 新增 `protected_sources` 参数，生成 SQL 级 `ON CONFLICT (...) DO UPDATE SET ... WHERE lower(data_source) NOT IN (...)` 并按 `rowcount` 统计真实写入数；`upsert_financial_pit_batch` 在 PostgreSQL 对所有写者按排序顺序获取 `pg_advisory_xact_lock(hashtext(...))` 协调同报告期/同键归属，在 SQLite 立即升级写锁并支持 `OperationalError` 重试。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_09_concurrent_two_connection_write_protection`（隔离 SQLite 文件双连接线程并发竞争首插与已有记录覆写保护，另编译验证 PostgreSQL `ON CONFLICT DO UPDATE WHERE lower(data_source) NOT IN` SQL） **PASS** |
| **R6-10** | P1 | `application/securities/universe.py` 导出统一 `is_stock_code` / `is_chinext_board`（300/301/302） / `is_star_board`（688/689） / `is_growth_board`；`application/screening/evidence.py`（主数据导入）、`application/market_regime/market_regime.py`（自动选基准）、`application/market_data/limits.py`（涨跌停）、`application/securities/stock_profile.py`（板块标签）全部收敛复用。 | `tests/unit/test_sync_financials_pit_r6.py::test_r6_10_unified_302_689_master_sync_universe_limits_regime`（覆盖主数据 `_is_a_share`、默认 `build_universe` 扫描、ST/退市/指数保留剔除、20% 涨跌停、板块标签与 302→创业板指/689→科创50 自动选基准） **PASS** |

---

## 二、回归测试实测回执

执行命令：
```bash
cd ai-finance-investment-assistant/mcp-server-finance-data && .venv/bin/pytest \
  tests/unit/test_sync_financials_pit_r6.py \
  tests/unit/test_sync_financials_pit_r3.py \
  tests/test_screener_v2_baseline.py \
  tests/unit/test_core_theme_etf_fundamental_v22.py \
  tests/unit/test_universe_and_screener.py -v
```
结果：**`38 passed in 23.79s`**，退出码 **`0`**（原有 28 条 + 新增 R6 10 条全绿）。

- **未执行项声明**：未执行真实东财联网拉数、未执行任何目标 PostgreSQL 写操作或 DDL、未执行全量日评分重算、未执行 Backend/Front 构建、Git 提交、CI 或部署。

---

## 三、本地 PostgreSQL 只读逐股证据与拟重建范围（严格 `SET TRANSACTION READ ONLY`）

1. **数据库事务隔离级别实测**：`SHOW transaction_isolation` = **`read committed`**（实证 R6-09 的竞态场景适用于当前目标库，已由 R6-09 修复覆盖）。
2. **核心表与分类基线**：
   - `stock_financial_pit`：**430 行**（430 只不重复核心股），100% `data_source='eastmoney_datacenter'`，`report_date = 2026-09-30`，`pub_date` 分布 `2026-10-14` ~ `2026-11-13`。当前表内 `pe_ttm` 直接写入财报行（无独立 `external_metric_daily` 估值时点记录）。
   - `stock_earnings_forecast_pit`：**216 行**，按 `summary LIKE '业绩快报%'` 拆分：
     - **业绩快报（15 行）**：`预增` 5、`略增` 5、`略减` 5；
     - **业绩预告（201 行）**：`预增` 132、`预减` 18、`略增` 15、`扭亏` 13、`减亏` 10、`增亏` 5、`首亏` 5、`略减` 2、`续亏` 1；
     - 合计 `15 + 201 = 216`。
   - **历史评分与交易计划/成交影响面**：
     - `strategy_score_daily` 中仅 `2026-11-27`（`rule_version='tf-6e3c3cdbb681'`）存在 `fundamental_snapshot.passed = true`（共 120 只通过基本面，总数 429 行，**`eligible_cnt = 0`**）；`2026-10-30` 及之前所有日期 `fund_passed_cnt = 0`。
     - `strategy_execution_fill`：**0 行**；`stock_trade_plan_daily` 最新日期为 `2026-10-30`（`2026-11-27` 无交易计划）；`strategy_candidate_forward`：1 行。
     - **结论**：当前本地库中无因 `2026-11-27` PIT 批次产生 `eligible=True` 候选、交易计划或已成交记录。
3. **`302132.SZ`（中航成飞）只读核验**：
   - `securities`：存在（`302132.SZ`，`exchange='SZ'`，`list_status='listed'`，`board=NULL`）；
   - `stock_theme_etf_map`：存在（归属 `THEME_6G`、`THEME_AI`、`THEME_LOW_ALTITUDE`、`THEME_SEMICONDUCTOR`）；
   - `stock_financial_pit`：存在（`report_date=2026-09-30`，`pub_date=2026-10-30`，`goodwill_to_net_assets=0.001435`，`cash_to_short_debt=1.332914`，`pe_ttm=74.35`）；
   - `strategy_score_daily (2026-11-27)`：缺失（429 vs 430），根因为旧 `universe.py`/`evidence.py` 漏掉 `302` 前缀，R6-10 已统一修复。
4. **负经营现金流且基本面通过明细（全日期仅 1 只）**：
   - `688256.SH`｜`trade_date=2026-11-27`｜`report_date=2026-09-30`｜`pub_date=2026-10-24`｜`state=WAIT`｜`eligible=False`｜`ttm_ocf=-241,456,557.8`｜`cash_to_short_debt=44.299973`｜`pe_ttm=168.78`｜`data_source=eastmoney_datacenter`（待受控重建时以同版本 F10 核验并重算）。
5. **商誉比率为 0 且基本面通过全量 42 只明细（均为 `2026-11-27`，`eligible=False`）**：

| stock_code | trade_date | report_date | pub_date | state | eligible | pe_ttm | data_source |
| --- | --- | --- | --- | --- | --- | ---: | --- |
| 000408.SZ | 2026-11-27 | 2026-09-30 | 2026-10-17 | WAIT | False | 13.69 | eastmoney_datacenter |
| 000623.SZ | 2026-11-27 | 2026-09-30 | 2026-10-30 | PLATFORM | False | 6.75 | eastmoney_datacenter |
| 000792.SZ | 2026-11-27 | 2026-09-30 | 2026-10-30 | PLATFORM | False | 9.42 | eastmoney_datacenter |
| 000807.SZ | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 5.58 | eastmoney_datacenter |
| 000831.SZ | 2026-11-27 | 2026-09-30 | 2026-10-27 | WAIT | False | 106.6 | eastmoney_datacenter |
| 000893.SZ | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 13.18 | eastmoney_datacenter |
| 002064.SZ | 2026-11-27 | 2026-09-30 | 2026-10-27 | PLATFORM | False | 12.98 | eastmoney_datacenter |
| 002414.SZ | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 23.86 | eastmoney_datacenter |
| 002463.SZ | 2026-11-27 | 2026-09-30 | 2026-10-28 | WAIT | False | 25.65 | eastmoney_datacenter |
| 002916.SZ | 2026-11-27 | 2026-09-30 | 2026-10-23 | WAIT | False | 30.16 | eastmoney_datacenter |
| 300454.SZ | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 45.83 | eastmoney_datacenter |
| 300628.SZ | 2026-11-27 | 2026-09-30 | 2026-10-27 | PLATFORM | False | 18.59 | eastmoney_datacenter |
| 300866.SZ | 2026-11-27 | 2026-09-30 | 2026-10-30 | PLATFORM | False | 22.82 | eastmoney_datacenter |
| 600050.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | PLATFORM | False | 22.8 | eastmoney_datacenter |
| 600183.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 21.69 | eastmoney_datacenter |
| 600426.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 12.0 | eastmoney_datacenter |
| 600482.SH | 2026-11-27 | 2026-09-30 | 2026-10-31 | WAIT | False | 29.9 | eastmoney_datacenter |
| 600535.SH | 2026-11-27 | 2026-09-30 | 2026-10-24 | PLATFORM | False | 17.58 | eastmoney_datacenter |
| 600595.SH | 2026-11-27 | 2026-09-30 | 2026-10-21 | WAIT | False | 5.55 | eastmoney_datacenter |
| 600674.SH | 2026-11-27 | 2026-09-30 | 2026-10-14 | PLATFORM | False | 18.16 | eastmoney_datacenter |
| 600862.SH | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 25.0 | eastmoney_datacenter |
| 603000.SH | 2026-11-27 | 2026-09-30 | 2026-10-31 | WAIT | False | 75.59 | eastmoney_datacenter |
| 603087.SH | 2026-11-27 | 2026-09-30 | 2026-10-28 | WAIT | False | 32.06 | eastmoney_datacenter |
| 603308.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 47.34 | eastmoney_datacenter |
| 603606.SH | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 21.49 | eastmoney_datacenter |
| 603893.SH | 2026-11-27 | 2026-09-30 | 2026-10-27 | WAIT | False | 56.28 | eastmoney_datacenter |
| 605117.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | PLATFORM | False | 19.45 | eastmoney_datacenter |
| 688008.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 45.92 | eastmoney_datacenter |
| 688072.SH | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 57.1 | eastmoney_datacenter |
| 688183.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 36.25 | eastmoney_datacenter |
| 688192.SH | 2026-11-27 | 2026-09-30 | 2026-10-31 | WAIT | False | 8.55 | eastmoney_datacenter |
| 688200.SH | 2026-11-27 | 2026-09-30 | 2026-10-29 | WAIT | False | 56.28 | eastmoney_datacenter |
| 688213.SH | 2026-11-27 | 2026-09-30 | 2026-10-28 | WAIT | False | 34.86 | eastmoney_datacenter |
| 688235.SH | 2026-11-27 | 2026-09-30 | 2026-11-10 | PLATFORM | False | 70.43 | eastmoney_datacenter |
| 688256.SH | 2026-11-27 | 2026-09-30 | 2026-10-24 | WAIT | False | 168.78 | eastmoney_datacenter |
| 688266.SH | 2026-11-27 | 2026-09-30 | 2026-10-31 | WAIT | False | 37.13 | eastmoney_datacenter |
| 688331.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 7.83 | eastmoney_datacenter |
| 688411.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 19.22 | eastmoney_datacenter |
| 688578.SH | 2026-11-27 | 2026-09-30 | 2026-10-28 | WAIT | False | 12.77 | eastmoney_datacenter |
| 688615.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 34.03 | eastmoney_datacenter |
| 688676.SH | 2026-11-27 | 2026-09-30 | 2026-10-14 | WAIT | False | 31.87 | eastmoney_datacenter |
| 688692.SH | 2026-11-27 | 2026-09-30 | 2026-10-30 | WAIT | False | 35.83 | eastmoney_datacenter |

6. **拟受控重建批次与日期范围（待 R7 PASS 且数据责任人确认后执行）**：
   - **清理范围**：旧批次 `stock_financial_pit`（430 行，`data_source='eastmoney_datacenter'`，`report_date='2026-09-30'`）、`stock_earnings_forecast_pit`（216 行）、受影响日评分快照 `strategy_score_daily`（`trade_date='2026-11-27'`，`rule_version='tf-6e3c3cdbb681'`，429 行）。
   - **重建步骤**：① 用 R6 修订版 `scripts/sync_financials_pit.py --sync-eastmoney --as-of <最近交易日>`（若为当日交易日加 `--attach-live-valuation`）重建 430 只核心股 PIT 财报、预告/快报与独立 `external_metric_daily`（`pit_val:<code>`）估值快照；② 重跑 `run_strategy_daily` 生成包含 `302132.SZ` 在内的完整 430 只核心股日评分快照；③ 抽检 `688256.SH`、`302132.SZ` 与 42 只商誉零标的。

---

## 四、最新源码与测试文件 SHA-256 指纹（相对于 `mcp-server-finance-data/`）

| 文件 | SHA-256 |
| --- | --- |
| `src/mcp_server_finance_data/jobs/sync_financials_pit.py` | `95dd9b9ad13efbfe697209608f27c6fb2e95ffe2591fca2fb085e6acdb3d9eae` |
| `scripts/sync_financials_pit.py` | `1e173d0e6343a3f119221b8b88c6b248fa174163bb10cded50623db5a1ae087b` |
| `src/mcp_server_finance_data/infrastructure/db/repository.py` | `43702689f09cd00feafebf3e9c69ce5f0d371362f0fedcecf9b3e2954feb8b79` |
| `src/mcp_server_finance_data/domain/models.py` | `b29fbc0af27dc94e2ed83394ef3048f219da3912566261721a33e9c3f0884412` |
| `src/mcp_server_finance_data/application/screening/fundamental_engine.py` | `0d6cb9046e8935aa3707b7cd54044e6d43f7a667949b05711a07d30471858288` |
| `src/mcp_server_finance_data/application/screening/evidence.py` | `a9c6acb1ee80e23cac1d9a2270271312afc1a6dca1ccb0b440b1c7d4ced488b7` |
| `src/mcp_server_finance_data/application/securities/universe.py` | `60bf4763853f6d825b2ab09a8600928cc01af6fa58578356d47d4ce60571730f` |
| `src/mcp_server_finance_data/application/securities/stock_profile.py` | `ea4dd75be641da618cf815f59db7a7a9e96335a22a4a7d656582d95a896a6fac` |
| `src/mcp_server_finance_data/application/market_data/limits.py` | `957a90b83428bba1434cb60989c6bb16f9b47fb485673bbf6cc5d6f2aff4a484` |
| `src/mcp_server_finance_data/application/market_regime/market_regime.py` | `bed702a649b291bfbade5dc35a38b61bfc349da15bfa7902b921d95429b63e18` |
| `tests/unit/test_sync_financials_pit_r3.py` | `48d08b414571a5a85968b5325141e57e0ff5316da7dda22afb188dff4a50ded5` |
| `tests/unit/test_sync_financials_pit_r6.py` | `1d47fd659ee7bcca635b291418aaba1e650fb9c0df5c3197114bca87f27e72e3` |
| `README.md` | `b027ed0f04aa4bf44d6d79c81c262befc08401e2ac7481f6594abc71aa633cbb` |
