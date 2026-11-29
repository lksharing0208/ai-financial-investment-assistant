# [Stage 5 独立静态审查与修复指令单] FIX_PACK (`LATEST_FIX.md`)

> **审查范围**：`mcp-server-finance-data` 全部拉取作业、重试/熔断路由、数据源适配器、数据校验与入库链路（对照实盘选股数据基线 `screening_v1.0.json` + `strategy_trend-following.json` + `screener.py` + `strategy_daily.py`）
> **任务标识 (`task_id`)**：`TASK-20261123-MCP-SYNC-REVIEW`
> **目标项目 (`project`)**：`ai-finance-investment-assistant`
> **目标模块 (`module`)**：`mcp-server-finance-data`
> **生成时间**：`2026-11-23 21:25:00`

---

## 任务 / 项目 / 模块
- **任务标识**：`TASK-20261123-MCP-SYNC-REVIEW`
- **项目**：`ai-finance-investment-assistant`
- **模块**：`mcp-server-finance-data`（`scripts/`、`jobs/`、`infrastructure/routing/`、`infrastructure/providers/`、`application/data_ops/quality.py`、`application/screening/`、`infrastructure/db/repository.py`）

## 审查范围与依据
已直接读取并核验以下真实源码与配置：
- 调度编排：`scripts/daily_sync.py`、`scripts/daily_pipeline.py`、`scripts/compensate.py`、`scripts/sync_concepts_ths.py`、`scripts/premarket_sync.py`、`jobs/commands.py`
- 同步与计算作业：`jobs/sync_daily.py`、`jobs/sync_market_bulk.py`、`jobs/data_compensation.py`、`jobs/sync_market.py`、`jobs/sync_industry.py`、`jobs/sync_sector.py`、`jobs/sync_etfs.py`、`jobs/compute_indicators.py`、`jobs/strategy_daily.py`、`jobs/backfill.py`
- 路由、重试与适配器：`domain/retry.py`、`infrastructure/routing/router.py`、`infrastructure/providers/{factory.py,base.py,baostock_provider.py,akshare_provider.py,eastmoney_provider.py,eastmoney.py,sina_provider.py}`
- 校验、入库与实盘选股消费者：`application/data_ops/quality.py`、`infrastructure/db/{database.py,models.py,repository.py}`、`application/screening/{screener.py,screening_rules.py,strategy_engine.py}`、`config/rules/{screening_v1.0.json,strategy_trend-following.json}`、`domain/indicators/core.py`、`application/market_regime/market_regime.py`

## 结论
`WAITING_HUMAN`（存在 **4 项 Blocker (P0)**、**6 项 Major (P1)**、**3 项 Minor (P2)**，核心涉及实盘选股数据口径损坏、除权/涨跌幅误拦截丢弃入库、增量/补偿缺口漏拉与第三方故障重试失效；需先确认修复范围并由 Engine G 逐项修复后复审）

## requires_human
`true`

---

## Findings（按 Blocker/P0 → Major/P1 → Minor/P2 排序）

### [Blocker/P0] 1. 主链路 `daily_sync.py` 存在多处阻断实盘选股的流程断点：未刷新证券列表、全市场同步后不触发补偿、任一步失败仍继续产出半成品快照
- **位置**：`mcp-server-finance-data/scripts/daily_sync.py:137-291`、`mcp-server-finance-data/jobs/sync_market_bulk.py:100-141`
- **证据**：
  1. `daily_sync.py:198` 调用 `run_sync_market_bulk(..., sync_meta=False)`，全程**从未调用 `router.query_security_list()`** 刷新 `securities` 表（ST 戴帽/摘帽、退市、新股上市日）。
  2. `daily_sync.py:198-291` 在 `run_sync_market_bulk` 完成后**既不检查失败率/80%横截面覆盖率，也不自动调用 `run_data_compensation`**；即使全市场同步大面积失败或大盘指数/行业同步失败，仍按退出码 `0` 继续执行 `run_compute_indicators`、`run_strategy_daily`、`save_regime`，甚至将不完整数据落库或静默产出 0 候选。
  3. `daily_sync.py:217-223` 紧接 `run_sync_industry` 合成行业板块指数，若前置个股日线缺数据且未补偿，合成行业指数会失真或跳过。
- **场景**：
  - 实盘某交易日新增 ST / 退市股票，或某日 Baostock 在同步中途出现抖动导致 >20% 个股单次同步+单次重试仍失败。
- **影响**：
  - **数据准确性破坏**：已戴帽 ST / 已退市标的继续留在 `build_universe` 中参与选股；
  - **实盘选股不可用**：未经过多轮补偿与覆盖率门禁，导致 `rs_coverage_status == PARTIAL`，`run_strategy_daily` fail-closed 产出 0 条候选，而定时/人工脚本却返回退出码 `0`，上游完全感知不到数据入库未完成。
