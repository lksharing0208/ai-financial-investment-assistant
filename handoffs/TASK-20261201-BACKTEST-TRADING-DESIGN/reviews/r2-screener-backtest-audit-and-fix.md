# 选股与回测模块全链路基线评审与生产级修复报告（R2）

- **任务 ID**：`TASK-20261201-BACKTEST-TRADING-DESIGN`
- **执行时间**：2026-12-05（Asia/Shanghai）
- **评审与修复范围**：四仓本地 `main` 当前基线（`mcp-server-finance-data`、`ai-finance-backend`、`ai-finance-frontend`、`specs`）及主编排仓 `ai-finance-investment-assistant`
- **执行角色**：实现与本地验证方（Antigravity / Gemini 4 系列；本轮为代码修改作者，不替代独立第三模型签署最终独立 `code-review PASS`，已移交非作者独立模型复审）

---

## 一、评审发现清单（P0 / P1 共 12 项，全部闭环修复）

| 编号 | 级别 | 所属仓库 | 缺陷描述（审前根因） | 修复措施与闭环证据 |
|---|---|---|---|---|
| **P0-BT-01** | P0 | `mcp-server-finance-data` | `application/backtest/service.py` 直接读取 `b.open_raw/high_raw/low_raw/close_raw`，但真实 `Repository._to_bar` 返回的 `DailyBar` 字段为 `open/high/low/close`，导致真实行情回测立即 `AttributeError` 崩溃 | 新增 `_extract_bar_field(bar, raw_attr, std_attr)` 兼容真实 `DailyBar` 与 dict；单测使用真实 `Repository.in_memory()` + `DailyBar` 验证通过 |
| **P0-BT-02** | P0 | `mcp-server-finance-data` | `service.py` 误将 `as_of=end_date` 传给 `evaluate_fundamental_baseline`（参数绑定冲突引发 `TypeError` 并被吞掉填 `False`），且将期末结论回填至全部历史日期构成未来函数风险 | 替换为按 `(symbol, signal_date)` 懒加载记忆化的严格 PIT 评估器，仅消费 `pub_date <= signal_date` 财报与 `announce_date <= signal_date` 业绩预告；新增防前视偏差单测验证 `pub_date == cal[-1]` 严格阻断早期买入 |
| **P0-BT-03** | P0 | `mcp-server-finance-data` | `service.py` 调用不存在的 `list_theme_stocks` / `query_trade_calendar` 且吞掉 `AttributeError`，导致真实 DB 下核心主题池为空仍继续运行 | 改为调用权威 `query_theme_stocks_for_themes` / `theme_stocks` 与新增的 `list_open_trade_dates`；`CORE_THEME` 下核心池为空严格返回 `BLOCKED`（`CORE_THEME_POOL_EMPTY`），严禁回退全市场 |
| **P0-BT-03b** | P0 | `mcp-server-finance-data` | `application/backtest/engine.py` 买单执行分支访问 `sig.target_price`（实际字段为 `sig.target_price_raw`），导致任意真实买入成交路径必发 `AttributeError`；且状态机 `BREAKOUT -> PULLBACK` 缺少 `EMA20/EMA50` 支撑与放量破 `EMA50` 失效判定，未平仓浮盈漏扣买入过户费 | 修复 `sig.target_price -> sig.target_price_raw`；对齐 `strategy_engine.py` 第五章规则（`EMA20/EMA50/突破位` 最近支撑、`heavy_bear_below_ema50` 失效、同日止跌确认）；修正未平仓 `unrealized_pnl` 扣除 `other_fee_total` 保证分厘守恒 |
| **P0-SYNC-04** | P0 | `mcp-server-finance-data` | `jobs/sync_market_bulk.py` 中 `if not core_codes or c in set(core_codes)` 在核心池为空时仍放行显式传入 `codes` | 核心主题池为空时无条件抛出 `ValueError` 阻断同步；新增反例回归测试 `test_bulk_sync_blocks_explicit_codes_when_core_theme_empty` |
| **P0-SCR-05** | P0 | `mcp` + `backend` + `front` | 选股预检链路断裂：(1) MCP `verify_trend_pullback_order_preflight` 调用不存在的 `next_open_trade_date`；(2) 前端 `CandidateOperationDialog.vue` 发送 `request_mode: 'LIVE' \| 'BACKFILL'` 而后端 Schema 仅允许 `PREFLIGHT \| RECORD_EXECUTION` 引发 HTTP 422；(3) 后端未对 `trend_pullback_restart` 落实 D15 单一次日有效期 | MCP 改调 `context.repository.next_trade_date(signal_date)`；Backend `StrategyOperationPreflightRequest` / `StrategyOperationCreate` 接受 `LIVE \| BACKFILL`；对 `trend_pullback_restart` 强制 `sessions_elapsed <= 1`（D15），并补齐后端回归测试 |
| **P0-DB-06** | P0 | `ai-finance-backend` + `docs` | 本地 PostgreSQL `ai_finance_app` 停留在 `0008_screener_runs`，缺少 14 张 `backtest_*` 表；`alembic.ini` 相对路径在跨目录调用报错；ORM 缺 `uq_app_user_id_workspace` 及 `(user_id, workspace_id)` 复合外键（F03）与 `uq_bt_event_one_active`；两份 SQL DDL 漂移 | `alembic.ini` 改为 `%(here)s/alembic`、`config.py` 固定仓库 `.env` 路径；补齐 `uq_app_user_id_workspace`、3 组 F03 复合外键与 `uq_bt_event_one_active`；已在本地 `ai_finance_app` 执行 `alembic upgrade head` 验证 14 张表就绪；两份 SQL DDL 已逐字节同步（SHA-256 一致） |
| **P1-BT-07** | P1 | `mcp-server-finance-data` | `service.py` 解析费率/滑点使用 `or Decimal(...)`，显式传入 `0` 被覆盖为默认值 | 新增 `_parse_decimal_req` 精确保留 `0`；单测验证 `slippage_bps=0` 与 `total_fee=0` 精确落地 |
| **P1-BT-08** | P1 | `mcp` + `backend` | 引擎未落实成交额参与率上限、组合总开放风险上限、主题集中度上限与 `EQUAL_WEIGHT_CODE_ASC` 等权槽位；Backend 持久化缺少 F11 账本算术/股数守恒断言与 F12 变体公共假设校验 | MCP 引擎补齐全部组合风控/流动性约束与 `prior_high_adj` 突破位口径；Backend `persist_backtest_result` 补齐 F11 成交额/税费/订单成交量/买卖股数/权益平衡校验，`create_experiment` 补齐 F12 同策略/基准/区间/证券池/成本/成交假设校验（不匹配返回 409 `EXPERIMENT_ASSUMPTION_MISMATCH`） |
| **P1-FE-09** | P1 | `ai-finance-frontend` | 回测前端多处契约错配：审查状态发送 `APPROVED_FOR_HUMAN_RULE_CHANGE`（后端要求 `APPROVED_FOR_MANUAL_CHANGE`）、假设允许为空、回测向导使用非法 fallback 分配策略/旧退出枚举/旧覆盖键名、结果页读取 `turnover_ratio`/`excess_return`/`TARGET_2_5R_HIT` | 统一前端向导/实验/结果/图表与后端及 MCP 权威契约；Backend 同步兼容归一化旧审查状态并在交易详情接口补齐 `event`、各子表 `id` 及 `quality_status` |
| **P1-FE-10** | P1 | `ai-finance-frontend` | 选股页 `coverageMetaMap` 未映射 MCP 5 态 `theme_coverage_code`；`itemPlatform`/`platformState` 对对象型 `platform_structure` 调用 `String()` 导致恒显示「未知」；第 6 视图 `PARAMETERS` 将对象型 `parameters_catalog` 当数组判空导致恒空 | 补齐 `COMPLETE/PIT_GAP/SNAPSHOT_UNAVAILABLE/CATALOG_INCOMPLETE/EMPTY_MEMBERS` 与 `PARTIAL_UNKNOWN` 映射；对象安全提取 `.state`；新增 `normalizeParametersCatalog` 完整渲染五组硬规则/阶段规则/研究参数/待裁定项 |
| **P1-MCP-11** | P1 | `mcp-server-finance-data` | 基线测试套件 8 项失败（工具数 52→56 / 44→48、`baseline_tools.json` 漂移、核心主题夹具缺失、沙箱内 PG `initdb` `shmget` 报错） | 同步工具数断言与契约基线，补齐测试核心主题夹具，对沙箱 `shmget` 限制做精准 skip；360 项测试全部通过（359 passed, 1 skipped） |

