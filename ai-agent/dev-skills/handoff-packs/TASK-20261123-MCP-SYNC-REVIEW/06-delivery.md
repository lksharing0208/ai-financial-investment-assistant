# [Stage 6 修复收口与交付清单] DELIVERY_PACK (`LATEST_DELIVERY.md`)

> **任务标识 (`task_id`)**：`TASK-20261123-MCP-SYNC-REVIEW`
> **执行引擎**：`Engine G (Gemini 唯一代码写者)`
> **人工确认决策**：问题 1 = **选项 A**（备源继承前一日复权因子 + 除权检测 fail-closed + 待主源回填）；问题 2 = **选项 A**（新增 `sync_job_run` / `sync_failed_item` 持久化审计与失败队列 + 互斥锁 + 自动补偿与就绪覆盖率门禁）
> **完成时间**：`2026-11-23 21:42:00`

---

## 1. 逐条修复对照表（全部 13 项 Findings 闭环）

| 编号 | 等级 | 原问题摘要 | 修复位置 | 修复结果 |
|---|---|---|---|---|
| P0-1 | Blocker | `daily_sync.py` 未刷新 `securities`、无自动补偿、无覆盖率门禁、失败仍返回 `0` | `scripts/daily_sync.py`、`jobs/readiness.py` | 已修复：新增证券主数据刷新、全市场同步后自动调用 `run_data_compensation`、写入 `sync_job_run` 并执行 `evaluate_screener_readiness`，未达标标 `PARTIAL` 返回非 0 退出码 |
| P0-2 | Blocker | `validate_bar` 使用 UTC 跨日误杀、在不复权价上硬拦 >21% 导致除权日 K 线被丢弃 | `application/data_ops/quality.py` | 已修复：统一使用 `Asia/Shanghai` 北京时间日期；跳变校验改为复权因子归一化（`close * adj_factor`），正常除权日不再误拦截 |
| P0-3 | Blocker | Baostock 失败回退 AkShare 强写 `adj_factor=1.0` 污染前复权价格 | `jobs/sync_daily.py`、`jobs/data_compensation.py` | 已按**选项 A**修复：无复权因子备源先查前日基准，未除权才继承前日 `adj_factor` 并写 `sync_failed_item(reason_code='ADJ_PENDING')` 待主源回填核验；疑似除权或无历史基准 fail-closed 拒写 |
| P0-4 | Blocker | 滞后补数只补单日造成中间断档；`_reset_router` 未 `close()` 坏会话；日历缺失静默跳过个股 | `jobs/data_compensation.py`、`jobs/sync_market_bulk.py`、`infrastructure/routing/router.py` | 已修复：`stale` 按每只标的各自缺口起点分桶补全区间；新增 `router.reconnect_provider/reconnect_all` 真正关闭并重建连接；`sync_market_bulk` 在 `next_trade_date is None` 时回退 `last + 1 day` 不跳过 |
| P1-5 | Major | Baostock 会话失效不重置 `_logged_in`、Baostock/AkShare 无超时、重复查全历史因子、抖动截断 | `infrastructure/providers/{baostock_provider.py,akshare_provider.py,factory.py}`、`infrastructure/routing/router.py` | 已修复：捕获登录/网络错误自动 `logout()` 并重置 `_logged_in=False`；通过 `socket.setdefaulttimeout` 施加可控超时；同日进程内缓存复权因子；修复双边随机抖动计算 |
| P1-6 | Major | `average_turnover` 窗口 SQL 错误且未校验满 20 日；行业分类失败中断合成；`_industry_trend` 不校验日期；ETF/概念无重试 | `infrastructure/db/repository.py`、`jobs/sync_industry.py`、`application/screening/screener.py`、`jobs/sync_etfs.py`、`scripts/sync_concepts_ths.py` | 已修复：`average_turnover` 将 `start/end` 与 `is_suspended=False` 移入窗口子查询且不足 20 日 fail-closed；行业分类失败回退存量映射继续合成；`_industry_trend` 强制对齐 `target`；ETF 与同花顺概念新增指数退避重试 |
| P1-7 | Major | `compute_indicators.py` 未排除停牌/零量日且单事务写 5000 条易整批回滚；评分与计划非原子写入 | `jobs/compute_indicators.py`、`jobs/strategy_daily.py`、`infrastructure/db/repository.py` | 已修复：指标作业与策略作业统一过滤停牌/零量并校验 `usable[-1].trade_date == target`；`upsert_indicator_snapshots` 分批（200条）事务提交并单行隔离坏数据；新增 `upsert_strategy_decision_atomic` 原子写入评分与计划 |
| P1-8 | Major | `daily_pipeline.py` 与 `daily_sync.py` 严重分叉 | `scripts/daily_pipeline.py` | 已修复：标记废弃并直接委托至 `scripts/daily_sync.py` 单一权威闭环 |
| P1-9 | Major | 缺少并发互斥锁、持久化审计/断点队列与 CLI 非 0 退出码 | `infrastructure/db/models.py`、`migrations/014_sync_job_audit.sql`、`migrations/versions/0002_sync_job_audit.py`、`jobs/readiness.py`、`jobs/commands.py`、`scripts/compensate.py` | 已按**选项 A**修复：新增 `sync_job_run` / `sync_failed_item` 表与迁移、POSIX `flock` 互斥锁、`evaluate_screener_readiness` 门禁及 `sync-universe`/`compensate`/`daily_sync` 失败非 0 退出码 |
| P1-10 | Major | 首次拉取默认 `400` 自然日偏紧，含停牌股票易不足 250 根有效日线 | `jobs/sync_market_bulk.py`、`jobs/data_compensation.py`、`scripts/daily_sync.py`、`scripts/compensate.py`、`jobs/commands.py` | 已修复：统一将默认首次回看窗口提升至 `540` 自然日（约 350 个交易日） |
| P2-11 | Minor | `sync_market_bulk.py` 批次外层未捕获异常 | `jobs/sync_market_bulk.py` | 已修复：批次外层捕获异常并将整批写入持久化失败队列继续后续批次与重试 |
| P2-12 | Minor | `EastMoneyBoardClient` 每请求新建连接且坏主机无降权 | `infrastructure/providers/eastmoney.py`、`eastmoney_provider.py` | 已修复：复用 `httpx.Client` 连接池 + 粘性健康主机优先 + 失败计数降权 |
| P2-13 | Minor | `data_compensation.py` 跨轮次失败列表混入已恢复标的 | `jobs/data_compensation.py` | 已修复：按 `(scope, code)` 追踪最后失败并在恢复后剔除，最终 `failures` 仅留未解决标的 |