- **建议**：
  1. 在 `daily_sync.py` 第 0/1 步显式刷新 `securities` 主数据（含重试与退避，失败记入告警并在库为空时 fail-fast）。
  2. 在全市场个股同步后、行业合成与指标计算前，自动编排 `run_data_compensation`（对缺口个股与核心指数做多轮补偿），并在补偿后再次校验目标日覆盖率（如 ≥ 80% 且核心基准指数 `000300.SH` 覆盖至目标日）。
  3. 对主链路关键阶段失败或覆盖率不达标时，明确记录作业运行状态（`job_run` 审计表或结构化 status）并返回**非 0 退出码**，禁止把未达标批次当作成功完成。
- **置信度**：高

---

### [Blocker/P0] 2. `validate_bar` 使用 UTC 日期校验并硬编码 21% 涨跌幅拦截且无视除权除息，导致实盘合法 K 线（尤其收盘后与分红送股日、双创涨停/新股）被静默丢弃不入库
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/application/data_ops/quality.py:40-48`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_daily.py:106-125`
- **证据**：
  1. `quality.py:40` 使用 `if bar.trade_date > datetime.now(timezone.utc).date():` 判为 `DATA_INVALID` 并在 `sync_daily.py:115-117` 拦截丢弃。北京时间 `00:00–08:00` 之间 UTC 仍是前一日，若在此窗口跑补数/早盘同步，当日或跨零点校验会误杀。
  2. `quality.py:42-48` 在不复权价格 `bar.close / prev_bar.close - 1` 上做 `change > jump_limit`（默认 `0.21`）判断并作为 `blocking` 阻断入库（`sync_daily.py:110-117`）：
     - `sync_daily.py:78` 固定拉取 `adjust="none"`（不复权 raw 价）。**任何高送转/大比例分红除权日**，不复权收盘价会自然暴跌 30%~50%（复权因子同步跳变），被误判为 `PRICE_ANOMALY` 整根丢弃，导致该股票除权当日 K 线永久缺失、后续指标与 20 日均额断层；
     - **A 股注册制新股前 5 个交易日无涨跌幅限制、复牌首日、创业板/科创板 20% 含四舍五入波动**，均可能超过 21% 被误杀丢弃；
     - 当 `run_sync_daily` 增量仅拉取 1 天数据时，`prev_bar` 恒为 `None`，该校验又完全失效，存在增量与全量行为不一致。
- **场景**：
  - 实盘全市场同步中遇到任意 10 送 5 / 10 转 10 除权日股票（如大牛股送转除权后走趋势突破），该日 K 线直接被丢弃不入库；或在 UTC 与北京时间跨日时段运行同步。
- **影响**：
  - 真实有效行情被静默丢弃，导致 `stock_kline_daily` 出现永久空洞，`prepare_qfq_bars` / `compute_indicators` / `strategy_daily` 计算失真或跳过该标的（漏选强势趋势股）。
- **建议**：
  1. 日期上限校验统一改用 `ZoneInfo("Asia/Shanghai")` 的本地日期 `datetime.now(SHANGHAI).date()`（`quality.py:40, 120`）。
  2. 价格跳变检查必须先按复权因子归一化（比较 `bar.close * bar.adj_factor` vs `prev_bar.close * prev_bar.adj_factor`），对正常除权除息不误报；同时按板块区分阈值（如创业板/科创板/无涨跌幅日），或将复权后仍超阈值的单日大涨/大跌改为告警/二次交叉校验，而非在未核对复权前直接丢弃真实 K 线。
- **置信度**：高

---