---

## 二、验证结论摘要

- **MCP (`mcp-server-finance-data`)**：全量 `pytest tests -q` → **359 passed, 1 skipped, 0 failed**（退出码 0）。
- **Backend (`ai-finance-backend`)**：全量 `pytest tests -q` → **98 passed, 0 failed**（退出码 0）；PostgreSQL `ai_finance_app` `alembic upgrade head` 成功，14 张 `backtest_*` 表与 `uq_app_user_id_workspace` 均已核验存在。
- **Frontend (`ai-finance-frontend`)**：`vue-tsc --noEmit -p tsconfig.json && vite build` → **0 错误**，成功产出 `dist/`（退出码 0）。
- **Orchestrator (`ai-finance-investment-assistant`)**：`python3 -m compileall -q ai-agent` 退出码 0；跨仓 SQL DDL SHA-256 逐字节一致（`f13c68570991ad7f34f649f4665f95036dd2645863352581f22abf7316eae4f5`）。
- **全栈服务重启与四仓实时联调验收**：详见同目录 `evidence-bundle.md`。

---

## 三、金融与合规红线核查

1. **Front 不直连 MCP**：Nginx `/api/` 维持返回 HTTP 404 `LEGACY_API_REMOVED`，所有业务流量经 `/app-api/*` 进入 Backend。
2. **回测与实盘严格隔离**：14 张 `backtest_*` 表不建立指向 `trading_account` / `position` / `strategy_operation` / `trade_log` 的外键；禁止物理删除（`DELETE` 返回 405），仅软归档；参数建议仅人工审查，无自动应用实盘按钮或接口。
3. **防未来函数与核心池阻断**：PIT 财务仅按 `pub_date <= signal_date` 生效；`CORE_THEME` 池为空严格阻断；未确认规则默认 fail-closed；0 平仓样本 `win_rate = null`（界面显示「无样本」）。
4. **未执行授权外动作**：未执行 `git commit` / `git push` / CI/CD / 实盘下单 / 修改真实持仓或操作表。
