# 证据包（Evidence Bundle）— 选股回测修复、十五五核心板块日K同步至 2026-12-04 与四端 MCP 同步入口交付

- **任务 ID**：`TASK-20261201-BACKTEST-TRADING-DESIGN`
- **更新时间**：2026-12-05 11:36（Asia/Shanghai）
- **交付状态**：选股回测修复、十五五核心板块日K拉取评审修复、`2026-12-04` 收盘数据更新、四端 MCP 同步入口接入、全量测试、服务重启与实时联调全部 `PASS`，已按用户授权推送四业务仓及编排仓 `main` 分支（`review_policy` 仍诚实标注 `AWAITING_INDEPENDENT_NON_AUTHOR_REVIEW`，可供非作者模型事后只读复审）。

---

## 1. 各仓库已推送 `main` 分支提交清单

| 仓库 | 分支 | 推送后 40 位 HEAD SHA | 状态 | 变更摘要 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `4c89a453dfa86ef86a284df7665553ebe9680fe1` | `clean`（已推送） | 选股/回测 PIT 修复 + 十五五核心板块日K 6 项评审修复 + `sync_core_theme_daily_kline` 跨端 MCP 工具 + `X-MCP-Toolsets: all` 修复 + PG 17.11 归档测试修复 |
| `ai-finance-backend` | `main` | `92e5b3ebb87d2ba0e9c6607dca371c950fb0e642` | `clean`（已推送） | 回测 14 表 Alembic 迁移 `0011_backtest_tables`、F01-F12 / D15 / LIVE / BACKFILL 修复与 98 项测试 |
| `ai-finance-frontend` | `main` | `f71a644c7926052a04a0f3813c140b2dbb0b84fe` | `clean`（已推送） | 回测实验台/创建向导/净值曲线/选股详情修复与 `vue-tsc` + Vite 生产构建 |
| `specs` (`ai-finance-assistant`) | `main` | `5d5db22deb36d55d5ad5ae7d95afacc626c76e3c` | `clean`（已推送） | `infra/nginx/finance.conf` 增加 `/.well-known/oauth-protected-resource` 反代（支持 Web MCP OAuth 发现） |
| `ai-finance-investment-assistant` | `main` | 本次提交推送 | 仅提交本任务交付文件 | 同步 `docs/screener/回测数据库设计.sql`、`handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/`、`specs` 子模块指针 |

---

## 2. 十五五核心板块日K拉取任务评审发现与修复

1. **`[P0-SYNC-01]` 核心池为空时越权回退全市场**：`scripts/sync_daily.py` 与 `jobs/data_compensation.py` 在 `list_core_theme_stock_codes()` 为空时未 fail-closed。已修复为显式 fail-closed（返回 `CORE_THEME_POOL_EMPTY` / 空缺口拒绝回退全市场）。
2. **`[P0-SYNC-02]` `sync_meta=True` 污染核心池证券表**：`jobs/sync_daily.py` 原逻辑将全市场 5000+ 只股票写入 `securities`，稀释核心板块覆盖率统计。已修复为仅维护十四核心主题白名单证券。
3. **`[P0-SYNC-03]` Readiness 覆盖率未限定核心主题池**：`jobs/readiness.py` 的 `evaluate_screener_readiness` 未按 `list_core_theme_stock_codes()` 收口。已修复并补齐回归测试。
4. **`[P0-SYNC-04]` `--force` 跳过交易日历刷新**：`scripts/daily_sync.py` 在 `--force` 模式下跳过 `trade_calendar` 更新。已修复为始终确保交易日历最新。
5. **`[P1-SYNC-06]` CLI 入口缺失 `.env` 加载**：`scripts/daily_sync.py` 与 `scripts/sync_daily.py` 补齐 `load_environment_file()`。
6. **`[P0-MCP-05]` 跨端 MCP 同步入口与权限隔离**：
   - 新增 `application/data_ops/core_theme_sync.py` 与 MCP 工具 `sync_core_theme_daily_kline`（scope `finance.market.write`），支持 `background=True`（默认异步返回 `run_id`，避免 ChatGPT/Gemini 网页端 30–60s 超时，配合 `get_data_sync_run` 轮询）、`background=False` 与 `dry_run=True`，POSIX 文件锁互斥防重入。
   - 移除 `infra/dev.local.finance-mcp.plist` 的 `--read-only`，在本地 gitignored `.env` 配置独立 `FINANCE_DATA_AUTH__WRITE_TOKEN`（`ScopedTokenMiddleware` 确保 `READ_TOKEN` 严格只读隐藏写工具，`WRITE_TOKEN` 解锁同步写工具）。
   - 修复 `interfaces/auth/access.py` 将 `X-MCP-Toolsets: all` 误判为字面工具集名导致返回空工具列表的缺陷。
   - 在 `specs/infra/nginx/finance.conf` 新增 `/.well-known/oauth-protected-resource` 反代。

---