### [Blocker/P0] 3. 主源 Baostock 失败回退至 AkShare 时，未复权 K 线强写 `adj_factor=1.0` 且无复权因子，与库中 Baostock 历史累计复权因子混写，直接破坏前复权价格与全部指标
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_daily.py:78-103`、`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/providers/akshare_provider.py:84-127`、`mcp-server-finance-data/src/mcp_server_finance_data/domain/indicators/core.py:70-100`
- **证据**：
  1. `sync_daily.py:78` 固定调用 `router.query_daily_kline(code, start, end, "none")`（不复权）。
  2. 当主源 `baostock` 故障触发熔断或重试耗尽后，路由器自动降级到备源 `akshare`（默认顺序 `("baostock", "akshare", ...)`）。
  3. `akshare_provider.py:89, 122` 拉取不复权价并硬编码 `adj_factor=1.0` 写入 `stock_kline_daily`。
  4. 但数据库里该股票历史 K 线（由 Baostock 写入）保存的是累计后复权因子（例如 `adj_factor = 1.880515` 或 `5.42`）。
  5. 下游 `prepare_qfq_bars(bars)`（`core.py:79-99`）以**最后一根 K 线的 `adj_factor` 为分母**计算 `ratio = factor / latest_factor`。一旦最新一天由 AkShare 写入了 `adj_factor = 1.0`，而此前 249 天是 `1.880515`，所有历史价格会瞬间被乘以 `1.88x`，**最新一日价格凭空腰斩 ~47%**！
- **场景**：
  - 实盘收盘同步期间 Baostock 短时不可用/触发 60s 熔断，期间有数百只股票回退至 AkShare 完成当日增量入库。
- **影响**：
  - **灾难性数据污染**：被 AkShare 兜底写入的股票全部产生虚假 20%~80% 跳水/暴涨，导致 EMA20/50/200、ATR14、ADX14、52 周高低点、60 日涨幅横截面排名全部崩坏，产生致命误选或漏选，且该错误数据永久固化在数据库中。
- **建议**：
  1. **禁止不同复权因子口径的数据源直接混写入同一只股票的 `stock_kline_daily`**：
     - 方案 A（推荐）：当 `provider.supports_adj_factor is False`（如 AkShare）时，若数据库该标的已有历史 `adj_factor` 且当日无除权（或通过比对上一交易日/当日复权后涨跌幅确认），严禁直接写 `1.0`；或者由 AkShare 同步拉取 `qfq` 与 `none` 推算相对因子，或将无复权因子的备用源仅用于**补齐缺失但需待主源回填校验的暂存/标记状态**，不得直接覆盖最新 `adj_factor=1.0` 污染 `prepare_qfq_bars`。
     - 方案 B：在 `sync_daily.py` 中，如果备源不支持 `adj_factor` 且库中最新历史 `adj_factor != 1.0`，默认继承并校验前一日 `adj_factor`（并校验当日 `pct_chg` 是否发生除权；若疑似除权则 fail-closed 记入补偿队列等待支持复权因子的源补齐），绝不允许把 `1.0` 混写进 `1.88` 序列尾部。
- **置信度**：高

---

### [Blocker/P0] 4. `data_compensation.py` 对 `stale`（滞后多日）股票仅拉取 `start=target_date, end=target_date` 单日数据，导致中间交易日永久断档；且 `run_sync_market_bulk` 与 `compensate` 在第三方失败后缺乏真正可恢复的持久化重试闭环
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/data_compensation.py:248-263`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_market_bulk.py:122-125, 169-194`
- **证据**：
  1. `data_compensation.py:248-259` 对 `pending.stale` 标的执行补偿时，**写死了 `start=target_date, end=target_date`**。如果某只股票因为前几天故障已经滞后 3 个交易日（如库里停留在 `T-3`，目标日是 `T`），补偿任务只补了 `T` 当天，直接跳过 `T-2` 和 `T-1`；下轮 `inventory_gaps` 只检查 `latest < target`，于是误判为“已完全恢复”，导致 `T-2`、`T-1` 永久缺失！
  2. `data_compensation.py:227` 每轮 `_reset_router(router)` **只调用了 `router.reset_provider_state(provider.name)`，却没有调用 `provider.close()`**！对于 Baostock 这种有状态长连接（Socket 断连/会话过期），不 `close()` 重新 `login()`，后续 3 轮补偿会继续复用已损坏的会话反复失败。
  3. `sync_market_bulk.py:170-185` 的失败重试阶段只有 1 轮，且：
     - 写死了 `retry_start = target - timedelta(days=int(lookback_days))`（400 天全量重拉，放大限频与超时风险）；
     - 重试阶段发生整批失败时**不再触发 `_reconnect` 断线重连**；
     - `summary.failures_sample = result.failures or summary.failures_sample` 在多批重试时**会互相覆盖**，丢失前面批次的失败清单，且没有将未成功代码持久化为可续跑的补偿任务队列。
  4. `sync_market_bulk.py:122-124` 依赖 `repository.next_trade_date(last)`，如果交易日历表未同步到 `target`（例如 `commands.py sync-universe` 或跳过日历刷新时），`nxt` 为 `None`，`if nxt is None or nxt > target: continue` 会**静默跳过整只股票**，报告 `synced=0, failed=0`，造成全市场数据完全未拉取却假成功！
- **场景**：
  - 场景 A：某只股票连续两天同步失败，第三天运行 `compensate`，中间缺口永久丢失，且 20 日量比/均额、EMA20/50/200、突破前 20 日高点全部偏移。
  - 场景 B：Baostock 在补偿轮次中 TCP 会话断开，3 轮补偿因未调用 `provider.close()` 全部失败。
  - 场景 C：通过 `finance-data sync-universe` 同步时交易日历未提前更新，`next_trade_date(last)` 返回 `None`，5000 只股票被全部静默跳过。
- **影响**：
  - **无法保证最终数据完整入库**：缺口漏补、坏会话不重建、交易日历缺失时静默跳过，直接违背实盘选股数据完整性要求。
- **建议**：
  1. `data_compensation.py` 对 `pending.stale` 按每只标的各自的 `last_date + 1`（或 `next_trade_date(last)`，缺失日历时回退 `last + 1 day`）分桶补偿区间，彻底消除中间交易日断档。
  2. `data_compensation.py` 的 `_reset_router` 必须对支持 `close()` 的 provider 执行 `provider.close()` 重建连接后再 `reset_provider_state`，并同步将 `sync_market_bulk.py` 的重试循环增加批次断线重连与多轮退避。
  3. `sync_market_bulk.py` 在 `next_trade_date(last)` 返回 `None` 且 `last < target` 时，必须回退到 `last + timedelta(days=1)` 而不是 `continue` 静默跳过，并在进入全市场同步前强制刷新交易日历。
  4. 持久化同步/补偿批次状态与未完成队列（或在 `data_quality_log` / 专用 `sync_job_run` + `sync_failed_item` 表落盘），支持进程中断后断点续跑直到最终入库或触发人工告警。
- **置信度**：高

---

### [Major/P1] 5. `MarketDataRouter` 与 `BaostockProvider` 存在超时缺失、会话失效未自动重连、单只空数据误标非重试及重试风暴隐患
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/routing/router.py:186-290`、`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/providers/baostock_provider.py:66-141`、`mcp-server-finance-data/src/mcp_server_finance_data/domain/retry.py:39-65`
- **证据**：
  1. `baostock_provider.py:66-102` 的 `_rows()` 对 Baostock 返回的任意 `error_code != "0"`（包括“用户未登录 / 网络接收错误 / socket reset”）统一抛出 `ProviderError(..., retryable=True)`，但**从未将 `self._logged_in = False` 或调用 `logout()`**。因此 Router 内的 `max_attempts=2` 重试只是用**同一个已失效的登录态/socket**再撞一次墙，必然连续失败 2 次，然后瞬间把 `failure_threshold=3` 填满触发 60 秒熔断！
  2. `baostock_provider.py` 与 `akshare_provider.py` 调用外部库均**无请求级超时控制**（`settings.sources.timeout_sec=15.0` 只传给了 `EastmoneyProvider`/`SinaProvider`，完全未传给 Baostock/AkShare）。一旦第三方 TCP 半开挂死，整个全市场同步进程会永久卡死，既不重试也不切换备源。
  3. `baostock_provider.py:126-141` 在 `query_daily_kline` 中**每同步 1 只股票都额外全量查询 1990-01-01 至今的 `query_adjust_factor`**（第 141 行）。全市场 5,000 只股票 = 10,000 次串行 RPC 请求，耗时翻倍且大幅提升被第三方限流/踢下线的概率；并且若 `query_daily_kline` 成功而 `_factor_series` 失败，整只票失败重试时又重复拉一遍 K 线。
  4. `router.py:209-215` 对 `require_data and not data` 抛出 `DATA_MISSING(retryable=False)`，但在增量同步 `start=target, end=target` 时，第三方数据源在 17:40 收盘初期**尚未发布当日数据**会返回空数据集，此时被判为 `retryable=False` 立即跳过重试且不记录可重试状态。
  5. `router.py:168-169` 抖动计算为 `delay += max(0.0, self._jitter(-policy.jitter_sec, policy.jitter_sec))`，负半轴全部被 `max(0.0, ...)` 截断为 `0`，抖动退化为半数无抖动。
