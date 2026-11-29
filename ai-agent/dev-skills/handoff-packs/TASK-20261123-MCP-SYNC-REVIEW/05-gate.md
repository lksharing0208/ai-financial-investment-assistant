# [人工门禁] HUMAN_GATE_PACK (`LATEST_GATE.md`)

## 任务标识 / 项目 / 模块
- **任务标识 (`task_id`)**：`TASK-20261123-MCP-SYNC-REVIEW`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`mcp-server-finance-data`

## 状态
`WAITING_HUMAN`

## requires_human
`true`

## 暂停阶段与原因
- **暂停阶段**：`Stage 5 独立静态审查 (code-review) -> Stage 6 修复收口`
- **触发原因**：审查 `mcp-server-finance-data` 拉取任务、重试机制与实盘选股数据入库链路后，发现 **4 项 Blocker (P0)** 与 **6 项 Major (P1)** 缺陷（详情见 `.agents/handoff-packs/LATEST_FIX.md`），其中 2 项架构/运行策略需人工决策确认后方可修改业务源码。

## 已确认事实
1. 实盘选股硬要求（`screening_v1.0.json` + `strategy_trend-following.json` + `screener.py` + `strategy_daily.py`）：
   - 全市场可交易股票池 ≥ 80% 覆盖率（不足 fail-closed 停产信号）、每只有效日线 ≥ 250 根、完整近 20 日成交额（≥1 亿）、一致前复权因子、当日沪深 300 基准与行业板块指数、当日正式 `market_regime_daily` 快照。
2. 静态代码已定位 4 项 Blocker (P0)：
   - **P0-1**：`daily_sync.py` 未刷新 `securities`（ST/退市/新股）、全市场同步后不自动调用 `run_data_compensation`、关键步骤失败或覆盖率不足仍退出码 `0`。
   - **P0-2**：`quality.py:validate_bar` 使用 UTC 日期误杀北京时间 `00:00–08:00`，且对不复权价硬拦 `>21%` 跳变，导致除权除息日/双创波动/新股合法 K 线被直接丢弃永久缺口。
   - **P0-3**：主源 Baostock 失败回退 AkShare 时，不复权 K 线写 `adj_factor=1.0`，混入 Baostock 历史累计复权因子（如 `1.88`）后导致 `prepare_qfq_bars` 价格腰斩、全部指标崩坏。
   - **P0-4**：`data_compensation.py` 对 `stale`（滞后多日）股票仅补 `target_date` 单日造成中间交易日永久断档；`_reset_router` 未调用 `provider.close()` 无法恢复 Baostock 坏会话；`sync_market_bulk.py` 在交易日历缺失时 `next_trade_date is None` 静默跳过全部股票。

## 待确认问题
1. **问题 1（P0-3 备源复权防污染策略）**：主源 Baostock 失败回退至无独立复权因子的备源（AkShare）时，采用哪种策略？
2. **问题 2（作业持久化状态与调度闭环范围）**：为保证「第三方失败有合理重试机制并保证最终数据入库」，是否同意新增轻量级作业审计/断点表（如 `sync_job_run` + `sync_failed_item`）并在 `daily_sync.py` 内置自动补偿 + 覆盖率门禁 + 非 0 退出码？

## 选项与影响
- **问题 1**：
  - **选项 A（推荐）**：备源（`supports_adj_factor=False`）仅在「通过前一日收盘与当日涨跌幅校验确认未除权」时继承库内前一日 `adj_factor` 入库并标记 `adj_source_pending` 待主源回填校验；若疑似除权或首次无历史因子，则 fail-closed 拒写并留待补偿队列由 Baostock 补齐（零外部新账号成本、绝对不污染前复权价格）。
  - **选项 B**：完全禁止无复权因子源（AkShare）写入个股日线 `stock_kline_daily`，全市场日线仅由 Baostock + 多轮重连/补偿保证入库（最纯粹，但在 Baostock 长时间宕机时无法应急入库）。
  - **选项 C**：接入新的带复权因子付费/Token 数据源（如 Tushare Pro）作为第二主源（需额外提供 Token 与新增 Provider）。
- **问题 2**：
  - **选项 A（推荐）**：新增 Alembic/SQL 迁移与轻量级 `sync_job_run` 审计与失败代码队列 + DB/文件互斥锁 + `daily_sync.py` 末尾自动补偿与就绪覆盖率门禁（未达标返回非 0 退出码，支持调度器二次重跑断点续传）。
  - **选项 B**：不新增数据库表，仅在现有 `data_quality_log` 记录失败并修复代码层重试/重连/补偿逻辑与退出码（改动更小，但缺乏结构化作业状态与精确断点续跑审计）。

## 推荐方案
- 问题 1 选 **A**，问题 2 选 **A**（兼顾零复权污染红线与最终入库 SLA 闭环）。

## 已落盘门禁文件
- `.agents/handoff-packs/LATEST_FIX.md`
- `.agents/handoff-packs/LATEST_GATE.md`

## 人工决策后复制给模型的恢复提示词
```markdown
【确认】
任务标识：TASK-20261123-MCP-SYNC-REVIEW
请直接读取 `.agents/handoff-packs/LATEST_GATE.md` 与 `.agents/handoff-packs/LATEST_FIX.md`：
- 问题 1 决策：<请填写 选项 A / B / C>
- 问题 2 决策：<请填写 选项 A / B>
请作为 Engine G 按确认方案逐项修复 `LATEST_FIX.md` 中的所有 P0/P1/P2 问题，补齐单元测试并执行 pytest 验证，同步更新文档，写入 `.agents/handoff-packs/LATEST_DELIVERY.md` 与 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出复审提示词。
```