## 3. 2026-12-04 收盘数据全量同步证据

执行命令：`FINANCE_DATA_ENV_FILE=mcp-server-finance-data/.env mcp-server-finance-data/.venv/bin/python mcp-server-finance-data/scripts/daily_sync.py --date 2026-12-04`（退出码 `0`，`run_id: daily_sync:2026-12-04:a55ea88f`）：
- **十五五核心板块股票日K**：`430 / 430`（`kline_coverage_ratio: 1.0`，`failed: 0`，`pending_adj_items: 0`）。
- **统一技术指标**：`430 / 430`（`indicator_coverage_ratio: 1.0`，`skipped: 0`）。
- **基准与主要指数**：同步 6/8（含沪深300 `000300.SH` `2026-12-04` 收盘 `4005.7912`）；`000688.SH`（东方财富 push2 限流）与 `932000.CSI`（Baostock 无该指数）已如实记录于 `failures`。
- **ETF 与板块**：25 只 ETF（3250 bars，0 失败）；83 个板块、18 个板块榜单构建完成。
- **策略与就绪门禁**：430 只核心主题股策略评估完成，官方市场状态 `2026-12-04` 已落盘，**Readiness Gate `passed: true`, `failures: []`**。

---

## 4. 自动化测试与构建证据

| 检查项 | 命令 | 退出码 | 结果详情 |
|---|---|---|---|
| MCP 全量测试 | `mcp-server-finance-data/.venv/bin/pytest mcp-server-finance-data/tests -q` | `0` | **363 passed, 0 skipped, 0 failed**（含 macOS Homebrew PostgreSQL 17.11 `LC_ALL=C` 真实归档测试与 `test_core_theme_sync_mcp.py`） |
| Backend 全量测试 | `ai-finance-backend/.venv/bin/pytest ai-finance-backend/tests -q` | `0` | **98 passed, 0 failed**（SQLite `PRAGMA foreign_keys=ON`） |
| Backend PG 迁移 | `alembic -c ai-finance-backend/alembic.ini upgrade head` | `0` | `0008_screener_runs -> 0011_backtest_tables`，`ai_finance_app` 14 张 `backtest_*` 表与 `uq_app_user_id_workspace` 核验通过 |
| Frontend 类型检查与构建 | `npm --prefix ai-finance-frontend run build` | `0` | `vue-tsc --noEmit` 0 错误；Vite 生产打包 `dist/` 成功 |

---

## 5. 服务重启、四端 MCP 联调（6/6）与四仓 E2E（23/23）

执行 `bash ai-finance-investment-assistant/scripts/restart-services.sh`（退出码 `0`）：
- `mcp:8765`、`backend:8770`、`front:5173`、`nginx:8080`（`nginx -t` PASS）、`ngrok:4040`（`https://oxidize-outnumber-upwind.ngrok-free.dev`）全部 **RUNNING**。

### 四端 MCP 同步入口实时联调（`verify_mcp_4clients.py`，6/6 PASS）
1. `GET http://127.0.0.1:8765/readyz`：`ok: true, latest_trade_date: "2026-12-04", expected_trade_date: "2026-12-04"`。
2. **ChatGPT 网页端 / Gemini 网页端**（Nginx `http://127.0.0.1:8080/mcp` ← 公网 ngrok HTTPS）：
   - `READ_TOKEN`：`tools/list` 返回 50 个只读工具，隐藏 `sync_core_theme_daily_kline`。
   - `WRITE_TOKEN`：`tools/list` 返回 59 个工具，包含 `sync_core_theme_daily_kline`；`tools/call(target_date="2026-12-04", dry_run=True)` 返回 `ok: true, pool=430, missing=0, stale=0`。
3. **ChatGPT 桌面端 / Antigravity 桌面端（HTTP 模式）**（`http://127.0.0.1:8765/mcp` + `WRITE_TOKEN`）：`tools/call` 返回 `ok: true, trade_date=2026-12-04, stale=0`。
4. **ChatGPT 桌面端 / Antigravity 桌面端（stdio 模式）**（`mcp-server-finance-data mcp --stdio --toolsets all --list-tools`）：`rc=0, count=57`，包含 `sync_core_theme_daily_kline`。

### 四仓端到端实时接口验收（`verify_4repo_e2e.py`，23/23 PASS）
- `cutoff=2026-12-04`，MCP / Backend / Live PIT Backtest PG 持久化与软归档 / Front Vite / Nginx `/api/` 404 `LEGACY_API_REMOVED` / ngrok 全部通过。

---

## 6. 未执行项与剩余说明

- **未执行项**：未执行 CI/CD、远程生产环境部署、实盘资金/下单操作。
- **独立复审说明**：当前交付已按用户 `/goal` 指令完成本地全量验证并推送 `main`；若需严格满足跨模型独立盲审记录，可由非作者模型（如 Codex/GPT）基于上述 4 仓已推送 `main` SHA 执行只读复审。