- **场景**：
  - 盘后 17:40~21:00 同步全市场 5,000 只标的时，Baostock 偶发断开、挂死或延迟出数。
- **影响**：
  - 进程卡死无感知、短时断线无法通过单次重试自愈、频繁误触发熔断导致大量标的失败或错误切换至无复权因子的备源。
- **建议**：
  1. 在 `BaostockProvider._rows` 捕获登录失效/网络断开错误码或 socket 异常时，自动标记 `self._logged_in = False` 并先 `logout()`，使 Router 的下一次 retry 真正触发重新登录。
  2. 为 Baostock / AkShare 增加可控超时保护（如 `socket.setdefaulttimeout` 或隔离执行超时包装），防止单次请求永久阻塞批处理任务。
  3. 对增量日线同步，优化复权因子查询策略（例如先查当日/近 7 日是否有除权变更，或仅当 K 线有新除权或本地因子为空时才全量拉取 `1990-01-01`），将请求量减半。
  4. 明确区分「停牌/退市无数据」与「收盘数据尚未就绪（空返回）」，在全市场收盘同步阶段若前 N 只连续返回空数据应触发延迟退避重查，而不是直接标记完成。
- **置信度**：高

---

### [Major/P1] 6. 实盘选股关键硬门禁依赖的「行业指数合成、20 日均额计算、概念板块、ETF」链路存在口径与重试缺口
- **位置**：
  - `mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/db/repository.py:2630-2678`（`average_turnover`）
  - `mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_industry.py:72-167`
  - `mcp-server-finance-data/src/mcp_server_finance_data/application/screening/screener.py:91-131`
  - `mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_etfs.py:52-88`、`scripts/sync_concepts_ths.py:165-221`
