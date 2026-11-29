# 【双引擎:审代码】独立代码盲审投喂包 (CODE_REVIEW_PACK)

> **投喂方向**：`Engine G (Gemini 代码实现方)` ➔ `Engine C (ChatGPT 独立红队盲审官)`
> **生成时间**：`2026-11-21 21:39:56`
> **检测到变更文件数**：`37`
> **用法**：本包已由脚本自动采集真实多仓 `git status` 与 `git diff`。直接全选粘贴给 **ChatGPT / Codex** 进行零偏见独立代码审查。

---

## 1. 任务目标与验收判据（审查基准）

- **任务标识 (`task_id`)**：`TASK-DEMO-01`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **涉及模块 (`module`)**：`mcp-server-finance-data,ai-finance-backend`
- **本次改动目标 (`goal`)**：双引擎研发底座独立代码盲审包演示
- **设计参考 (`design`)**：`见任务目标与现有仓库契约`
- **验收标准 (`acceptance`)**：无 Blocker/Major (P0/P1) 缺陷；边界条件、异常路径、权限隔离与三仓契约完全对齐
- **附加说明 (`notes`)**：无

---

## 2. 多仓 Git 基线状态

| 仓库 | 当前分支 | HEAD SHA | 远端/本地 main SHA | 未提交改动文件数 |
|---|---|---|---|---|
| `mcp-server-finance-data` | `main` | `4e33b41` | `4e33b41` | 1 |
| `ai-finance-backend` | `main` | `7b84c68` | `7b84c68` | 13 |
| `ai-finance-frontend` | `main` | `ee5c3d8` | `ee5c3d8` | 12 |
| `specs` | `main` | `16ec2bf` | `16ec2bf` | 11 |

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
M src/mcp_server_finance_data/application/market_data/market_tools.py
```
#### `git diff --stat`
```text
.../application/market_data/market_tools.py        | 85 +++++++++++++++++++---
 1 file changed, 76 insertions(+), 9 deletions(-)
```
#### `git diff`
```diff
diff --git a/src/mcp_server_finance_data/application/market_data/market_tools.py b/src/mcp_server_finance_data/application/market_data/market_tools.py
index 819b10f..31ab4b1 100644
--- a/src/mcp_server_finance_data/application/market_data/market_tools.py
+++ b/src/mcp_server_finance_data/application/market_data/market_tools.py
@@ -1864,7 +1864,13 @@ def get_operation_opportunities(
         for key, value in (strategy_overrides or {}).items()
         if value is not None
     }
-    if overrides:
+    scan_warnings: list[str] = []
+    if not strategy_context.get("available", True):
+        raw_candidates = []
+        calculation_mode = "disabled"
+        if strategy_context.get("availability_reason"):
+            scan_warnings.append(str(strategy_context["availability_reason"]))
+    elif overrides:
         scan = _dynamic_strategy_candidate_pool(
             context,
             target=target,
@@ -1881,7 +1887,8 @@ def get_operation_opportunities(
             indicator_checks_factory=checks_factory,
         )
         raw_candidates = scan["candidates"]
-        calculation_mode = "dynamic_full_scan"
+        calculation_mode = str(scan.get("calculation_mode") or "dynamic_full_scan")
+        scan_warnings.extend(str(item) for item in (scan.get("warnings") or []))
     else:
         raw_candidates = _strategy_candidate_pool(
             context,
@@ -1905,8 +1912,30 @@ def get_operation_opportunities(
             (item.get("industry") or {}).get("sector_code") in admitted_codes
             or (item.get("industry") or {}).get("name") in admitted_names
         )
-    ][: max(1, min(candidate_limit, 30))]
+    ][: max(1, min(candidate_limit, 50))]
     holdings = holdings_payload.get("items") or []
