# [Stage 0 工程勘探总结文件] EXPLORE_PACK (`LATEST_EXPLORE.md`)

> **写入引擎**：`GPT`
> **读取引擎**：`GPT`
> **生成时间**：`2026-11-26 20:24:41`

---

## 1. 任务元信息（目标与验收基准）

- **任务标识 (`task_id`)**：`TASK-20261124-SCREENER-V2`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`all`
- **任务目标 (`goal`)**：按11月26日基线重构三仓选股
- **初步验收标准 (`acceptance`)**：待在澄清/设计阶段明确可判定的验收条件
- **附加约束 (`constraints`)**：遵循下方项目核心红线与现有架构分层

---

## 2. 本地多仓真实基线（`CONFIRMED` 事实）

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `092c095` | `4e33b41` | 31 |
| `ai-finance-backend` | `main` | `2b31727` | `7b84c68` | 15 |
| `ai-finance-frontend` | `main` | `adadfc1` | `ee5c3d8` | 4 |
| `specs` | `main` | `78aa64d` | `16ec2bf` | 25 |

---

## 3. 项目架构与核心红线（不可违背约束）

- **职责边界**：`ai-finance-frontend` 只负责展示交互；`ai-finance-backend` 负责用户/工作空间/账户/持仓/交易风控与统一入口；`mcp-server-finance-data` 只负责行情、指标、市场状态与确定性研究数据。
- **鉴权与网络隔离**：浏览器仅经 `/app-api/*` 访问 Backend `/api/v1/*`，严禁直连 MCP 或泄露 MCP 内部密钥；Backend 服务端使用双凭证 + 路径/方法白名单 + fail-closed 调用 MCP REST。
- **数据确定性与时点**：行情/指标/策略必带交易日、截止时间、来源、质量状态与规则版本；缺失或过期数据必须 fail-closed（如 `insufficient_data`），严禁静默填零或伪造结论。
- **归属校验与风控**：用户/工作空间/账户/持仓归属必须由服务端上下文校验，严禁信任客户端传入的 `user_id`/`workspace_id`；不自动下单，不降低硬风控门禁。
- **实施顺序**：跨仓改动按 `mcp-server-finance-data` → `ai-finance-backend` → `ai-finance-frontend` → `specs` 顺序推进。

---

## 4. 本地真实源码与入口勘探证据

### 文件证据: `mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_engine.py` (L481-L513 / 共 1134 行)
```text
481:             breakout_evidence = {
482:                 "breakout_date": dates[idx].isoformat(),
483:                 "breakout_close": float(b_bar.close),
484:                 "prior_high": prior_high,
485:                 "volume_ratio50": b_vr50,
486:                 "amount_ratio20": b_ar20,
487:                 "close_position": b_geom["close_position"],
488:                 "ema_trend_passed": bool(b_ema_ok),
489:             }
490:             break
491: 
492:     event_dates: dict[str, str | None] = {
493:         "platform_start": platform_info.get("start_date"),
494:         "platform_end": platform_info.get("end_date"),
495:         "breakout_date": dates[breakout_idx].isoformat() if breakout_idx is not None else None,
496:         "pullback_date": None,
497:         "stop_fall_date": None,
498:         "restart_date": None,
499:     }
500: 
501:     # 5-group 10-point core scoring (F07/F08: frozen breakout evidence + current trend/RS/volume)
502:     g1 = bool(ema_metrics.get("passed")) and (breakout_idx is None or bool(breakout_evidence.get("ema_trend_passed")))
503:     g2 = bool(cur_adx >= config.min_adx and cur_pdi > cur_mdi and (not config.require_adx_rising or adx_trend["direction"] == "RISING"))
504:     g3 = bool(cur_vr50 >= config.min_volume_ratio and cur_amount_ratio >= config.min_amount_ratio and (cur_liq["avg_amount"] or 0) >= 100_000_000)
505:     g4 = bool(cur_rs20 > config.min_rs_20d and cur_rs60 > config.min_rs_60d)
506:     cur_prior_high = max(float(b.high) for b in bars[-config.breakout_lookback - 1 : -1])
507:     cur_geom = bar_geometry(last)
508:     g5 = bool(
509:         (breakout_idx is not None)
510:         or (cur_close > cur_prior_high and (cur_geom["close_position"] or 0.0) >= config.close_location_min)
511:     )
512:     score_breakdown = [
513:         {"key": "trend_structure", "label": "趋势结构", "passed": g1, "score": 2 if g1 else 0},
```

### 文件证据: `ai-finance-frontend/src/views/IndicatorScreenerView.vue` (L295-L310 / 共 1020 行)
```text
295: async function loadTrendPool(targetDate?: string | Event): Promise<void> {
296:   trendPoolLoading.value = true
297:   trendPoolError.value = ''
298:   try {
299:     const effectiveDate =
300:       typeof targetDate === 'string' && targetDate
301:         ? targetDate
302:         : asOf.value || result.value?.meta?.trade_date || undefined
303:     trendPool.value = await backendApi.marketTrendPool({
304:       date: effectiveDate,
305:       industry: poolRequireIndustry.value,
306:       rs: poolRequireRs.value,
307:       include_rejected: poolIncludeRejected.value,
308:       limit: 100,
309:     })
310:     selectedPoolRow.value =
```

### 文件证据: `ai-finance-backend/app/api/v1/strategy_operations.py` (L355-L375 / 共 480 行)
```text
355: @router.post("/preflight", response_model=StrategyOperationPreflightOut)
356: async def preflight_operation(
357:     payload: StrategyOperationPreflightRequest,
358:     account_id: int | None = None,
359:     user: User = Depends(get_current_user),
360:     session: Session = Depends(get_session),
361: ) -> StrategyOperationPreflightOut:
362:     target_account_id = (
363:         payload.account_id if payload.account_id is not None else account_id
364:     )
365:     # F18: Never default occurred_at to candidate_date midnight (which masks expiration)
366:     effective_occurred_at = payload.occurred_at or datetime.now(ZoneInfo("Asia/Shanghai"))
367:     result = await _evaluate_buy_preflight(
368:         session,
369:         user,
370:         account_id=target_account_id,
371:         stock_code=payload.stock_code.strip(),
372:         candidate_date=payload.candidate_date,
373:         strategy_id=payload.strategy_id,
374:         price=payload.price,
375:         shares=payload.shares,
```


### 勘探总结与补充说明
五组评分仍混用突破日与当前指标。基于本地工作树取证。