- **证据**：
  1. **`repository.average_turnover` SQL 窗口逻辑存在严重口径缺陷（`repository.py:2646-2677`）**：
     - 子查询 `ranked` 按 `order_by=KlineRow.trade_date.desc()` 计算 `row_number()`，**但未把 `start`/`end` 过滤条件放入子查询内部**（而是放在外层 `where ranked.c.rn <= 20` 之后才加 `where ranked.c.trade_date <= end`）！
     - 当做历史交易日回溯/评估（`target < 数据库最新日期`）时，`rn <= 20` 取的是**最新 20 天**，再过滤 `<= end` 后样本数锐减甚至变空，导致 `avg_amount_20d` 缺失或算错！
     - 同时未排除停牌日（`is_suspended=True`）或 `turnover=None` 的不完整日，也未校验 `counts[code] == days`（哪怕只有 1 天成交额也会算出平均值通过 1 亿门槛），与 `screening_v1.0.json` 第 7 行 `"mean of last 20 completed trading bars; missing turnover fails closed"` 违背。
  2. **`sync_industry.py` 存在行业数据单点失败与无补偿风险**：
     - 行业分类 `query_industry_classification()` 仅 `BaostockProvider` 支持（`supports_industry=True`），无备源；一旦拉取失败（`sync_industry.py:74-83`），直接 `return summary`，**连基于库内已有 `sector_member` 合成当日行业板块指数（第 3 步 `build_boards`）也被一并跳过**！导致当日全市场 84 个行业板块指数全部滞后 1 天。
     - `screener.py:112-131` 的 `_industry_trend` 只查 `end=target, limit=60`，**未校验 `bars[-1].trade_date == target`**，会静默用昨日行业指数通过当日的行业准入硬门禁！
  3. **`sync_etfs.py` 与 `scripts/sync_concepts_ths.py` 绕过 `MarketDataRouter` 直接裸调 `akshare`**，既没有任何重试/指数退避，也没有熔断与失败重跑机制；且 `sync_industry.py:140-156` 在合成行业序列时调用 `repository.query_kline(limit=250)`（无 `is_suspended` 过滤），若库内 `stock_kline_daily` 未覆盖到目标日，`latest_trade_date()` 可能被单只领先股票拉偏。
- **场景**：
  - 实盘某日 `query_stock_industry` 偶发失败，导致当日行业指数未合成；或用户在选股页切换历史评估日 `as_of`，`average_turnover` 返回空导致所有股票被流动性硬门禁误杀。
- **影响**：
  - 实盘选股「20 日均额 ≥ 1 亿」与「行业指数 > EMA50 且 20 日超额 > 0」两项核心硬门禁失真或静默使用过期行业数据。
- **建议**：
  1. 修复 `repository.average_turnover`：将 `trade_date <= end`（及 `is_suspended IS FALSE`）移入 `ranked` 子查询内部，且当有效成交额条数 `< days` 时按 `screening_v1.0.json` fail-closed 不返回均值。
  2. `sync_industry.py` 在 `query_industry_classification()` 失败但库中已有 `sector_info`/`sector_member` 时，应记录告警并**继续使用存量行业映射执行第 3 步 `build_boards`**，保证当日行业指数不断更。
  3. `screener.py:_industry_trend` 强制校验 `bars[-1].trade_date == target` 及 `index_bars[-1].trade_date == target`，行业序列滞后时明确标记行业数据陈旧/未通过（fail-closed）。
  4. 为 `sync_etfs.py`、`sync_concepts_ths.py` 增加统一重试与退避机制。
- **置信度**：高

---

### [Major/P1] 7. `compute_indicators.py` 与 `strategy_daily.py` 存在历史天数门槛、基准指数覆盖与全量批量入库事务边界问题
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/compute_indicators.py:56-86`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/strategy_daily.py:313-399`、`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/db/repository.py:122-155`
- **证据**：
  1. `compute_indicators.py:64-84`：
     - 拉取 `bars = repository.query_kline(code, end=target, limit=600)` 后，**未过滤停牌/零成交量日**（`is_suspended` / `volume <= 0`），也**未校验 `bars[-1].trade_date == target`**！这意味着停牌 10 天的股票也会被计算并以它停牌那天的旧日期（而非 `target`）重新 upsert，或者停牌日进入 EMA/量比窗口导致指标与 `strategy_daily.py:315-320`（后者有过滤停牌和校验 `usable[-1].trade_date == target`）**两处计算口径不一致**！
     - `compute_indicators.py:83-84` 将全市场 5,000 只股票的快照攒在内存列表 `payload` 中，最后**一次性单事务逐条执行 5,000 次 `session.execute(statement)`**（`repository.py:139-154` 非批量 `executemany`/multi-values insert）。一旦中途发生 DB 连接抖动或单条数值溢出（如 `Numeric(10, 4)` 溢出），整批 5,000 只指标快照全部回滚丢失！
  2. `compute_indicators.py:58-60` 未校验 `benchmark_bars` 是否存在及 `benchmark_bars[-1].trade_date == target`。如果沪深 300 指数同步失败，仍会继续为全市场 5,000 只股票写入 `rs_60d=None` 的残缺指标快照。
  3. `IndicatorSnapshotRow`（`models.py:72-116`）与 `upsert_indicator_snapshots`（`repository.py:1766-1816`）**未持久化 `rs_20d` 与 `amount_ratio20` / `amount_ma20`**，导致选股趋势池接口无法直接展示/过滤 `rs_20d` 与 `amount_ratio20`，必须二次全量重算。
  4. `strategy_daily.py:291` 在未传 `codes` 时遍历 `repository.codes_with_kline()` 并按 `pool_rows` 过滤，而每只标的 `_persist_decision` 分别开启一次 `upsert_strategy_scores` 事务和一次 `upsert_plan` 事务（`strategy_daily.py:78, 219`），两者不在同一原子事务内，若写计划失败会产生“有策略通过评分但无 `plan_id`”的孤儿快照。