+    market_quality = (decision.get("meta") or {}).get("quality") or {}
+    holdings_quality = holdings_payload.get("data_quality") or {}
+    industry_quality = industry_payload.get("data_quality") or {}
+    merged_warnings = list(
+        dict.fromkeys(
+            [
+                *scan_warnings,
+                *(str(w) for w in (market_quality.get("warnings") or market_quality.get("reasons") or [])),
+                *(str(w) for w in (holdings_payload.get("warnings") or [])),
+                *(str(w) for w in (industry_payload.get("warnings") or [])),
+            ]
+        )
+    )
+    quality_status = (
+        "partial"
+        if calculation_mode in {"disabled", "rule_version_mismatch"}
+        or any(
+            str(q.get("status") or "ok") not in {"ok", ""}
+            for q in (market_quality, holdings_quality, industry_quality)
+        )
+        else "ok"
+    )
     return _json(
         {
             "ok": True,
@@ -1930,8 +1959,8 @@ def get_operation_opportunities(
                 "industry_filtered_candidates": len(filtered),
             },
             "data_quality": {
-                "status": "ok",
-                "warnings": [],
+                "status": quality_status,
+                "warnings": merged_warnings,
                 "sources": [
                     "market_regime_snapshot",
                     "industry_kline_daily",
@@ -2606,7 +2635,7 @@ def _strategy_candidate_pool(
         rule.content_hash, shared_screening_rule.content_hash
     )
     persisted_rule_version = f"tf-{effective_rule_hash[:12]}"
-    hard_limit = max(1, min(limit, 30))
+    hard_limit = max(1, min(limit, 50))
     scores = context.repository.query_strategy_scores(
         trade_date=target,
         rule_version=persisted_rule_version,
@@ -2795,6 +2824,24 @@ def _dynamic_strategy_candidate_pool(
     evaluated = 0
     unknown = 0
     eligible: list[dict] = []
+    pool_rows: dict[str, dict] = {}
+    if evaluator is evaluate_trend_following:
+        try:
+            shared_pool = build_trend_pool(
+                context.repository,
+                trade_date=target,
+                require_industry=None,
+                require_rs=None,
+                limit=0,
+                screening_rule=shared_screening_rule,
+            )
+            pool_rows = {
+                str(item["stock_code"]): item
+                for item in (shared_pool.get("candidates") or [])
+                if item.get("stock_code")
+            }
+        except Exception:  # noqa: BLE001
+            pool_rows = {}
 
     for code in context.repository.codes_with_kline():
         raw = context.repository.query_kline(code, end=target, limit=600)
@@ -2815,7 +2862,20 @@ def _dynamic_strategy_candidate_pool(
             )
             if indicator is None:
                 continue
-            evaluation = evaluator(indicator, bars, config)
+            pool_row = pool_rows.get(code)
+            if evaluator is evaluate_trend_following and pool_row is not None:
+                evaluation = evaluator(
+                    indicator,
+                    bars,
+                    config,
+                    stock_rs_rank=int(pool_row["rs_rank"]) if pool_row.get("rs_rank") is not None else None,
+                    stock_rs_total=int(pool_row["rs_total"]) if pool_row.get("rs_total") is not None else None,
+                    industry_gate_passed=pool_row.get("industry_ok"),
+                    industry_gate_note=str(pool_row.get("industry_note") or ""),
+                    shared_screening_rule=shared_screening_rule,
+                )
+            else:
+                evaluation = evaluator(indicator, bars, config)
             evaluated += 1
         except (ValueError, ArithmeticError):
             unknown += 1
@@ -2930,7 +2990,7 @@ def _dynamic_strategy_candidate_pool(
         reverse=True,
     )
     result = {
-        "candidates": eligible[: max(1, min(limit, 10))],
+        "candidates": eligible[: max(1, min(limit, 50))],
         "evaluated": evaluated,
         "eligible": len(eligible),
         "unknown": unknown,
@@ -3142,7 +3202,7 @@ def get_dashboard_overview(
                 "warnings": trend_board_overview.get("warnings") or [],
             },
             "candidate_forward": _candidate_forward_overview(context),
-            "candidate_limit": max(1, min(candidate_limit, 10)),
+            "candidate_limit": max(1, min(candidate_limit, 50)),
             "holdings": holdings,
             "trend_conditions": {
                 "strategy_id": condition_config.strategy_id,
@@ -3159,9 +3219,16 @@ def get_dashboard_overview(
                     "strong_score": condition_config.strong_score,
                     "min_adx": condition_config.min_adx,
                     "min_volume_ratio": condition_config.min_volume_ratio,
+                    "min_amount_ratio": condition_config.min_amount_ratio,
                     "min_rs_60d": condition_config.min_rs_60d,
+                    "min_rs_20d": condition_config.min_rs_20d,
+                    "close_location_min": condition_config.close_location_min,
                     "atr_stop_multiple": condition_config.atr_stop_multiple,
                     "reward_risk_target": condition_config.reward_risk_target,
+                    "min_reward_risk": condition_config.min_reward_risk,
+                    "adx_direction_lookback": condition_config.adx_direction_lookback,
+                    "adx_direction_flat_tolerance": condition_config.adx_direction_flat_tolerance,
+                    "require_adx_rising": condition_config.require_adx_rising,
                     "breakout_lookback": condition_config.breakout_lookback,
                     "rounding_bottom_lookback": condition_config.rounding_bottom_lookback,
                     "rounding_bottom_min_drawdown": condition_config.rounding_bottom_min_drawdown,
```

### 仓库 `ai-finance-backend` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M app/main.py
 M app/schemas/decision.py
 M app/services/decision_loader.py
 M app/services/mcp_client.py
 M app/services/suggestions.py
 M app/services/trade_decision.py
 M infra/dev.local.finance-backend.plist
 M tests/test_dashboard.py
A  tests/test_indicator_screener.py
M  tests/test_mcp_proxy.py
 M tests/test_suggestions.py
A  tests/test_trend_pullback.py
?? tests/test_screener_runs.py
```
#### `git diff --stat`
```text
app/main.py                           |  15 +
 app/schemas/decision.py               |   6 +
 app/services/decision_loader.py       |  36 ++
 app/services/mcp_client.py            |  27 ++
 app/services/suggestions.py           | 716 +++++++++++++++++++++++++++-------
 app/services/trade_decision.py        |   8 +-
 infra/dev.local.finance-backend.plist |   4 +-
 tests/test_dashboard.py               |  13 +
 tests/test_indicator_screener.py      | 165 ++++++++
 tests/test_mcp_proxy.py               | 133 ++++---
 tests/test_suggestions.py             | 161 ++++++++
 tests/test_trend_pullback.py          |  53 +++
 12 files changed, 1143 insertions(+), 194 deletions(-)
```
#### `git diff`
```diff
diff --git a/app/main.py b/app/main.py
index 5cea884..32f6170 100644
--- a/app/main.py
+++ b/app/main.py
@@ -10,12 +10,14 @@ from contextlib import asynccontextmanager
 
 from fastapi import FastAPI
 from fastapi.middleware.cors import CORSMiddleware
+from sqlalchemy import update
 
 from . import __version__
 from .api.router import api_router
 from .core.bootstrap import ensure_default_workspace
 from .core.config import get_settings
 from .core.db import get_session_factory
+from .models.screener import ScreenerRun
 from .services.auction_scheduler import start_auction_scheduler, stop_auction_scheduler
 
 
@@ -28,6 +30,19 @@ async def lifespan(app: FastAPI):
             ensure_default_workspace(session)
     except Exception:  # noqa: BLE001 - 数据库不可用时也要能起服务（健康检查会如实报 degraded）
         pass
+    try:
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
     scheduler_task, scheduler_stop = start_auction_scheduler()
     try:
         yield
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
diff --git a/app/services/decision_loader.py b/app/services/decision_loader.py
index 0d48ec1..15afaae 100644
--- a/app/services/decision_loader.py
+++ b/app/services/decision_loader.py
@@ -116,6 +116,42 @@ async def load_dashboard(
     decision["candidates"] = overview.get("candidates") or []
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
+        strategy_id = str(trend_conditions.get("strategy_id") or "trend_following")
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
+                "rule_binding_ok": trend_conditions.get("rule_binding_ok"),
+                "parameters": trend_conditions.get("parameters") or {},
+                "conditions": trend_conditions.get("conditions") or [],
+                "config_hash": (decision.get("meta") or {}).get("config_hash"),
+            },
+        }
+    else:
+        decision["strategy_context"] = {}
     return decision
 
 
diff --git a/app/services/mcp_client.py b/app/services/mcp_client.py
index 78ae4ac..5f7535c 100644
--- a/app/services/mcp_client.py
+++ b/app/services/mcp_client.py
@@ -346,3 +346,30 @@ async def fetch_premarket_overview(
     async with httpx.AsyncClient(timeout=120.0) as client:
         return await _post(client, "/api/premarket/overview", body)
 
+
+async def fetch_operation_opportunities(
+    codes: list[str],
+    *,
+    as_of: date | None = None,
+    strategy_id: str = "trend_following",
+    strategy_overrides: dict[str, Any] | None = None,
+    account_size: float = 1_000_000.0,
+    risk_pct: float = 0.01,
+    candidate_limit: int = 20,
+) -> dict:
+    """获取行业准入状态与行业过滤后的最新指标策略候选池。"""
+
+    body: dict[str, Any] = {
+        "codes": codes,
+        "strategy_id": strategy_id,
+        "strategy_overrides": strategy_overrides or {},
+        "account_size": account_size,
+        "risk_pct": risk_pct,
+        "candidate_limit": candidate_limit,
+    }
+    if as_of:
+        body["date"] = as_of.isoformat()
+    async with httpx.AsyncClient(timeout=60.0) as client:
+        return await _post(client, "/api/strategy/opportunities", body)
+
+
diff --git a/app/services/suggestions.py b/app/services/suggestions.py
index 7e7d16b..55d797d 100644
--- a/app/services/suggestions.py
+++ b/app/services/suggestions.py
@@ -8,9 +8,15 @@ from __future__ import annotations
 
 import math
 from datetime import date
+from typing import Any
 
+from .config_service import get_config
 from .decision_loader import load_trade_decision
-from .mcp_client import fetch_stock_dimensions, fetch_watchlist
+from .mcp_client import (
+    fetch_operation_opportunities,
+    fetch_stock_dimensions,
+    fetch_watchlist,
+)
 
 _ACTION_DIRECTION = {
     "hold": "观望",
@@ -57,7 +63,15 @@ def _analysis(item: dict) -> dict:
     }
 
 
-def _strategy_block_reason(strategy: dict | None, *, is_add: bool, can_open: bool, can_add: bool) -> str | None:
+def _strategy_block_reason(
+    strategy: dict | None,
+    *,
+    is_add: bool,
+    can_open: bool,
+    can_add: bool,
+    industry_admitted: bool | None = None,
+    industry_name: str | None = None,
+) -> str | None:
     if strategy is None or strategy.get("status") != "ok":
         return "缺少统一策略评分与计划"
     if strategy.get("signal") != "BREAKOUT":
@@ -68,6 +82,9 @@ def _strategy_block_reason(strategy: dict | None, *, is_add: bool, can_open: boo
         return "统一策略存在失败条件：" + "；".join(strategy["failures"][:3])
     if strategy.get("missing"):
         return "统一策略关键证据缺失：" + "、".join(strategy["missing"][:5])
+    if industry_admitted is False:
+        label = industry_name or "所属行业"
+        return f"行业准入未通过：{label} 未同时满足收盘 > EMA50 且 20 日超额收益为正"
     if is_add and not can_add:
         return "当前交易模式不允许加仓"
     if not is_add and not can_open:
@@ -75,6 +92,91 @@ def _strategy_block_reason(strategy: dict | None, *, is_add: bool, can_open: boo
     return None
 
 
+def _normalize_strategy_context(
+    raw_context: dict[str, Any] | None,
+    *,
+    fallback_strategy: dict[str, Any] | None = None,
+    active_strategy_id: str = "trend_following",
+    config_hash: str | None = None,
+) -> dict[str, Any]:
+    if isinstance(raw_context, dict) and raw_context:
+        if isinstance(raw_context.get("active"), dict):
+            return raw_context
+        return {
+            **raw_context,
+            "active_strategy_id": raw_context.get("strategy_id") or active_strategy_id,
+            "active": raw_context,
+        }
+    strategy_id = (
+        str((fallback_strategy or {}).get("strategy_id") or active_strategy_id)
+    )
+    rule_version = (fallback_strategy or {}).get("rule_version")
+    rule_hash = (fallback_strategy or {}).get("rule_hash")
+    active = {
+        "strategy_id": strategy_id,
+        "strategy_name": (
+            "趋势回踩再启动"
+            if strategy_id == "trend_pullback_restart"
+            else "趋势跟随突破"
+        ),
+        "rule_version": rule_version,
+        "effective_rule_version": rule_version,
+        "rule_hash": rule_hash,
+        "effective_rule_hash": rule_hash,
+        "config_hash": (fallback_strategy or {}).get("config_hash") or config_hash,
+        "shared_screening_version": (
+            ((fallback_strategy or {}).get("rule_parameters") or {}).get(
+                "shared_screening_version", "screening-v1.0"
+            )
+        ),
+    }
+    return {
+        "active_strategy_id": strategy_id,
+        "active": active,
+    }
+
+
+def _candidate_decision_from_opportunity(item: dict[str, Any]) -> dict[str, Any]:
+    levels = dict(item.get("levels") or {})
+    plan = item.get("trade_plan") or {}
+    if not levels and plan:
+        levels = {
+            k: v
+            for k, v in {
+                "buy1": plan.get("entry_price"),
+                "risk": plan.get("initial_stop_price") or plan.get("stop_loss_price"),
+                "sell1": plan.get("take_profit_price"),
+                "trailing": plan.get("trailing_stop_price"),
+            }.items()
+            if v is not None
+        }
+    failures = list(item.get("failures") or [])
+    missing = list(item.get("missing") or [])
+    return {
+        "status": "missing" if missing else "ok",
+        "plan_id": item.get("plan_id"),
+        "strategy_id": item.get("strategy_id") or "trend_following",
+        "rule_version": item.get("rule_version"),
+        "strategy_rule_version": item.get("strategy_rule_version"),
+        "rule_hash": item.get("rule_hash"),
+        "strategy_rule_hash": item.get("strategy_rule_hash"),
+        "shared_screening_rule_version": item.get("shared_screening_rule_version"),
+        "shared_screening_rule_hash": item.get("shared_screening_rule_hash"),
+        "rule_parameters": item.get("rule_parameters") or {},
+        "trade_date": item.get("trade_date"),
+        "signal": item.get("signal"),
+        "eligible": bool(item.get("eligible")),
+        "score": item.get("score"),
+        "grade": item.get("grade"),
+        "evidence": item.get("evidence") or {},
+        "patterns": item.get("patterns") or {},
+        "failures": failures,
+        "missing": missing,
+        "levels": levels,
+        "reward_risk": item.get("reward_risk"),
+    }
+
+
 def _merge_quality(*payloads: dict) -> dict:
     rank = {"ok": 0, "partial": 1, "stale": 2, "unavailable": 3, "failed": 4, "conflict": 4}
     statuses = [str(item.get("status") or "unavailable") for item in payloads if item]
@@ -124,6 +226,65 @@ async def build_suggestions(
     position_actions = decision.get("position_actions") or []
     position_codes = [item["stock_code"] for item in position_actions if item.get("stock_code")]
 
+    active_strategy_id = "trend_following"
+    strategy_overrides: dict[str, Any] = {}
+    if session is not None and hasattr(session, "execute"):
+        try:
+            cfg_snapshot = get_config(
+                session, workspace_id=workspace_id, account_id=account_id
+            )
+            cfg_values = cfg_snapshot.get("values") or {}
+            active_strategy_id = str(
+                cfg_values.get("active_strategy_id") or "trend_following"
+            )
+            raw_overrides = cfg_values.get("strategy_overrides") or {}
+            if isinstance(raw_overrides, dict):
+                scoped = raw_overrides.get(active_strategy_id)
+                strategy_overrides = (
+                    scoped if isinstance(scoped, dict) else raw_overrides
+                )
+        except Exception:  # noqa: BLE001
+            active_strategy_id = "trend_following"
+            strategy_overrides = {}
+
+    opportunities_payload: dict[str, Any] = {}
+    try:
+        opportunities_payload = await fetch_operation_opportunities(
+            position_codes,
+            as_of=as_of,
+            strategy_id=active_strategy_id,
+            strategy_overrides=strategy_overrides,
+            account_size=equity,
+            risk_pct=risk_pct,
+            candidate_limit=30,
+        )
+    except Exception as exc:  # noqa: BLE001 - 机会池降级不阻断持仓与关注清单建议
+        if session is not None:
+            warnings.append(f"行业准入与策略机会池未加载：{exc}")
+
+    admitted_industries: list[dict[str, Any]] = list(
+        opportunities_payload.get("admitted_industries") or []
+    )
+    admitted_sector_codes = {
+        str(item.get("sector_code"))
+        for item in admitted_industries
+        if item.get("sector_code")
+    }
+    admitted_sector_names = {
+        str(item.get("sector_name"))
+        for item in admitted_industries
+        if item.get("sector_name")
+    }
+    has_industry_admission_context = "admitted_industries" in opportunities_payload
+    opportunity_holdings_by_code = {
+        str(item.get("stock_code")): item
+        for item in (opportunities_payload.get("holdings") or [])
+        if item.get("stock_code")
+    }
+    opportunity_candidates = list(
+        opportunities_payload.get("candidate_items") or []
+    )
+
     watchlist_rows: list[dict] = []
     try:
         watchlist_payload = await fetch_watchlist(as_of=as_of)
@@ -154,65 +315,126 @@ async def build_suggestions(
 
     held_codes = set(position_codes)
     items: list[dict] = []
+    holding_items: list[dict] = []
+    candidate_items: list[dict] = []
 
     for action in position_actions:
-        analyzed = analysis_by_code.get(action["stock_code"]) or {}
+        code = action["stock_code"]
+        analyzed = (
+            analysis_by_code.get(code)
+            or opportunity_holdings_by_code.get(code)
+            or {}
+        )
         advice = analyzed.get("advice") or {}
         trade_action = _POSITION_TRADE_ACTION.get(action["action"])
         current_price = action.get("current_price")
-        quantity = action.get("quantity")
+        raw_quantity = action.get("quantity")
+        total_shares = (
+            int(action["shares"])
+            if action.get("shares") is not None
+            else (int(raw_quantity) if raw_quantity is not None else 0)
+        )
+        avail_shares = (
+            int(action["available_shares"])
+            if action.get("available_shares") is not None
+            else total_shares
+        )
         stop = action.get("suggested_stop") or action.get("current_stop")
         submit_item = None
-        if trade_action and current_price and quantity:
-            submit_item = {
-                "stock_code": action["stock_code"],
-                "action": trade_action,
-                "price": current_price,
-                "shares": quantity,
-                "planned_stop": None if trade_action == "exit" else stop,
-                "planned_price": current_price,
-                "followed_plan": True,
-                "note": f"来自持仓建议：{action['action_label']}",
-            }
-        items.append(
-            {
-                "key": f"position:{action['position_id']}",
-                "source": "position",
-                "relation": "holding",
-                "stock_code": action["stock_code"],
-                "stock_name": action["stock_name"],
-                "direction": _ACTION_DIRECTION.get(action["action"], "观望"),
-                "action_code": action["action"],
-                "direction_code": trade_action,
-                "summary": action["reason"],
-                "confidence": advice.get("confidence"),
-                "conditions": advice.get("conditions") or [],
-                "invalidation": [
-                    action["invalidation"],
-                    *(advice.get("invalidation") or []),
-                ],
-                "position_hint": advice.get("position_hint"),
-                "risk_check": {
-                    "status": "ok" if action["urgency"] != "now" else "warn",
-                    "reading": action["action_label"],
-                },
-                "entry": current_price,
-                "suggested_price": current_price,
-                "price_basis": "当前价（持仓动作）",
-                "stop": stop,
-                "target": analyzed.get("target") if trade_action != "exit" else None,
-                "shares": quantity,
-                "trade_action": trade_action,
-                "submit_item": submit_item,
-                "blocked_reason": None if submit_item else "该动作是持仓管理提示，不需要录入成交",
-                "target_strategy": None,
-                "rr_ratio": analyzed.get("rr_ratio"),
-                "priority": action["priority"],
-                "warnings": action["warnings"],
-                "strategy_decision": action.get("strategy_decision"),
-                "analysis": _analysis(analyzed) if analyzed else None,
-            }
+        t1_blocked_reason: str | None = None
+        exec_quantity = raw_quantity
+        if trade_action and current_price and raw_quantity:
+            if avail_shares <= 0:
+                t1_blocked_reason = (
+                    "受 A 股 T+1 限制，今日可卖股数为 0，暂不可录入减仓/卖出"
+                )
+                exec_quantity = 0
+            else:
+                if trade_action == "exit":
+                    exec_quantity = min(int(raw_quantity), avail_shares)
+                else:
+                    capped = min(int(raw_quantity), avail_shares)
+                    exec_quantity = (capped // 100) * 100
+                if exec_quantity <= 0:
+                    t1_blocked_reason = (
+                        f"受 A 股 T+1 限制，当前可卖 {avail_shares} 股不足一手（100 股）"
+                    )
+                else:
+                    submit_item = {
+                        "stock_code": code,
+                        "action": trade_action,
+                        "price": current_price,
+                        "shares": exec_quantity,
+                        "planned_stop": None if trade_action == "exit" else stop,
+                        "planned_price": current_price,
+                        "followed_plan": True,
+                        "note": f"来自持仓建议：{action['action_label']}",
+                    }
+        indicator_snap = (
+            analyzed.get("indicator_snapshot")
+            or action.get("indicator")
+        )
+        strategy_dec = (
+            action.get("strategy_decision")
+            or analyzed.get("strategy_decision")
         )
+        holding_payload = {
+            "key": f"position:{action['position_id']}",
+            "source": "position",
+            "relation": "holding",
+            "stock_code": code,
+            "stock_name": action.get("stock_name") or analyzed.get("stock_name"),
+            "industry": action.get("industry") or analyzed.get("industry_name"),
+            "stage": action.get("stage"),
+            "direction": _ACTION_DIRECTION.get(action["action"], "观望"),
+            "action_code": action["action"],
+            "direction_code": trade_action,
+            "reason": action["reason"],
+            "summary": action["reason"],
+            "confidence": advice.get("confidence"),
+            "conditions": advice.get("conditions") or [],
+            "invalidation": [
+                action["invalidation"],
+                *(advice.get("invalidation") or []),
+            ],
+            "position_hint": advice.get("position_hint"),
+            "risk_check": {
+                "status": "ok" if action["urgency"] != "now" else "warn",
+                "reading": action["action_label"],
+            },
+            "current_price": current_price,
+            "entry_price": action.get("entry_price"),
+            "entry": current_price,
+            "suggested_price": current_price,
+            "price_basis": "当前价（持仓动作）",
+            "stop": stop,
+            "current_stop": action.get("current_stop"),
+            "suggested_stop": action.get("suggested_stop"),
+            "r_multiple": action.get("r_multiple"),
+            "target": analyzed.get("target") if trade_action != "exit" else None,
+            "shares": total_shares if total_shares else raw_quantity,
+            "available_shares": avail_shares,
+            "quantity": exec_quantity,
+            "trade_action": trade_action,
+            "submit_item": submit_item,
+            "blocked_reason": (
+                None
+                if submit_item
+                else (
+                    t1_blocked_reason
+                    or "该动作是持仓管理提示，不需要录入成交"
+                )
+            ),
+            "target_strategy": (strategy_dec or {}).get("strategy_id"),
+            "rr_ratio": analyzed.get("rr_ratio"),
+            "priority": action["priority"],
+            "warnings": action["warnings"],
+            "indicator": indicator_snap,
+            "strategy_decision": strategy_dec,
+            "analysis": _analysis(analyzed) if analyzed else None,
+        }
+        items.append(holding_payload)
+        holding_items.append(holding_payload)
 
     watchlist_rows = sorted(
         watchlist_rows,
@@ -251,34 +473,93 @@ async def build_suggestions(
         if industry:
             industry_counts[industry] = industry_counts.get(industry, 0) + 1
 
-    for row in watchlist_rows:
-        code = row.get("item_code")
-        analyzed = analysis_by_code.get(code) or {}
+    seen_candidate_codes: set[str] = set()
+
+    def _evaluate_and_append_candidate(
+        *,
+        code: str,
+        stock_name: str | None,
+        source: str,
+        relation: str,
+        industry_name: str,
+        industry_code: str | None,
+        industry_admitted: bool | None,
+        strategy: dict[str, Any] | None,
+        indicator_snap: dict[str, Any] | None,
+        analyzed: dict[str, Any],
+        trade_plan: dict[str, Any] | None = None,
+    ) -> None:
+        nonlocal proposed_new_positions, proposed_market_value, proposed_open_risk
+        if not code or code in seen_candidate_codes:
+            return
+        seen_candidate_codes.add(code)
+
         advice = analyzed.get("advice") or {}
-        strategy = analyzed.get("strategy_decision")
         strategy_rr = (
             float(strategy["reward_risk"])
             if strategy and strategy.get("reward_risk") is not None
-            else None
+            else (
+                float(analyzed["rr_ratio"])
+                if analyzed.get("rr_ratio") is not None
+                else None
+            )
         )
         rr_ok = strategy_rr is not None and strategy_rr >= min_rr_ratio
-        risk = analyzed.get("risk_position") or {}
+        risk_pos = analyzed.get("risk_position") or {}
         levels = (strategy or {}).get("levels") or analyzed.get("levels") or {}
-        action = "突破跟进" if strategy and strategy.get("eligible") else "观望"
+        plan_obj = trade_plan or {}
+        action_label = "突破跟进" if strategy and strategy.get("eligible") else "观望"
         is_add = code in held_codes
-        trade_action = "add" if is_add else "open" if action == "突破跟进" else None
-        target = levels.get("sell1")
-        suggested = levels.get("buy1") or risk.get("entry")
-        price_basis = "统一策略收盘入场参考" if levels.get("buy1") else "计划参考价"
-        stop = levels.get("risk") or risk.get("stop")
-        shares = risk.get("shares")
+        trade_action = (
+            "add" if is_add else "open" if action_label == "突破跟进" else None
+        )
+        target = (
+            levels.get("sell1")
+            or plan_obj.get("take_profit_price")
+            or analyzed.get("target")
+        )
+        suggested = (
+            levels.get("buy1")
+            or plan_obj.get("entry_price")
+            or risk_pos.get("entry")
+        )
+        price_basis = (
+            "统一策略收盘入场参考"
+            if (levels.get("buy1") or plan_obj.get("entry_price"))
+            else "计划参考价"
+        )
+        stop = (
+            levels.get("risk")
+            or plan_obj.get("initial_stop_price")
+            or plan_obj.get("stop_loss_price")
+            or risk_pos.get("stop")
+        )
+        entry_cap = plan_obj.get("entry_cap")
+        if (
+            entry_cap is None
+            and indicator_snap
+            and indicator_snap.get("close") is not None
+            and indicator_snap.get("atr14") is not None
+        ):
+            entry_cap = round(
+                float(indicator_snap["close"]) + 0.5 * float(indicator_snap["atr14"]),
+                4,
+            )
+        trailing_stop = (
+            plan_obj.get("trailing_stop_price")
+            or levels.get("trailing")
+            or ((strategy or {}).get("evidence") or {}).get("trailing_stop_price")
+        )
+        shares = risk_pos.get("shares")
         cap_pct = (
             max_single_name_pct_b
-            if (code or "").startswith(("300", "301", "688", "689"))
+            if code.startswith(("300", "301", "688", "689"))
             else max_single_name_pct_a
         )
-        if suggested and stop and suggested > stop:
-            shares = _shares(equity, risk_pct, float(suggested), float(stop), cap_pct)
+        if suggested and stop and float(suggested) > float(stop):
+            shares = _shares(
+                equity, risk_pct, float(suggested), float(stop), cap_pct
+            )
 
         submit_item = None
         blocked_reason = _strategy_block_reason(
@@ -286,6 +567,8 @@ async def build_suggestions(
             is_add=is_add,
             can_open=can_open,
             can_add=can_add,
+            industry_admitted=industry_admitted,
+            industry_name=industry_name,
         )
         if blocked_reason is None and not rr_ok:
             blocked_reason = (
@@ -293,23 +576,41 @@ async def build_suggestions(
                 if strategy_rr is not None
                 else "缺少盈亏比数据，暂不录入"
             )
-        if blocked_reason is None and risk.get("status") != "ok":
-            blocked_reason = risk.get("reading") or "风控未通过，无法计算可执行仓位"
+        if (
+            blocked_reason is None
+            and risk_pos
+            and risk_pos.get("status") not in {None, "ok"}
+        ):
+            blocked_reason = (
+                risk_pos.get("reading") or "风控未通过，无法计算可执行仓位"
+            )
         if blocked_reason is None and (not suggested or not stop or not shares):
             blocked_reason = "缺少有效建议价、止损价或股数"
         if blocked_reason is None and not is_add and (
             proposed_new_positions >= remaining_new_positions
             or remaining_new_positions <= 0
         ):
-            blocked_reason = f"今日新增持仓名额已用完（上限 {remaining_new_positions} 笔）"
-        industry = analyzed.get("industry_name") or row.get("industry_name") or "未分类"
-        if blocked_reason is None and industry_counts.get(industry, 0) >= max_same_industry:
-            blocked_reason = f"行业 {industry} 已达到 {max_same_industry} 只上限"
+            blocked_reason = (
+                f"今日新增持仓名额已用完（上限 {remaining_new_positions} 笔）"
+            )
+        if (
+            blocked_reason is None
+            and industry_counts.get(industry_name, 0) >= max_same_industry
+        ):
+            blocked_reason = (
+                f"行业 {industry_name} 已达到 {max_same_industry} 只上限"
+            )
 
-        per_share_risk = float(suggested) - float(stop) if suggested and stop else 0.0
+        per_share_risk = (
+            float(suggested) - float(stop) if suggested and stop else 0.0
+        )
         if blocked_reason is None and per_share_risk > 0:
-            available_value = max(0.0, remaining_market_value - proposed_market_value)
-            available_risk = max(0.0, remaining_open_risk - proposed_open_risk)
+            available_value = max(
+                0.0, remaining_market_value - proposed_market_value
+            )
+            available_risk = max(
+                0.0, remaining_open_risk - proposed_open_risk
+            )
             by_value = math.floor(available_value / float(suggested) / 100) * 100
             by_risk = math.floor(available_risk / per_share_risk / 100) * 100
             shares = min(int(shares), by_value, by_risk)
@@ -318,6 +619,16 @@ async def build_suggestions(
 
         if blocked_reason is None:
             trade_action = "add" if is_add else "open"
+            strategy_id_val = (
+                strategy.get("strategy_id") if strategy else active_strategy_id
+            )
+            buy_type_val = (
+                "pullback"
+                if strategy_id_val == "trend_pullback_restart"
+                else "breakout"
+                if action_label == "突破跟进"
+                else "pullback"
+            )
             submit_item = {
                 "stock_code": code,
                 "action": trade_action,
@@ -326,11 +637,7 @@ async def build_suggestions(
                 "planned_stop": stop,
                 "planned_price": suggested,
                 "followed_plan": True,
-                "buy_type": (
-                    "breakout"
-                    if action == "突破跟进"
-                    else "pullback"
-                ),
+                "buy_type": buy_type_val,
                 "entry_score": (
                     int(round(float(strategy["score"])))
                     if strategy and strategy.get("score") is not None
@@ -353,64 +660,195 @@ async def build_suggestions(
             proposed_market_value += float(suggested) * int(shares)
             proposed_open_risk += per_share_risk * int(shares)
             if not is_add:
-                industry_counts[industry] = industry_counts.get(industry, 0) + 1
+                industry_counts[industry_name] = (
+                    industry_counts.get(industry_name, 0) + 1
+                )
         else:
             trade_action = None
-        items.append(
-            {
-                "key": f"watch:{code}",
-                "source": "watchlist",
-                "relation": "watchlist",
-                "stock_code": code,
-                "stock_name": analyzed.get("stock_name") or row.get("item_name"),
-                "direction": action,
-                "action_code": action,
-                "direction_code": trade_action,
-                "summary": (
-                    advice.get("summary")
-                    or (strategy or {}).get("reason")
-                    or (analyzed.get("summary") or {}).get("reading")
+
+        key_prefix = "watch" if source == "watchlist" else "candidate"
+        candidate_payload = {
+            "key": f"{key_prefix}:{code}",
+            "source": source,
+            "relation": relation,
+            "stock_code": code,
+            "stock_name": stock_name,
+            "industry": industry_name,
+            "industry_sector_code": industry_code,
+            "industry_admitted": industry_admitted,
+            "direction": action_label,
+            "action_code": action_label,
+            "direction_code": trade_action,
+            "summary": (
+                advice.get("summary")
+                or (strategy or {}).get("reason")
+                or (analyzed.get("summary") or {}).get("reading")
+                or (
+                    f"策略分 {(strategy or {}).get('score')}/10（{(strategy or {}).get('grade') or '—'}），收盘突破确认"
+                    if strategy and strategy.get("eligible")
+                    else "等待趋势突破确认"
+                )
+            ),
+            "confidence": advice.get("confidence"),
+            "conditions": advice.get("conditions") or [],
+            "invalidation": advice.get("invalidation") or (
+                [f"跌破初始止损 {float(stop):.2f}"] if stop else []
+            ),
+            "position_hint": advice.get("position_hint"),
+            "risk_check": {
+                "status": "ok" if submit_item else "warn",
+                "reading": (
+                    (risk_pos.get("reading") or "通过组合风控与市场门禁复核")
+                    if submit_item
+                    else blocked_reason
                 ),
-                "confidence": advice.get("confidence"),
-                "conditions": advice.get("conditions") or [],
-                "invalidation": advice.get("invalidation") or [],
-                "position_hint": advice.get("position_hint"),
-                "risk_check": {
-                    "status": "ok" if submit_item else "warn",
-                    "reading": risk.get("reading") if submit_item else blocked_reason,
-                },
-                "entry": suggested or risk.get("entry"),
-                "suggested_price": suggested,
-                "price_basis": price_basis,
-                "stop": stop,
-                "target": target,
-                "shares": shares,
-                "trade_action": trade_action,
-                "submit_item": submit_item,
-                "blocked_reason": blocked_reason,
-                "target_strategy": strategy.get("strategy_id") if strategy else None,
-                "rr_ratio": strategy_rr,
-                "priority": 60 if submit_item else 30,
-                "warnings": [
-                    *(analyzed.get("warnings") or []),
-                    *((strategy or {}).get("failures") or []),
-                    *((strategy or {}).get("missing") or []),
-                ],
-                "strategy_decision": strategy or {
-                    "status": "missing",
-                    "reason": "统一策略结果缺失",
-                },
-                "analysis": _analysis(analyzed),
-                "data_quality": analyzed.get("indicator_snapshot") and {
-                    "status": (analyzed.get("indicator_snapshot") or {}).get("status"),
-                    "trade_date": (analyzed.get("indicator_snapshot") or {}).get("trade_date"),
-                },
-            }
+            },
+            "entry": suggested or risk_pos.get("entry"),
+            "suggested_price": suggested,
+            "entry_cap": entry_cap,
+            "price_basis": price_basis,
+            "stop": stop,
+            "target": target,
+            "trailing_stop": trailing_stop,
+            "shares": shares,
+            "trade_action": trade_action,
+            "submit_item": submit_item,
+            "blocked_reason": blocked_reason,
+            "target_strategy": strategy.get("strategy_id") if strategy else None,
+            "plan_id": (strategy or {}).get

... [Diff 已截断，原 diff 共 65920 字符；可按模块通过 --repo ai-finance-backend 单独导出]
```

### 仓库 `ai-finance-frontend` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M src/api/backend.ts
 M src/api/types.ts
M  src/components/CandidateOperationDialog.vue
M  src/components/PullbackCandidatePool.vue
M  src/components/TrendBoardCandidatePool.vue
 M src/views/IndicatorScreenerView.vue
A  src/views/IndicatorTradeView.vue
 M src/views/SuggestionsView.vue
A  src/views/TrendBoardsView.vue
A  src/views/TrendConditionsView.vue
?? src/components/ScreenerRunWorkspace.vue
?? src/components/screener/
```
#### `git diff --stat`
```text
src/api/backend.ts                          |  45 +-
 src/api/types.ts                            |  16 +
 src/components/CandidateOperationDialog.vue | 493 ++++++++++++++++++---
 src/components/PullbackCandidatePool.vue    | 526 +++++++++++++++++++++-
 src/components/TrendBoardCandidatePool.vue  | 128 +++++-
 src/views/IndicatorScreenerView.vue         | 661 +++++++++++++++++++++++-----
 src/views/IndicatorTradeView.vue            | 571 ++++++++++++++++++++++++
 src/views/SuggestionsView.vue               | 440 ++++++++++++++----
 src/views/TrendBoardsView.vue               | 391 ++++++++++++++++
 src/views/TrendConditionsView.vue           | 570 ++++++++++++++++++++++++
 10 files changed, 3539 insertions(+), 302 deletions(-)
```
#### `git diff`
```diff
diff --git a/src/api/backend.ts b/src/api/backend.ts
index 411bbc2..a3078e9 100644
--- a/src/api/backend.ts
+++ b/src/api/backend.ts
@@ -232,16 +232,23 @@ export interface ConfigResponse {
 
 export interface SuggestionItem {
   key: string
-  source: 'position' | 'watchlist' | string
-  relation: 'holding' | 'watchlist' | string
+  source: 'position' | 'watchlist' | 'strategy_pool' | string
+  relation: 'holding' | 'watchlist' | 'candidate' | string
   stock_code: string
   stock_name: string | null
   industry?: string | null
+  industry_sector_code?: string | null
+  industry_admitted?: boolean | null
+  stage?: string | null
   reason?: string | null
   current_price?: number | null
   entry_price?: number | null
+  current_stop?: number | null
+  suggested_stop?: number | null
+  r_multiple?: number | null
   available_shares?: number | null
-  indicator?: { rs_20d?: number | null; volume_ratio20?: number | null; amount_ratio20?: number | null }
+  quantity?: number | null
+  indicator?: IndicatorSnapshotDetail | null
   direction: string
   action_code: string | null
   summary: string
@@ -251,14 +258,20 @@ export interface SuggestionItem {
   position_hint: string | null
   risk_check: { status: string | null; reading: string | null }
   entry: number | null
+  entry_cap?: number | null
   stop: number | null
   target: number | null
+  trailing_stop?: number | null
   shares: number | null
   trade_action: 'open' | 'add' | 'reduce' | 'exit' | null
   submit_item: SubmissionItem | null
   blocked_reason: string | null
   target_strategy: string | null
+  plan_id?: string | null
+  rule_version?: string | null
+  rule_hash?: string | null
   strategy_decision?: UnifiedStrategyDecision
+  trade_plan?: Record<string, unknown> | null
   rr_ratio?: number | null
   suggested_price: number | null
   price_basis: string | null
@@ -315,10 +328,32 @@ export interface SuggestionsResponse {
   }
   items: SuggestionItem[]
   warnings: string[]
-  strategy_context?: { active?: { strategy_name?: string; config_hash?: string; rule_version?: string } }
+  strategy_context?: {
+    active_strategy_id?: string
+    active?: {
+      strategy_id?: string
+      strategy_name?: string
+      config_hash?: string
+      rule_version?: string
+      effective_rule_version?: string
+      strategy_rule_version?: string
+      rule_hash?: string
+      effective_rule_hash?: string
+      shared_screening_version?: string
+      shared_screening_rule_version?: string
+      shared_screening_rule_hash?: string
+    }
+  }
   holding_items?: HoldingSuggestion[]
   candidate_items?: CandidateSuggestion[]
-  admitted_industries?: Array<{ sector_code: string; sector_name: string; return_20d?: number | null; excess_20d?: number | null }>
+  admitted_industries?: Array<{
+    sector_code: string
+    sector_name: string
+    return_20d?: number | null
+    excess_20d?: number | null
+    above_ema50?: boolean | null
+    admitted?: boolean
+  }>
 }
 
 export type CandidateSuggestion = SuggestionItem
diff --git a/src/api/types.ts b/src/api/types.ts
index 915f49c..1745660 100644
--- a/src/api/types.ts
+++ b/src/api/types.ts
@@ -464,7 +464,11 @@ export interface DashboardCandidate {
   failures: string[]
   missing: string[]
   rule_version: string
+  strategy_rule_version?: string
   rule_hash: string
+  strategy_rule_hash?: string
+  shared_screening_rule_version?: string
+  shared_screening_rule_hash?: string
   plan_id: string | null
   levels: Record<string, number>
   reward_risk: number | null
@@ -608,6 +612,18 @@ export interface DashboardResponse extends TradeDecision {
     decision?: Record<string, unknown>
   }
   candidates: DashboardCandidate[]
+  trend_conditions?: {
+    strategy_id?: string
+    rule_version?: string
+    strategy_rule_version?: string
+    rule_hash?: string
+    strategy_rule_hash?: string
+    rule_binding_ok?: boolean
+    shared_screening_rule_hash?: string
+    shared_screening_rule_version?: string
+    parameters?: Record<string, unknown>
+    conditions?: TrendCondition[]
+  }
   /** Optional Dashboard extensions; not guaranteed by the current Backend response schema. */
   industry_trend_candidates?: TrendBoardItem[]
   concept_trend_candidates?: TrendBoardItem[]
diff --git a/src/components/CandidateOperationDialog.vue b/src/components/CandidateOperationDialog.vue
index 8db495a..1914dd8 100644
--- a/src/components/CandidateOperationDialog.vue
+++ b/src/components/CandidateOperationDialog.vue
@@ -1,95 +1,458 @@
 <script setup lang="ts">
 import { computed, ref, watch } from 'vue'
+
+import {
+  backendApi,
+  type StrategyOperationPayload,
+  type StrategyOperationType,
+} from '@/api/backend'
 import type { DashboardCandidate } from '@/api/types'
-import { backendApi } from '@/api/backend'
+import { formatNumber } from '@/utils/format'
 
 const props = defineProps<{
   candidate: DashboardCandidate | null
   open: boolean
   activeStrategyId?: string
-  configHash?: string
+  configHash?: string | null
+  defaultOperationType?: StrategyOperationType
+  availableShares?: number
+}>()
+
+const emit = defineEmits<{
+  close: []
+  saved: [type: StrategyOperationType]
 }>()
-const emit = defineEmits<{ close: []; saved: [type: string] }>()
-const action = ref<'open' | 'add' | 'reduce' | 'exit'>('open')
-const price = ref('')
-const shares = ref('')
+
+const operationType = ref<StrategyOperationType>('buy')
+const price = ref(0)
+const shares = ref(100)
+const plannedEntry = ref<number | null>(null)
+const plannedStop = ref<number | null>(null)
+const plannedTakeProfit = ref<number | null>(null)
+const trailingStop = ref<number | null>(null)
+const followedPlan = ref(true)
 const note = ref('')
+const fee = ref(0)
+const brokerRef = ref('')
+const idempotencyKey = ref('')
 const busy = ref(false)
 const error = ref('')
-const stockName = computed(() => props.candidate?.stock_name || props.candidate?.stock_code || '')
-watch(() => props.open, (open) => {
-  if (open) {
-    action.value = 'open'
-    price.value = props.candidate?.trade_plan?.entry_price?.toString() || ''
-    shares.value = ''
-    note.value = ''
-    error.value = ''
+
+const plan = computed(() => props.candidate?.trade_plan)
+const blockedForNewRisk = computed(() => plan.value?.decision_status === 'NO_TRADE')
+const blockedForStrategy = computed(
+  () =>
+    Boolean(props.activeStrategyId) &&
+    props.candidate?.strategy_id !== props.activeStrategyId,
+)
+const isTrailingStop = computed(() => operationType.value === 'trailing_stop')
+const requiresShares = computed(() => !isTrailingStop.value)
+
+function defaultsFor(type: StrategyOperationType): number {
+  if (type === 'take_profit') return plan.value?.take_profit_price || props.candidate?.indicator?.close || 0
+  if (type === 'stop_loss') return plan.value?.stop_loss_price || 0
+  if (type === 'trailing_stop') return props.candidate?.indicator?.close || 0
+  return plan.value?.entry_price || props.candidate?.indicator?.close || 0
+}
+
+function reset(): void {
+  const candidate = props.candidate
+  if (!candidate) return
+  operationType.value = props.defaultOperationType || 'buy'
+  price.value = defaultsFor(operationType.value)
+  shares.value = isTrailingStop.value
+    ? 0
+    : props.availableShares && props.availableShares > 0
+      ? Math.min(100, props.availableShares)
+      : 100
+  plannedEntry.value = candidate.trade_plan?.entry_price ?? candidate.levels?.buy1 ?? null
+  plannedStop.value = candidate.trade_plan?.stop_loss_price ?? candidate.levels?.risk ?? null
+  plannedTakeProfit.value =
+    candidate.trade_plan?.take_profit_price ?? candidate.levels?.sell1 ?? null
+  trailingStop.value = candidate.trade_plan?.trailing_stop_price ?? null
+  followedPlan.value = true
+  note.value = ''
+  fee.value = 0
+  brokerRef.value = ''
+  idempotencyKey.value = crypto.randomUUID()
+  error.value = ''
+}
+
+function updateOperation(): void {
+  price.value = defaultsFor(operationType.value)
+  shares.value = isTrailingStop.value ? 0 : 100
+  error.value = ''
+}
+
+async function submit(): Promise<void> {
+  const candidate = props.candidate
+  if (!candidate || busy.value) return
+  if (operationType.value === 'buy' && blockedForNewRisk.value) {
+    error.value = '当前市场门禁为 NO_TRADE，不能新增风险仓位；可记录卖出、止损或移动止损。'
+    return
+  }
+  if (operationType.value === 'buy' && blockedForStrategy.value) {
+    error.value = '该候选不属于当前生效策略，不能作为新开仓执行。'
+    return
+  }
+  if (!candidate.plan_id || !candidate.rule_hash || !candidate.rule_version) {
+    error.value = '候选缺少计划或规则审计字段，不能录入操作。'
+    return
+  }
+  if (price.value <= 0) {
+    error.value = '请输入有效成交价。'
+    return
+  }
+  if (isTrailingStop.value && (!trailingStop.value || trailingStop.value <= 0)) {
+    error.value = '请输入新的移动止损价。'
+    return
   }
-})
-async function save() {
-  if (!props.candidate || busy.value) return
-  const p = Number(price.value), q = Number(shares.value)
-  if (!Number.isFinite(p) || p <= 0 || !Number.isInteger(q) || q <= 0) {
-    error.value = '请输入有效成交价格和正整数股数。'
+  if (requiresShares.value && shares.value <= 0) {
+    error.value = '请输入正整数股数。'
+    return
+  }
+  if (
+    props.availableShares !== undefined
+    && operationType.value !== 'buy'
+    && shares.value > props.availableShares
+  ) {
+    error.value = `可卖数量不足，当前最多可卖 ${props.availableShares} 股。`
     return
   }
   busy.value = true
   error.value = ''
+  const payload: StrategyOperationPayload = {
+    candidate_date: candidate.trade_date,
+    stock_code: candidate.stock_code,
+    stock_name: candidate.stock_name,
+    strategy_id: candidate.strategy_id,
+    rule_version: candidate.rule_version,
+    rule_hash: candidate.rule_hash,
+    config_hash: props.configHash ?? null,
+    plan_id: candidate.plan_id,
+    score: candidate.score,
+    grade: ['A', 'B'].includes(candidate.grade) ? candidate.grade : null,
+    operation_type: operationType.value,
+    idempotency_key: idempotencyKey.value,
+    broker_ref: brokerRef.value || null,
+    price: price.value,
+    shares: isTrailingStop.value ? 0 : shares.value,
+    fee: fee.value,
+    entry_cap: candidate.trade_plan?.entry_cap ?? null,
+    planned_entry_price: plannedEntry.value,
+    planned_stop_price: plannedStop.value,
+    planned_take_profit_price: plannedTakeProfit.value,
+    trailing_stop_price: isTrailingStop.value ? trailingStop.value : null,
+    followed_plan: followedPlan.value,
+    note: note.value || null,
+  }
   try {
-    const dateParts = new Intl.DateTimeFormat('en-US', {
-      timeZone: 'Asia/Shanghai', year: 'numeric', month: '2-digit', day: '2-digit',
-    }).formatToParts(new Date())
-    const datePart = (type: string) => dateParts.find((part) => part.type === type)?.value || ''
-    const today = `${datePart('year')}-${datePart('month')}-${datePart('day')}`
-    const strategyId = props.activeStrategyId || props.candidate.strategy_id
-    await backendApi.submitDaily({
-      trade_date: today,
-      note: note.value || '由策略工作台手工录入',
-      items: [{
-        stock_code: props.candidate.stock_code,
-        action: action.value,
-        price: p,
-        shares: q,
-        planned_price: props.candidate.trade_plan?.entry_price ?? null,
-        planned_stop: props.candidate.trade_plan?.stop_loss_price ?? null,
-        strategy_id: strategyId,
-        rule_version: props.candidate.rule_version,
-        rule_hash: props.configHash || props.candidate.rule_hash,
-        plan_id: props.candidate.plan_id,
-        buy_type: action.value === 'open' || action.value === 'add'
-          ? (strategyId === 'trend_pullback_restart' ? 'pullback' : 'breakout')
-          : null,
-        note: note.value || null,
-      }],
-    })
-    emit('saved', action.value)
+    await backendApi.createStrategyOperation(payload)
+    emit('saved', operationType.value)
     emit('close')
-  } catch (e) {
-    error.value = e instanceof Error ? e.message : '提交失败，请检查后端返回。'
+  } catch (caught) {
+    error.value = caught instanceof Error ? caught.message : '操作录入失败'
   } finally {
     busy.value = false
   }
 }
+
+watch(
+  () => [props.open, props.candidate?.stock_code],
+  ([open]) => {
+    if (open) reset()
+  },
+  { immediate: true },
+)
 </script>
 
 <template>
-  <div v-if="open && candidate" class="overlay" role="presentation" @click.self="emit('close')">
-    <section class="dialog" role="dialog" aria-modal="true" aria-labelledby="operation-title">
-      <header><h2 id="operation-title">录入交易操作</h2><button type="button" @click="emit('close')">关闭</button></header>
-      <p>{{ stockName }} · {{ candidate.stock_code }}</p>
-      <p class="disclosure">策略候选不是交易授权。请核对真实成交信息后再提交。</p>
-      <label>操作类型
-        <select v-model="action"><option value="open">开仓</option><option value="add">加仓</option><option value="reduce">减仓</option><option value="exit">平仓</option></select>
-      </label>
-      <label>成交价格<input v-model="price" type="number" min="0" step="0.001" /></label>
-      <label>成交股数<input v-model="shares" type="number" min="1" step="100" /></label>
-      <label>备注<textarea v-model="note" rows="2" /></label>
-      <p v-if="error" class="error">{{ error }}</p>
-      <footer><button type="button" :disabled="busy" @click="emit('close')">取消</button><button type="button" :disabled="busy" @click="save">{{ busy ? '提交中…' : '提交记录' }}</button></footer>
-    </section>
-  </div>
+  <Teleport to="body">
+    <div v-if="open && candidate" class="dialog-backdrop" @click.self="emit('close')">
+      <section class="dialog" role="dialog" aria-modal="true" aria-label="录入候选操作">
+        <header>
+          <div>
+            <span class="eyebrow">手动成交记录</span>
+            <h2>{{ candidate.stock_name || candidate.stock_code }}</h2>
+            <p>{{ candidate.stock_code }} · {{ candidate.trade_date }} · 研究记录，不自动下单</p>
+          </div>
+          <button type="button" class="icon-button" aria-label="关闭" @click="emit('close')">×</button>
+        </header>
+
+        <p v-if="blockedForNewRisk" class="gate-warning">
+          当前市场门禁为 NO_TRADE，仅允许记录已有仓位的卖出、止损和移动止损。
+        </p>
+
+        <div class="plan-strip">
+          <span>进场 <b>{{ formatNumber(plan?.entry_price, 2) }}</b></span>
+          <span>止损 <b class="down">{{ formatNumber(plan?.stop_loss_price, 2) }}</b></span>
+          <span>止盈 <b class="up">{{ formatNumber(plan?.take_profit_price, 2) }}</b></span>
+          <span>移动止损 <b>{{ formatNumber(plan?.trailing_stop_price, 2) }}</b></span>
+        </div>
+
+        <div class="form-grid">
+          <label>
+            <span>操作类型</span>
+            <select v-model="operationType" @change="updateOperation">
+              <option value="buy" :disabled="blockedForNewRisk">买入</option>
+              <option value="sell">卖出</option>
+              <option value="take_profit">止盈</option>
+              <option value="stop_loss">止损</option>
+              <option value="trailing_stop">移动止盈止损</option>
+            </select>
+          </label>
+          <label>
+            <span>实际价格</span>
+            <input v-model.number="price" type="number" min="0" step="0.01" />
+          </label>
+          <label v-if="requiresShares">
+            <span>成交股数</span>
+            <input v-model.number="shares" type="number" min="100" step="100" />
+            <small v-if="availableShares !== undefined" class="faint">
+              当前可卖 {{ availableShares }} 股
+            </small>
+          </label>
+          <label>
+            <span>计划进场价</span>
+            <input v-model.number="plannedEntry" type="number" min="0" step="0.01" />
+          </label>
+          <label>
+            <span>计划止损价</span>
+            <input v-model.number="plannedStop" type="number" min="0" step="0.01" />
+          </label>
+          <label>
+            <span>计划止盈价</span>
+            <input v-model.number="plannedTakeProfit" type="number" min="0" step="0.01" />
+          </label>
+          <label v-if="isTrailingStop">
+            <span>新的移动止损价</span>
+            <input v-model.number="trailingStop" type="number" min="0" step="0.01" />
+          </label>
+          <label>
+            <span>是否按计划</span>
+            <select v-model="followedPlan">
+              <option :value="true">按计划执行</option>
+              <option :value="false">人工偏离计划</option>
+            </select>
+          </label>
+          <label>
+            <span>费用合计</span>
+            <input v-model.number="fee" type="number" min="0" step="0.01" />
+          </label>
+          <label>
+            <span>券商成交编号</span>
+            <input v-model="brokerRef" placeholder="可选，用于与券商流水对账" />
+          </label>
+          <label class="wide">
+            <span>备注</span>
+            <textarea v-model="note" rows="3" placeholder="记录实际成交、滑点、人工判断或差异原因" />
+          </label>
+        </div>
+
+        <p v-if="error" class="error">{{ error }}</p>
+
+        <footer>
+          <span>规则 {{ candidate.rule_version }} · 计划 {{ candidate.plan_id?.slice(0, 12) || '—' }}</span>
+          <div>
+            <button type="button" class="button secondary" @click="emit('close')">取消</button>
+            <button type="button" class="button primary" :disabled="busy" @click="submit">
+              {{ busy ? '保存中…' : '保存操作' }}
+            </button>
+          </div>
+        </footer>
+      </section>
+    </div>
+  </Teleport>
 </template>
 
 <style scoped>
-.overlay{position:fixed;inset:0;z-index:1000;display:grid;place-items:center;padding:1rem;background:#0008}.dialog{width:min(100%,440px);padding:1.25rem;background:var(--surface,#fff);color:var(--text,#222);border-radius:14px;box-shadow:0 12px 40px #0003}.dialog header,.dialog footer{display:flex;justify-content:space-between;align-items:center;gap:.75rem}.dialog label{display:grid;gap:.35rem;margin:.8rem 0}.dialog input,.dialog select,.dialog textarea{width:100%;padding:.6rem;border:1px solid #aaa;border-radius:6px}.disclosure{color:#8a5a00}.error{color:#b42318}
+.dialog-backdrop {
+  position: fixed;
+  inset: 0;
+  z-index: 1000;
+  display: grid;
+  place-items: center;
+  padding: 20px;
+  background: rgb(4 8 18 / 72%);
+  backdrop-filter: blur(6px);
+}
+
+.dialog {
+  width: min(760px, 100%);
+  max-height: calc(100vh - 40px);
+  overflow: auto;
+  padding: 22px;
+  border: 1px solid #34456e;
+  border-radius: 18px;
+  background: var(--panel);
+  box-shadow: 0 24px 80px rgb(0 0 0 / 45%);
+}
+
+header,
+footer,
+.plan-strip {
+  display: flex;
+  align-items: center;
+  justify-content: space-between;
+  gap: 12px;
+}
+
+header {
+  align-items: flex-start;
+}
+
+h2 {
+  margin: 3px 0;
+  font-size: 22px;
+}
+
+header p,
+.eyebrow,
+.gate-warning,
+.error,
+footer > span {
+  color: var(--text-faint);
+  font-size: 12px;
+}
+
+header p {
+  margin: 0;
+}
+
+.eyebrow {
+  letter-spacing: 0.1em;
+}
+
+.icon-button {
+  width: 34px;
+  height: 34px;
+  border: 1px solid var(--border);
+  border-radius: 50%;
+  background: transparent;
+  color: var(--text);
+  cursor: pointer;
+}
+
+.gate-warning,
+.error {
+  padding: 10px 12px;
+  border: 1px solid rgb(245 158 11 / 28%);
+  border-radius: 10px;
+  background: rgb(245 158 11 / 8%);
+  color: var(--warn);
+}
+
+.error {
+  border-color: rgb(255 95 109 / 32%);
+  background: rgb(255 95 109 / 8%);
+  color: #ff8390;
+}
+
+.plan-strip {
+  flex-wrap: wrap;
+  margin: 16px 0;
+  padding: 12px;
+  border: 1px solid var(--border);
+  border-radius: 12px;
+  background: var(--bg-soft);
+}
+
+.plan-strip span {
+  color: var(--text-faint);
+  font-size: 11px;
+}
+
+.plan-strip b {
+  margin-left: 4px;
+  color: var(--text);
+  font-variant-numeric: tabular-nums;
+}
+
+.form-grid {
+  display: grid;
+  grid-template-columns: repeat(2, minmax(0, 1fr));
+  gap: 12px;
+}
+
+.form-grid label {
+  display: grid;
+  gap: 5px;
+  color: var(--text-faint);
+  font-size: 11px;
+}
+
+.form-grid label.wide {
+  grid-column: 1 / -1;
+}
+
+.form-grid input,
+.form-grid select,
+.form-grid textarea {
+  width: 100%;
+  box-sizing: border-box;
+  padding: 9px 10px;
+  border: 1px solid var(--border);
+  border-radius: 8px;
+  background: var(--panel);
+  color: var(--text);
+  font: inherit;
+}
+
+.form-grid textarea {
+  resize: vertical;
+}
+
+footer {
+  margin-top: 18px;
+  padding-top: 14px;
+  border-top: 1px solid var(--border);
+}
+
+footer > div {
+  display: flex;
+  gap: 8px;
+}
+
+.button {
+  min-height: 38px;
+  padding: 0 16px;
+  border-radius: 9px;
+  cursor: pointer;
+}
+
+.button.primary {
+  border: 1px solid var(--brand);
+  background: var(--brand);
+  color: #fff;
+}
+
+.button.secondary {
+  border: 1px solid var(--border);
+  background: transparent;
+  color: var(--text);
+}
+
+.button:disabled {
+  cursor: not-allowed;
+  opacity: 0.55;
+}
+
+.down {
+  color: #ff5f6d;
+}
+
+.up {
+  color: #34d399;
+}
+
+@media (max-width: 680px) {
+  .form-grid {
+    grid-template-columns: 1fr;
+  }
+
+  footer {
+    align-items: flex-start;
+    flex-direction: column;
+  }
+}
 </style>
diff --git a/src/components/PullbackCandidatePool.vue b/src/components/PullbackCandidatePool.vue
index ed2796b..211806d 100644
--- a/src/components/PullbackCandidatePool.vue
+++ b/src/components/PullbackCandidatePool.vue
@@ -1,37 +1,521 @@
 <script setup lang="ts">
-import type { DashboardCandidate } from '@/api/types'
+import { computed } from 'vue'
+import { RouterLink } from 'vue-router'
+
 import type { StrategyOperationRow } from '@/api/backend'
+import type { DashboardCandidate, IndicatorCheck } from '@/api/types'
+import StateBlock from '@/components/StateBlock.vue'
+import {
+  formatNumber,
+  formatPercent,
+  formatSigned,
+  toneClass,
+} from '@/utils/format'
 
-withDefaults(defineProps<{
+const props = defineProps<{
   candidates: DashboardCandidate[]
   operations: StrategyOperationRow[]
-  loading: boolean
-  error: string
+  loading?: boolean
+  error?: string
   calculationMode?: string
-  stats?: { evaluated: number; eligible: number; unknown: number; returned: number }
+  stats?: {
+    evaluated: number
+    eligible: number
+    unknown: number
+    returned: number
+  }
   executionEnabled?: boolean
-}>(), { calculationMode: '', executionEnabled: false })
+}>()
+
+const emit = defineEmits<{
+  operate: [candidate: DashboardCandidate]
+}>()
+
+const latestOperation = computed(
+  () => new Map(props.operations.map((item) => [item.stock_code, item])),
+)
+
+const operationLabels: Record<string, string> = {
+  buy: '买入',
+  sell: '卖出',
+  take_profit: '止盈',
+  stop_loss: '止损',
+  trailing_stop: '移动止损',
+}
+
+const strategyLabels: Record<string, string> = {
+  trend_following: '趋势跟随策略',
+  trend_pullback_restart: '趋势回踩再启动策略',
+}
+
+const signalLabels: Record<string, string> = {
+  BREAKOUT: '突破确认',
+  WAIT: '等待确认',
+}
+
+const gradeLabels: Record<string, string> = {
+  A: 'A级',
+  B: 'B级',
+  REJECT: '未通过',
+}
+
+function checkTone(check: IndicatorCheck): string {
+  return check.status === 'match' || check.status === 'normal'
+    ? 'ok'
+    : check.status === 'missing'
+      ? 'missing'
+      : 'bad'
+}
+
+function backtestLabel(candidate: DashboardCandidate): string {
+  const status = candidate.backtest?.status
+  if (status === 'ok') return '独立回测完成'
+  if (status === 'no_trades') return '区间无完成交易'
+  if (status === 'insufficient_history') return '历史样本不足'
+  if (status === 'failed') return '回测不可用'
+  return '待验证'
+}
 
-const emit = defineEmits<{ operate: [candidate: DashboardCandidate] }>()
+function operationLabel(type: string): string {
+  return operationLabels[type] || type
+}
+
+function strategyLabel(strategyId: string | undefined): string {
+  return strategyLabels[strategyId || ''] || '当前策略'
+}
+
+function signalLabel(signal: string | undefined): string {
+  return signalLabels[signal || ''] || '待确认'
+}
+
+function gradeLabel(grade: string | undefined): string {
+  return gradeLabels[grade || ''] || '未评级'
+}
 </script>
 
 <template>
-  <section class="pullback-pool">
-    <header><h2>趋势回踩候选池</h2><span>{{ executionEnabled ? '执行已启用' : '研究/未启用' }}</span></header>
-    <p>回踩策略未启用时不产生可交易信号；候选为空不代表趋势突破策略失效。</p>
-    <p v-if="loading">正在读取回踩策略状态…</p>
-    <p v-else-if="error" class="error">{{ error }}</p>
-    <p v-else-if="!candidates.length">当前没有可展示的回踩候选。请以服务端策略状态和数据质量为准。</p>
-    <p v-if="stats">评估 {{ stats.evaluated }} · 通过 {{ stats.eligible }} · 未知 {{ stats.unknown }} · 返回 {{ stats.returned }}</p>
-    <p v-if="!executionEnabled" class="warning">策略执行开关关闭：本区域仅展示服务端返回信息，不构成交易授权。</p>
-    <article v-for="candidate in candidates" :key="candidate.stock_code" class="candidate">
-      <strong>{{ candidate.stock_name || candidate.stock_code }} ({{ candidate.stock_code }})</strong>
-      <span>{{ candidate.trade_date }} · {{ candidate.signal }} · {{ candidate.eligible ? '通过' : '未通过' }}</span>
-      <button type="button" @click="emit('operate', candidate)">录入操作</button>
-    </article>
+  <section class="pullback-section">
+    <div class="section-head">
+      <div>
+        <span class="eyebrow">趋势回踩再启动候选池</span>
+        <h2>趋势回踩再启动候选池</h2>
+        <p>独立于原趋势突破候选池计算；MA 回踩规则、评分、计划和历史回测均单独运行。</p>
+      </div>
+      <div class="head-actions">
+        <RouterLink
+          :to="{ path: '/trend-conditions', query: { strategy: 'trend_pullback_restart' } }"
+          class="rule-link"
+        >
+          查看独立规则 →
+        </RouterLink>
+        <span class="count"><b>{{ candidates.length }}</b> / 10 只</span>
+      </div>
+    </div>
+
+    <div v-if="stats" class="pool-meta">
+      <span>计算模式 {{ calculationMode === 'dynamic_full_scan' ? '动态全市场扫描' : '日终结果缓存' }}</span>
+      <span>评估 {{ stats.evaluated }}</span>
+      <span>通过 {{ stats.eligible }}</span>
+      <span>数据缺失 {{ stats.unknown }}</span>
+      <span :class="executionEnabled ? 'ok' : 'warn'">
+        {{ executionEnabled ? '当前策略允许制定开仓计划' : '当前生效策略不是回踩策略，仅可研究' }}
+      </span>
+    </div>
+
+    <StateBlock
+      :loading="loading"
+      :error="error"
+      :empty="!candidates.length"
+      empty-text="当日暂无通过趋势回踩再启动规则的候选标的"
+    >
+      <div class="pullback-grid">
+        <article
+          v-for="(item, index) in candidates.slice(0, 10)"
+          :key="item.stock_code"
+          class="pullback-card"
+        >
+          <header>
+            <span class="rank">{{ String(index + 1).padStart(2, '0') }}</span>
+            <div class="identity">
+              <strong>{{ item.stock_name || item.stock_code }}</strong>
+              <small>{{ item.stock_code }} · {{ item.industry?.name || '行业未分类' }}</small>
+            </div>
+            <div class="score">
+              <b>{{ formatNumber(item.score, 1) }}</b>
+              <small>/10</small>
+            </div>
+          </header>
+
+          <div class="badges">
+            <span class="badge signal">{{ signalLabel(item.signal) }}</span>
+            <span class="badge grade">{{ gradeLabel(item.grade) }}</span>
+            <span
+              class="badge"
+              :class="item.trade_plan?.decision_status === 'PASS' ? 'pass' : 'blocked'"
+            >
+              {{ item.trade_plan?.decision_status === 'PASS' ? '允许制定计划' : '市场门禁禁止新增' }}
+            </span>
+          </div>
+
+          <div class="checks">
+            <span
+              v-for="check in item.indicator_checks || []"
+              :key="check.key"
+              :class="checkTone(check)"
+              :title="`${check.requirement}；${check.reading}`"
+            >
+              {{ check.label }}
+            </span>
+          </div>
+
+          <div class="metric-grid num">
+            <span>收盘 <b>{{ formatNumber(item.indicator?.close, 2) }}</b></span>
+            <span>量比 <b>{{ formatNumber(item.indicator?.volume_ratio20, 2) }}</b></span>
+            <span>额比 <b>{{ formatNumber(item.indicator?.amount_ratio20, 2) }}</b></span>
+            <span>RSI <b>{{ formatNumber(item.indicator?.rsi14, 1) }}</b></span>
+            <span>RS20 <b :class="toneClass(item.indicator?.rs_20d)">{{ formatSigned(item.indicator?.rs_20d, 2) }}</b></span>
+            <span>RR <b>{{ formatNumber(item.reward_risk, 2) }}</b></span>
+          </div>
+
+          <div class="ma-line num">
+            <span>MA5 {{ formatNumber(item.indicator?.ma5, 2) }}</span>
+            <span>MA10 {{ formatNumber(item.indicator?.ma10, 2) }}</span>
+            <span>MA20 {{ formatNumber(item.indicator?.ma20, 2) }}</span>
+            <span>MA30 {{ formatNumber(item.indicator?.ma30, 2) }}</span>
+            <span>MA60 {{ formatNumber(item.indicator?.ma60, 2) }}</span>
+          </div>
+
+          <div class="plan-grid num">
+            <span>进场 <b>{{ formatNumber(item.trade_plan?.entry_price ?? item.levels?.buy1, 2) }}</b></span>
+            <span>止损 <b class="down">{{ formatNumber(item.trade_plan?.stop_loss_price ?? item.levels?.risk, 2) }}</b></span>
+            <span>止盈 <b class="up">{{ formatNumber(item.trade_plan?.take_profit_price ?? item.levels?.sell1, 2) }}</b></span>
+            <span>移动止损 <b>{{ formatNumber(item.trade_plan?.trailing_stop_price, 2) }}</b></span>
+          </div>
+          <p class="execution">
+            进场上限 {{ formatNumber(item.trade_plan?.entry_cap, 2) }} · T+1 ·
+            计划有效 {{ item.trade_plan?.plan_valid_sessions ?? 3 }} 个交易日
+          </p>
+
+          <div class="backtest">
+            <div class="backtest-head">
+              <strong>独立回测</strong>
+              <span>{{ backtestLabel(item) }}</span>
+            </div>
+            <div v-if="item.backtest?.metrics" class="backtest-grid num">
+              <span>信号 <b>{{ item.backtest.metrics.signals }}</b></span>
+              <span>交易 <b>{{ item.backtest.metrics.closed_trades }}</b></span>
+              <span>胜率 <b>{{ formatPercent(item.backtest.metrics.win_rate, 1) }}</b></span>
+              <span>收益 <b :class="toneClass(item.backtest.metrics.total_return)">{{ formatSigned(item.backtest.metrics.total_return, 2) }}</b></span>
+              <span>回撤 <b class="down">{{ formatSigned(item.backtest.metrics.max_drawdown, 2) }}</b></span>
+            </div>
+            <p v-else>{{ item.backtest?.reason || '暂无可用回测样本' }}</p>
+          </div>
+
+          <div class="operation-row">
+            <span v-if="latestOperation.get(item.stock_code)">
+              最近 {{ operationLabel(latestOperation.get(item.stock_code)?.operation_type || '') }}
+              · {{ formatNumber(latestOperation.get(item.stock_code)?.price, 2) }}
+            </span>
+            <span v-else>尚无人工操作记录</span>
+            <button type="button" @click="emit('operate', item)">录入操作</button>
+          </div>
+
+          <footer>
+            <span>{{ strategyLabel(item.strategy_id) }}</span>
+            <span>规则 {{ item.rule_version }}</span>
+            <span v-if="item.plan_id">计划 {{ item.plan_id.slice(0, 8) }}</span>
+          </footer>
+        </article>
+      </div>
+    </StateBlock>
   </section>
 </template>
 
 <style scoped>
-.pullback-pool{margin:1.25rem 0;padding:1rem;border:1px solid var(--border-color,#ddd);border-radius:12px}.pullback-pool header,.candidate{display:flex;justify-content:space-between;gap:.75rem;flex-wrap:wrap}.candidate{padding:.7rem 0;border-top:1px solid var(--border-color,#ddd)}.warning{color:#a66b00}.error{color:#b42318}
+.pullback-section {
+  padding: 18px;
+  border: 1px solid rgb(116 199 255 / 24%);
+  border-radius: 18px;
+  background:
+    linear-gradient(145deg, rgb(60 130 190 / 7%), transparent 42%),
+    var(--panel);
+}
+
+.section-head,
+.head-actions,
+.operation-row,
+.backtest-head {
+  display: flex;
+  align-items: center;
+  justify-content: space-between;
+  gap: 12px;
+}
+
+.section-head {
+  align-items: flex-start;
+  margin-bottom: 14px;
+}
+
+.eyebrow {
+  color: #74c7ff;
+  font-size: 10px;
+  letter-spacing: 0.12em;
+}
+
+h2 {
+  margin: 3px 0;
+  font-size: 21px;
+}
+
+.section-head p {
+  margin: 0;
+  color: var(--text-faint);
+  font-size: 12px;
+}
+
+.head-actions {
+  flex-wrap: wrap;
+  justify-content: flex-end;
+}
+
+.rule-link {
+  color: #74c7ff;
+  font-size: 12px;
+}
+
+.count {
+  color: var(--text-faint);
+  font-size: 11px;
+}
+
+.count b {
+  color: var(--text);
+  font-size: 18px;
+}
+
+.pool-meta {
+  display: flex;
+  flex-wrap: wrap;
+  gap: 6px;
+  margin-bottom: 10px;
+  color: var(--text-faint);
+  font-size: 9px;
+}
+
+.pool-meta span {
+  padding: 4px 7px;
+  border: 1px solid var(--border);
+  border-radius: 999px;
+}
+
+.pool-meta .ok {
+  color: #34d399;
+}
+
+.pool-meta .warn {
+  color: var(--warn);
+}
+
+.pullback-grid {
+  display: grid;
+  grid-template-columns: repeat(auto-fit, minmax(320px, 1fr));
+  gap: 12px;
+}
+
+.pullback-card {
+  padding: 14px;
+  border: 1px solid var(--border);
+  border-radius: 13px;
+  background: var(--bg-soft);
+}
+
+header {
+  display: grid;
+  grid-template-columns: auto 1fr auto;
+  align-items: center;
+  gap: 10px;
+}
+
+.rank {
+  color: #74c7ff;
+  font-size: 11px;
+  font-weight: 700;
+}
+
+.identity {
+  display: grid;
+}
+
+.identity small,
+.score small,
+footer,
+.execution,
+.operation-row {
+  color: var(--text-faint);
+  font-size: 10px;
+}
+
+.score {
+  text-align: right;
+}
+
+.score b {
+  display: block;
+  color: #74c7ff;
+  font-size: 20px;
+}
+
+.badges,
+.checks,
+.ma-line {
+  display: flex;
+  flex-wrap: wrap;
+  gap: 5px;
+}
+
+.badges {
+  margin-top: 10px;
+}
+
+.badge,
+.checks span {
+  padding: 4px 7px;
+  border: 1px solid var(--border);
+  border-radius: 999px;
+  font-size: 9px;
+}
+
+.badge.signal {
+  color: #74c7ff;
+}
+
+.badge.pass,
+.checks .ok {
+  border-color: rgb(52 211 153 / 28%);
+  color: #34d399;
+}
+
+.badge.blocked,
+.checks .bad {
+  border-color: rgb(245 158 11 / 28%);
+  color: var(--warn);
+}
+
+.checks {
+  margin-top: 9px;
+  max-height: 80px;
+  overflow: auto;
+}
+
+.checks .missing {
+  color: var(--text-faint);
+}
+
+.metric-grid,
+.plan-grid,
+.backtest-grid {
+  display: grid;
+  gap: 6px;
+  margin-top: 10px;
+}
+
+.metric-grid,
+.plan-grid {
+  grid-template-columns: repeat(3, minmax(0, 1fr));
+}
+
+.backtest-grid {
+  grid-template-columns: repeat(5, minmax(0, 1fr));
+}
+
+.metric-grid span,
+.plan-grid span,
+.backtest-grid span {
+  padding: 7px;
+  border: 1px solid var(--border);
+  border-radius: 7px;
+  color: var(--text-faint);
+  font-size: 9px;
+}
+
+.metric-grid b,
+.plan-grid b,
+.backtest-grid b {
+  display: block;
+  margin-top: 2px;
+  color: var(--text);
+  font-size: 11px;
+}
+
+.ma-line {
+  margin-top: 8px;
+  color: var(--text-faint);
+  font-size: 9px;
+}
+
+.execution {
+  margin: 8px 0 0;
+}
+
+.backtest {
+  margin-top: 10px;
+  padding: 10px;
+  border: 1px solid rgb(116 199 255 / 16%);
+  border-radius: 9px;
+}
+
+.backtest-head {
+  color: var(--text-faint);
+  font-size: 10px;
+}
+
+.backtest-head strong {
+  color: #74c7ff;
+}
+
+.backtest p {
+  margin: 6px 0 0;
+  color: var(--text-faint);
+  font-size: 10px;
+}
+
+.operation-row {
+  margin-top: 10px;
+  padding-top: 9px;
+  border-top: 1px solid var(--border);
+}
+
+.operation-row but

... [Diff 已截断，原 diff 共 171104 字符；可按模块通过 --repo ai-finance-frontend 单独导出]
```

### 仓库 `specs` (工作区当前未提交改动 (vs HEAD))
#### `git status -s`
```text
M README.md
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/03-\346\216\245\345\217\243\343\200\201\345\210\206\346\234\237\344\270\216\351\252\214\346\224\266.md"
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/04-\351\200\211\350\202\241\346\250\241\345\235\227\347\224\237\344\272\247\347\272\247\345\205\250\351\223\276\350\267\257\351\207\215\346\236\204\350\256\276\350\256\241.md"
 M "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/06-\346\214\207\346\240\207\351\200\211\350\202\241MVP\345\205\250\351\223\276\350\267\257\344\273\243\347\240\201\350\257\204\345\256\241.md"
 M infra/dev.local.finance-front.plist
 M infra/nginx/dev.local.finance-nginx.plist
 M infra/nginx/finance.conf
?? "docs/AI\351\207\221\350\236\215\346\225\260\346\215\256MCP\347\224\237\344\272\247\347\272\247\346\236\266\346\236\204\344\270\216\345\221\275\345\220\215\350\247\204\350\214\203.md"
?? "docs/\345\274\200\345\217\221\350\277\220\347\273\264/"
?? "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/07-\351\200\211\350\202\241\345\211\215\347\253\257\345\267\245\344\275\234\345\217\260\351\207\215\346\236\204\346\226\271\346\241\210.md"
?? "docs/\347\224\237\344\272\247\347\272\247\351\207\215\346\236\204\346\200\273\344\275\223\346\226\271\346\241\210/08-\351\200\211\350\202\241\346\211\253\346\217\217500\351\224\231\350\257\257\346\216\222\346\237\245\344\270\216\351\252\214\350\257\201.md"
```
#### `git diff --stat`
```text
README.md                                          |  2 ++
 ...234\237\344\270\216\351\252\214\346\224\266.md" |  2 ++
 ...207\215\346\236\204\350\256\276\350\256\241.md" | 20 ++++++++-----
 ...273\243\347\240\201\350\257\204\345\256\241.md" | 35 ++++++++++++----------
 infra/dev.local.finance-front.plist                |  4 +--
 infra/nginx/dev.local.finance-nginx.plist          |  2 +-
 infra/nginx/finance.conf                           | 12 ++++----
 7 files changed, 45 insertions(+), 32 deletions(-)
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
index 7cfe2a9..0e99091 100644
--- a/infra/nginx/finance.conf
+++ b/infra/nginx/finance.conf
@@ -3,7 +3,7 @@
 #   https://<域名>/            → 前端静态产物 dist/（nginx 直接服务）
 #   https://<域名>/assets/*    → dist/assets（内容哈希，长缓存）
 #   https://<域名>/app-api/*   → 127.0.0.1:8770  业务后端
-#   https://<域名>/mcp         → 127.0.0.1:8765  MCP 服务（Streamable HTTP / SSE）
+#   https://<域名>/mcp         → 127.0.0.1:8766  MCP 服务（Streamable HTTP / SSE）
 #
 # 需要改的地方集中在三处：监听端口、静态根目录、上游服务地址。
 
@@ -12,16 +12,16 @@ server {
     server_name _;
 
     # ── 静态根目录（绝对路径；改这里即可换前端）─────────────────────────
-    root  /Users/xiaozhe/lksharing/ai-assistant/ai-finance-front/dist;
+    root  /Users/xiaozhe/lksharing/ai-assistant/ai-finance-investment-assistant/ai-finance-frontend/dist;
     index index.html;
 
     # ── /mcp：MCP Streamable HTTP ─────────────────────────────────────
     location /mcp {
         # MCP 的 Streamable HTTP 带 DNS 重绑定保护，只接受回环 Host，
         # 因此必须把 Host 改写成上游自己的地址（等价于 ngrok 的 --host-header=rewrite）。
-        proxy_pass         http://127.0.0.1:8765;
+        proxy_pass         http://127.0.0.1:8766;
         proxy_http_version 1.1;
-        proxy_set_header   Host              127.0.0.1:8765;
+        proxy_set_header   Host              127.0.0.1:8766;
         proxy_set_header   X-Real-IP         $remote_addr;
         proxy_set_header   X-Forwarded-For   $proxy_add_x_forwarded_for;
         proxy_set_header   X-Forwarded-Proto $scheme;
@@ -67,9 +67,9 @@ server {
     # 必须单独转发：否则它会落到 location /，被 SPA 回退成 index.html，
     # 探活脚本会误判"服务正常"却拿到 HTML。
     location = /healthz {
-        proxy_pass         http://127.0.0.1:8765;
+        proxy_pass         http://127.0.0.1:8766;
         proxy_http_version 1.1;
-        proxy_set_header   Host              127.0.0.1:8765;
+        proxy_set_header   Host              127.0.0.1:8766;
         proxy_set_header   X-Forwarded-For   $proxy_add_x_forwarded_for;
         proxy_set_header   Connection        "";
         proxy_read_timeout 15s;
```


---

## 5. 关联上下游调用链补充证据

_如需补充未修改的上下游调用方源码，可通过 `--files path1,path2` 附加_

---

## 6. 给 Engine C (ChatGPT) 的独立盲审指令 (`code-review`)

请你作为 **与代码实现完全物理隔离的独立审查官（Engine C）**，对上述 `git diff` 执行生产级静态审查：

1. **严苛盲审原则**：
   - **禁止替实现者辩护**，禁止复述代码做了什么；只报告可定位、有代码证据、可推导触发场景的真实问题与待确认风险。
   - 逐项核查：需求与设计符合性、空值/边界/精度/时点语义、分层与职责越界、API 与向后兼容、DDL/迁移/事务/幂等/并发、服务端身份与权限隔离、超时/错误处理与可维护性。
2. **按固定结构输出**：
   ```text
   ## 审查结论
   结论：PASS | REVISE | WAITING_HUMAN | NEED_INPUT
   requires_human：true | false

   ## Findings（按 Blocker/P0 → Major/P1 → Minor/P2 → Info/P3 排序）
   [等级] 标题
   位置：repo/path/to/file:行号（或函数/类名）
   证据：指出 diff 中的具体代码行为
   场景：什么输入/时序/并发/异常状态下触发
   影响：对业务、资金风控、数据安全或兼容性的影响
   建议：最小必要修复方案
   置信度：高 | 中 | 低

   ## 待确认风险 (UNKNOWN)
   ## 三仓库文档同步检查建议
   ```
3. **生成投喂回 Gemini 的修复收口包 (`FIX_VERIFY_PACK`)**：
   - 若结论为 `REVISE`，在回答末尾输出一个独立的 ` ```markdown ` 代码块，列出给 **Engine G (Gemini)** 的 **【双引擎:收口】最小修复指令卡与回归验证清单**。
