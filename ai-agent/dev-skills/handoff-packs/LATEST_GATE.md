# R3 人工门禁 · TASK-20260417-SCREENER-V22-V30-EVOLUTION

- project = ai-finance-investment-assistant
- repository = mcp-server-finance-data、ai-finance-backend（消费影响）
- module = 东方财富 PIT 财务同步与正式选股/买入财务准入
- current_stage = finance-human-gate
- current_substage = R3 补充复审
- task_status = WAITING_APPROVAL
- stage_status = WAITING_HUMAN
- requires_human = true
- checkpoint = .agents/handoff-packs/TASK-20260417-SCREENER-V22-V30-EVOLUTION-state.json

R3-01 证实当前写入会把缺商誉或短债证据改写为可通过红线的数值，正式候选与买入预检均可消费。R3-02 至 R3-04 另证实披露时点、实时估值和跨期组合存在缺陷。复审记录见 `LATEST_FIX.md`。上一轮 1-A、2-A、3-B 只记录原授权，本轮新增的东财数据处置尚待确认。

交付方报告同步本地 430 条财报、43 条预告并重算 2026-11-27。现有库主键、被覆盖版本、衍生快照范围和买入预检或录入影响未在本轮核验。发布继续暂停。

请数据责任人确认一个处置范围。建议先批准在隔离副本核对东财 PIT 批次、被覆盖版本、2026-11-27 快照及实际受影响日期，形成主键和影响清单后单独批准目标库处置。若需立即停用该批次的正式消费，请指定目标环境、时间范围和应失效的快照边界。资金、持仓和已录入交易保持原始审计记录，核对影响通过只读证据进行。人工确认不能代替缺陷修复及独立复审。

**唯一恢复动作**：数据责任人明确回复隔离核验范围，或指定需立即停用消费的目标环境与时间范围。

---

# 复审放行门禁 · TASK-20260417-SCREENER-V22-V30-EVOLUTION

代码复审为 REVISE。发布门禁为 WAITING_HUMAN，requires_human 为 true。已确认的 1-A、2-A、3-B 继续有效。

## 本轮需要的数据处置决定

本地库已经清理 1,341,239 条非核心日线。当前市场门禁用同一日线表计算全市场宽度，清理后其分母变为核心池。使用备份按源码口径重算，2026-11-19 从 601/4966 变为 149/418。实际成交影响未知。该问题独立于已批准的选股池清理范围。

请数据责任人决定本地已受影响日期的处置方式：从备份在隔离库生成并核准全市场宽度聚合及其覆盖范围后，再安排受控补录；或将缺全市场证据的日期标记为不可复算并阻断相应正式市场门禁。若采用其他权威全市场数据源，请给出来源及覆盖日期。任何实际回填或整库恢复的目标及范围另行落实。期间可继续做代码修复和隔离验证。

复审证据与待修项见同任务 GPT 复审报告 05-fix-r2.md（标准接力文件 LATEST_FIX.md）。本轮未修改业务代码或数据库。

---

## 上一轮门禁原文（历史记录）

## 任务交接头
task_id：TASK-20260417-SCREENER-V22-V30-EVOLUTION
project：ai-finance-investment-assistant
module：mcp+backend+frontend+specs
current_stage：human-gate
current_substage：code-implement
task_status：RUNNING
stage_status：PASS
requires_human：false
checkpoint：.agents/handoff-packs/LATEST_DELIVERY.md
next_action：人工门禁已由用户明确授权解除（1-A、2-A、3-B），F01–F13 全部修复与数据库备份/迁移/清理已完成并写入 LATEST_DELIVERY.md，交回 Engine C (ChatGPT) 独立复审

## gate_reason（触发原因与证据路径）
1. **F01（Blocker/P0 · 合成财务数据与隔离边界）**：
   - 证据路径：`review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md` (F01)、`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:1848`、`application/screening/fundamental_engine.py:26,90,113,137`、`scripts/sync_financials_pit.py:27`。
   - 触发原因：`trend_pullback_candidates` 及 `sync_financials_pit.py` 在缺失财报时调用了确定性合成函数 `build_deterministic_financial_pit_for_stock`（`source="pit_baseline"`），导致缺失真实披露时仍能获得“财务准入通过”并可能覆盖真实负面预告。需人工确认生产环境权威 PIT 财务数据源、合成数据隔离方式，以及是否需要对本地/目标数据库排查或清理 `source="pit_baseline"` 记录。
2. **F02（Blocker/P0 · 买入预检与买入录入双门禁边界）**：
   - 证据路径：`review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md` (F02)、`ai-finance-backend/app/api/v1/strategy_operations.py:154-175`、`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:2487,2693,2723`。
   - 触发原因：MCP 预检接口尚未在逐标的响应中输出权威 `in_core_theme` 与 `fundamental_passed` 判定，且 Backend 此前仅在字段显式为 `False` 时拦截（字段缺失时放行）。需确认实盘买入录入双门禁严格 fail-closed 适用范围（仅针对 `trend_pullback` 策略买入操作，或全部策略买入操作；卖出/减仓不受影响）。