- **场景**：
  - 沪深 300 同步失败时跑 `compute-indicators`；或全市场 5,000 只股票中某一只停牌股/异常值触发 `Numeric` 精度溢出导致整批回滚。
- **影响**：
  - 选股快照口径分裂（`screener.py` 读 `indicator_snapshot_daily` 与 `strategy_daily.py` 现场重算结果不一致）、全市场指标入库脆弱易整批失败。
- **建议**：
  1. 统一 `compute_indicators.py` 与 `strategy_daily.py` 的有效 K 线过滤逻辑（排除停牌/零量、严格校验 `usable[-1].trade_date == target`）及基准指数新鲜度校验（`000300.SH` 必须覆盖至 `target`，否则 fail-closed 报错不写残缺快照）。
  2. `repository._upsert` 改为分批提交（如每 200~500 条一个事务 + 批量 multi-row upsert）并对单条异常做隔离日志记录，避免单只坏数据回滚全市场 5,000 只指标。
  3. `_persist_decision` 将 `strategy_score_daily` 与 `stock_trade_plan_daily` 放入同一 DB 事务内原子提交。
- **置信度**：高

---

### [Major/P1] 8. `daily_pipeline.py` 与 `daily_sync.py` 两套日终脚本严重分叉，`daily_pipeline.py` 缺失全市场检查点/重连/行业合成/正式市场环境快照，容易误跑导致实盘数据残缺
- **位置**：`mcp-server-finance-data/scripts/daily_pipeline.py:54-92`
- **证据**：
  1. `daily_pipeline.py:60` 直接调用无检查点、无断线重连、无重试的 `run_sync_daily` 跑全库 `repository.list_securities()`（包含指数/债券/退市/ST 共 8,999+ 条），极易中途断线全败。
  2. `daily_pipeline.py:66` 调用依赖东财/AkShare 的 `run_sync_sector`，完全未调用 `run_sync_industry` 合成证监会行业序列（而 `screener.py` 的行业准入硬门禁只认行业板块序列）。
  3. `daily_pipeline.py` **未写入正式市场环境快照（`save_regime`）**，导致实盘选股页 `trade_gate` 因缺失正式快照永远处于 `snapshot_missing / NO_TRADE`。
- **场景**：
  - 运维或开发者误执行 `scripts/daily_pipeline.py` 作为收盘作业。
- **影响**：
  - 同步耗时极长且无重连保障，跑完后选股工作台仍无行业准入、无正式市场环境快照。
- **建议**：
  - 收敛为唯一权威收盘管道入口（统一复用 `daily_sync` + `compensate` 的「主数据刷新 → 指数 → 全市场增量+重连+多轮补偿 → 行业合成 → 指标快照 → 策略评分计划 → 正式市场环境快照 → 完整性验收」闭环），将 `daily_pipeline.py` 标记废弃或代理到统一入口。
- **置信度**：高

---