---

## 2. 验证执行状态（如实记录）

1. **定向新增与关联回归测试（已执行，PASS）**：
   - 命令：`.venv/bin/python -m pytest tests/unit/test_sync_reliability.py tests/unit/test_data_compensation.py tests/unit/test_router_policy.py tests/unit/test_universe_and_screener.py -v -p no:cacheprovider`
   - 结果：**`25 passed in 1.31s`**（退出码 `0`），新增 10 项核心场景回归用例全部通过。
2. **全量单元测试套件 `tests/unit/`（已执行，PASS）**：
   - 命令：`.venv/bin/python -m pytest tests/unit/ -q -p no:cacheprovider`
   - 结果：**`193 passed`**（退出码 `0`）。
3. **全量 `tests/` 套件（含既有 contract/integration，如实记录 3 项非本次引入的失败）**：
   - 命令：`.venv/bin/python -m pytest tests -q -p no:cacheprovider`
   - 结果：`293 passed, 3 failed`（退出码 `1`）。3 项失败均与本次同步链路改动无关：
     - `tests/contract/test_mcp_migration.py::test_published_tools_keep_schemas_and_filter_per_credential`（源于工作区先前对 `interfaces/mcp/toolsets/screening.py` 的未提交改动变更了 `get_trend_pool` 入参 schema，不在本次改动范围）；
     - `tests/integration/test_evidence_postgres_archive.py::test_historical_evidence_uses_read_only_transactions`（沙箱内执行本机 `initdb` 权限/环境失败）；
     - `tests/integration/test_market_sector_report.py::test_order_preflight_does_not_create_plan_for_ineligible_fixture`（源于工作区先前对 `market_tools.py` 的未提交改动，不在本次改动范围）。
4. **未执行项**：
   - 真实公网 Baostock / AkShare / PostgreSQL 生产数据库拉取联调、Alembic 生产库迁移演练、GitHub Actions CI：**未执行**。

---

## 3. 三仓库文档同步状态
- `mcp-server-finance-data/README.md`：已同步更新「实盘选股数据入库保障」章节（含主链路闭环、选项 A 备源复权防污染策略、持久化审计队列与退出码语义）。
- `specs/docs/mcp-finance-data梳理/04-配置数据与任务体系.md`：已同步新增 `sync_job_run` / `sync_failed_item` 表说明、`014_sync_job_audit.sql` 迁移记录及实盘选股同步与重试契约。
- `ai-finance-backend` / `ai-finance-frontend`：本次未变更 REST/MCP 对外接口契约，无需修改文档。