3. **F03（Blocker/P0 · 非核心股票清理排除范围、只读预演与备份责任）**：
   - 证据路径：`review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md` (F03)、`mcp-server-finance-data/scripts/purge_non_core_theme_stocks.py:30-51`、`jobs/theme_seed.py:92-212`。
   - 触发原因：`--dry-run` 预演路径此前仍执行了 `create_all()` 与 `seed_themes()` 写入操作，且清理范围需明确是否保护当前账户持仓股（`positions`）、自选观察股（`watchlist`）与基准指数，以及在本轮收口中是否**仅执行代码修复与内存/隔离库只读预演测试**（不对真实生产库直接执行 `--execute` 物理删除）。

## 已确认事实（CONFIRMED）
- **CONFIRMED**：在上一轮实现与单元测试中，仅运行了 `pytest` 内存/测试套件与 `--help` 参数检查，**未对生产/本地 PostgreSQL 数据库执行过 `scripts/sync_financials_pit.py` 或 `scripts/purge_non_core_theme_stocks.py --execute`**。
- **CONFIRMED**：GPT 独立盲审产出 `review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md`（共 F01–F03 三项 P0、F04–F12 九项 P1、F13 一项 P2）及 `LATEST_GATE.md`，明确要求：`人工门禁解除前保持 WAITING_HUMAN`。

## pending_decision（编号问题、候选方案与推荐方案）

1. **问题 1（F01 · PIT 财务数据来源与合成数据隔离措施）**
   - **方案 A（推荐）**：生产/运行态严格 Fail-Closed：从 `market_tools.py`、`fundamental_engine.py` 和 `sync_financials_pit.py` 生产链路彻底移除 `build_deterministic_financial_pit_for_stock` 合成回退；生产读取拒绝 `source="pit_baseline"` / `"synthetic"` 等未验证合成源；缺失真实披露财报时一律返回 `status="missing", passed=False`（阻断准入与正式计划），若仅有真实负面业绩预告则保留负面预告一票否决；合成数据辅助函数仅允许在 `tests/` 测试夹具中显式构造。同步脚本改为从真实 Provider（Eastmoney / AkShare / Baostock 财报与业绩预告接口）拉取，拉取失败时 fail-closed 不写入合成数据。
   - **方案 B**：保留离线种子文件导入模式（仅允许导入经人工审计签名的真实财报 CSV/JSON 快照），运行态同样禁止哈希合成数据。

2. **问题 2（F02 · 买入预检与买入录入双门禁冻结及严格校验范围）**
   - **方案 A（推荐）**：对 `trend_pullback`（含 `trend-pullback-restart` 各版本）的**买入/建仓/加仓（BUY）**预检与操作录入实施 MCP + Backend 双端严格 `fail-closed`：MCP `strategy_operation_preflight` 权威输出逐标的 `in_core_theme`、`fundamental_passed`、`fundamental_status`、`evidence_as_of` 与拒绝原因；Backend 要求 `in_core_theme === True` 且 `fundamental_passed === True`（任何缺失、`None`、非布尔、非核心板块或财务未通过均硬拦截并保证零仓位/零现金/零流水写入）；**卖出/止损/减仓（SELL）**及非本策略既有持仓风控退出不受核心板块或财报缺失阻断。
   - **方案 B**：对所有策略的买入录入均强制要求十五五核心板块与 PIT 财务双门禁。

3. **问题 3（F03 & F06 · 非核心股票清理范围、只读预演与数据库执行边界）**
   - **方案 A（推荐）**：
     1. `--dry-run`（及默认无参数）严格 **100% 只读**（不调 `create_all()`、不调 `seed_themes()`，且 `--dry-run` 与 `--execute` 在 `argparse` 中设为互斥组）；
     2. 清理前强制校验 14 个十五五核心板块、863+ 核心成分股映射及关联 ETF 快照完整性（任一核心板块缺失或 `ok=False` 立即中止并回滚，单事务原子执行）；支持可选保留列表（如自选股或指定保留代码），指数表与 ETF 核心表独立保护；
     3. **执行边界**：本轮收口仅完成 F01–F13 代码修复、Alembic 正式迁移脚本补齐与隔离测试库/内存库全面复验，**不在未经额外备份确认的情况下对本地/生产 PostgreSQL 执行 `--execute` 物理删除**。
   - **方案 B**：在修复完代码后，立即对本地配置的 PostgreSQL 数据库执行 Alembic 升级与 `--execute` 物理清理（需您提供已备份确认及责任人签名）。

## resume_from
code-implement

## 人工决策后复制给模型的恢复提示词
```markdown
【确认】
task_id：TASK-20260417-SCREENER-V22-V30-EVOLUTION
请直接读取 `.agents/handoff-packs/LATEST_GATE.md` 与 `review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md`：
- 问题编号 1（F01 财务数据来源与合成隔离）：采用方案 A
- 问题编号 2（F02 买入录入双门禁范围）：采用方案 A
- 问题编号 3（F03/F06 清理范围与数据库执行边界）：采用方案 A
人工门禁已解除，请按 F01–F03、F04–F12、F13 的顺序完成全部代码修复与逐项复验，输出包含新增文件的四仓真实 diff 至 `.agents/handoff-packs/LATEST_DELIVERY.md`（及 `LATEST_CODE-REVIEW.md`）并交回 GPT 独立复审。
```