### [Major/P1] 9. 缺少作业级幂等锁（防并发冲突）与最终入库验收门禁（Coverage Gate），第三方全挂或部分挂时无法自动兜底或显式告警
- **位置**：`mcp-server-finance-data/scripts/daily_sync.py:112-313`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/commands.py:304-395`、`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/db/models.py`
- **证据**：
  1. 全仓同步作业无并发互斥锁（如 PostgreSQL advisory lock / 文件锁 / DB job run 唯一锁），若定时任务重叠或人工补跑同时触发，会并发操作 Baostock 全局单连接会话（`baostock` 模块底层为进程内全局 socket，多任务并发还会打爆第三方限频与 DB 锁竞争）。
  2. 缺少持久化 `sync_job_run` / `sync_checkpoint` 状态表与最终数据完整性验收报告（如：核心指数覆盖率 100%、有效股票池目标日 K 线覆盖率 ≥ 95%、指标快照覆盖率 ≥ 80%、行业板块覆盖率达标、正式市场环境快照已落库）。
  3. `daily_sync.py:313` 与 `commands.py`（如 `sync-universe`、`compensate`、`compute-indicators`、`strategy`）无论失败多少条都固定返回退出码 `0`（仅打印 JSON），调度器（cron / launchd / CI / 运维脚本）完全无法识别任务失败并触发二次调度重试。
- **场景**：
  - 晚间第三方接口抖动或维护窗口导致任务仅入库 30% 数据，脚本仍退出 `0`，次日开盘前无人收到失败通知，实盘选股界面无有效数据。
- **影响**：
  - 无法形成「保证最终数据入库」的生产级 SLA 闭环。
- **建议**：
  1. 增加持久化作业审计与断点续跑机制（记录 `job_name, trade_date, status, attempt, expected_count, persisted_count, coverage_ratio, failed_codes`）及并发锁。
  2. 在主链路末尾增加统一的「实盘选股数据就绪门禁检查（Readiness Gate）」：验证基准指数 `000300.SH`、有效股票池当日 K 线覆盖率、行业序列新鲜度、指标快照覆盖率（≥80%）及正式 `market_regime_daily` 快照是否全部入库；未达标则自动触发有界补偿轮次，仍未达标则以非 0 退出码失败并输出待补代码清单供调度层延迟重跑。
- **置信度**：高

---

### [Major/P1] 10. `sync_market.py` 与 `sync_daily.py` 在全量/多日回拉时默认 400 自然日，对含停牌的标的可能不足 250 根有效交易日线（实盘选股趋势模板与策略硬门槛）
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_market_bulk.py:29`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/data_compensation.py:34`、`mcp-server-finance-data/scripts/daily_sync.py:47`、`mcp-server-finance-data/config/rules/strategy_trend-following.json:5`
- **证据**：
  1. 实盘趋势突破策略硬性要求 `min_history_bars: 250` 根**有效日线**（剔除停牌与 0 成交量后，且 `domain/indicators/core.py:406` 要求 `MIN_BARS_52W = 250` 根计算 52 周高低点，否则趋势模板失败）。
  2. 当前所有同步任务默认回看窗口 `DEFAULT_LOOKBACK_DAYS = 400` 自然日（约 265~270 个交易日）。一旦某只股票在过去一年内因重组/核查停牌 20~30 个交易日，400 自然日拉回来的有效 K 线不足 250 根，导致该标的在首次入库后持续无法通过 `MIN_BARS_52W` 与 `min_history_bars=250` 校验。
- **场景**：
  - 新库初始化、新补股票或长时间停牌复牌股首次拉取。
- **影响**：
  - 合法标的因首次回拉窗口偏紧而长期误判为“历史不足”，被排除出实盘选股池。
- **建议**：
  - 将首次拉取/全量补数默认窗口 `DEFAULT_LOOKBACK_DAYS` 从 `400` 自然日提升至 `500~550` 自然日（约 330~360 个交易日），留足停牌与节假日冗余，确保 EMA200（需 220 根含 20 日斜率）与 52 周窗口（250 根有效 K 线）稳定达标。
- **置信度**：高

---

### [Minor/P2] 11. `sync_daily.py` 在单次调用末尾才 `log_quality_issues`，且 `sync_market_bulk.py` 批次间异常未捕获
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_daily.py:127`、`mcp-server-finance-data/src/mcp_server_finance_data/jobs/sync_market_bulk.py:130-141`
- **证据**：
  - 若 `run_sync_daily` 在第 39 只股票发生未捕获异常（如 DB 短暂闪断或解析异常），前 38 只的 `QualityIssue` 丢失未落库；且 `sync_market_bulk.py` 会直接中断整个全市场同步，不会跳过/记录失败批次继续后续检查点。
- **建议**：
  - 在 `sync_market_bulk.py` 批次外层增加异常捕获与 DB 连接重试，失败批次的股票代码加入 `pending_failures` 并在重连后进入补偿重试。
- **置信度**：高

---

