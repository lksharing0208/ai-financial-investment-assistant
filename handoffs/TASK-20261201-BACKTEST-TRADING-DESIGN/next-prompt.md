# Next Hop Relay Prompt（已推送 main 后的可选独立只读复审）

任务 `TASK-20261201-BACKTEST-TRADING-DESIGN` 已完成研发修复、`2026-12-04` 收盘日K同步、四端 MCP 同步入口接入与本地全栈验收，并已按用户授权推送 `main` 分支。如需正式补签非作者独立 Code Review，请由排除 `Gemini 4` / `Claude Opus 5.5` 的只读独立 Reviewer 审阅以下已推送提交：

1. 读取 `ai-finance-investment-assistant/handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/{state.json,evidence-bundle.md}`。
2. 基于已推送 `main` 分支真实提交执行只读 Code Review：
   - `mcp-server-finance-data`: `0e27dd2..4c89a45`
   - `ai-finance-backend`: `b878396..92e5b3e`
   - `ai-finance-frontend`: `9a27153..f71a644`
   - `specs` (`ai-finance-assistant`): `de39ae1..5d5db22`
3. 重点核验：十五五核心板块白名单 fail-closed、MCP 读写 Token 隔离、`sync_core_theme_daily_kline` 异步锁与防重入、Front 禁直连 MCP、回测与实盘台账隔离、零未来函数。
4. 将复审结论写入 `reviews/r3-independent-code-review.md` 并更新 `state.json` 的 `review_policy`。