### [Minor/P2] 12. `EastMoneyBoardClient` 每请求新建 `httpx.Client` 且主机池无健康度记忆，限流/坏主机重复超时
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/providers/eastmoney.py:138-161`
- **证据**：
  - 未传入外部 `client` 时，每次分页/每个板块请求都会新建 `httpx.Client` 并在坏主机上耗满 `timeout_sec=12s` 才回退下一个主机，同步 400 个板块时累积数十分钟无效等待。
- **建议**：
  - 复用 `httpx.Client` 连接池，并对刚验证成功的 host 提升优先级（sticky host），对连续失败 host 短期降权。
- **置信度**：高

---

### [Minor/P2] 13. `data_compensation.py` 的 `summary.failures` 跨轮次累积未去重，且已恢复标的的历史失败仍混在最终失败列表中
- **位置**：`mcp-server-finance-data/src/mcp_server_finance_data/jobs/data_compensation.py:246, 263, 280`
- **证据**：
  - 第 1 轮失败、第 2 轮成功恢复的股票，其第 1 轮报错仍保留在 `summary.failures` 中，干扰运维判断最终到底哪些标的未入库。
- **建议**：
  - 按 `round_failures` 分轮记录，最终 `summary.failures` 只保留最终仍未入库的标的及其最后一次失败原因（同时保留 `retried_recovered` 统计）。
- **置信度**：高

---

## 已检查维度
- **实盘选股数据契约一致性**：核对 `screening_v1.0.json`、`strategy_trend-following.json`、`screener.py`、`strategy_daily.py`、`market_regime.py` 与同步链路的数据供给关系（发现 P0 #1/#2/#3/#4、P1 #6/#7/#10）。
- **第三方数据源重试、限流、熔断与故障转移**：核对 `retry.py`、`router.py`、各 `provider` 实现与 `sync_market_bulk.py` / `data_compensation.py`（发现 P0 #3/#4、P1 #5/#9、P2 #11/#12/#13）。
- **数据库幂等入库、事务与数据完整性**：核对 `database.py`、`models.py`、`repository.py`（发现 P1 #6/#7/#9）。
- **运维入口与脚本一致性**：核对 `scripts/daily_sync.py`、`daily_pipeline.py`、`compensate.py`、`commands.py`（发现 P0 #1、P1 #8/#9）。

## 待确认风险
1. **生产调度方式未在仓库内完全体现**：`daily_sync.py` 头部注释提到「不再注册 launchd 定时任务，按需手动执行」，但未确认线上服务器是通过 cron、systemd、launchd 还是人工触发；是否需要配套提供可重入的定时/守护调度模板与告警 Hook 需人工确认。
2. **备用日线数据源选型**：当前默认主源为 `baostock`（免费但晚间有发布延迟与会话不稳定），备源 `akshare` 不提供独立复权因子（导致 Blocker #3）。是否允许继续用「Baostock 为唯一权威复权日线源 + AkShare 仅作无除权日应急/或通过 qfq/none 换算校验」，还是计划接入 Tushare/聚宽等带独立复权因子的付费/Token 源，需人工拍板。
3. **测试/运行验证状态**：本次为纯静态代码 Review，**pytest、数据库连接、真实第三方拉取联调均未执行**。

## 建议验证点与三仓文档同步检查项
- **单测与回归验证（修复后必跑）**：
  1. `pytest tests/unit/test_router_policy.py tests/unit/test_data_compensation.py tests/unit/test_universe_and_screener.py tests/unit/test_indicator_engine.py`
  2. 新增单测覆盖：
     - 除权除息日（不复权暴跌 40% 但复权后平稳）不被 `validate_bar` 拦截丢弃；
     - 北京时间 `00:30`（UTC 前一日）不误判未来日期；
     - Baostock 故障回退 AkShare 时不写入破坏性的 `adj_factor=1.0`；
     - `data_compensation` 滞后 3 天的 `stale` 标的能补齐中间 `T-2`/`T-1`/`T` 全部 3 天，且每轮重置真正关闭并重建 Baostock 会话；
     - `sync_market_bulk` 在交易日历缺失时不静默跳过个股；
     - `repository.average_turnover` 在历史 `as_of` 日期下准确取 `<= end` 的最近 20 个有效交易日，不足 20 日 fail-closed；
     - `daily_sync` 覆盖率不达标时自动补偿并在最终不达标时返回非 0 退出码。
- **三仓文档同步检查**：
  - `mcp-server-finance-data/README.md` 与 `docs/`：更新日终同步闭环顺序、重试补偿机制、数据就绪门禁与退出码语义；
  - `specs/docs/mcp-finance-data梳理/04-配置数据与任务体系.md`：同步实盘选股数据拉取 SLA、复权备源防污染规则与补偿作业规范。

## 已落盘修复文件
`.agents/handoff-packs/LATEST_FIX.md`

## 复制给 Gemini (Engine G) 的接力提示词
```markdown
【双引擎:收口】
任务标识：TASK-20261123-MCP-SYNC-REVIEW
请你作为 Engine G（Gemini 唯一代码写者与交付收口官），直接读取以下文件：
1. 独立代码审查报告与修复单：`.agents/handoff-packs/LATEST_FIX.md`

执行要求：
1. 当前审查结论为 WAITING_HUMAN（含 4 项 Blocker/P0、6 项 Major/P1 及备用数据源/调度确认项）。请先向用户确认「待确认风险」中的备源复权策略与调度要求，收到用户【确认】后，按 `LATEST_FIX.md` 逐项修复所有 Blocker (P0)、Major (P1) 及 Minor (P2) 问题（严禁跳过复权防污染、除权误拦截、滞后补数断档、断线重连与覆盖率门禁）。
2. 修复完成后按 `mcp-server-finance-data/AGENTS.md` 执行完整单元测试与定向新增回归测试，如实记录命令与退出码。
3. 同步更新 `mcp-server-finance-data` 与 `specs` 相关任务与数据契约文档。
4. 运行 `./.agents/gen-handoff-pack.sh code-review --task "TASK-20261123-MCP-SYNC-REVIEW" --module "mcp-server-finance-data" --copy` 更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并将交付摘要写入 `.agents/handoff-packs/LATEST_DELIVERY.md`，输出复审提示词交由 Engine C 独立复审。
```
