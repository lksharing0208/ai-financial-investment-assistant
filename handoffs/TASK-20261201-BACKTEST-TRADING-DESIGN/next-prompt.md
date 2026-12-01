# 下一棒接力卡（Next Hop Prompt）：TASK-20261201-BACKTEST-TRADING-DESIGN

> **目标客户端**：Antigravity  
> **推荐模型与思考等级**：Carbon（High）  
> **研发模式 / 风险等级**：HYBRID / L3（金融核心业务）  
> **本轮任务目标**：基于已冻结的回测数据库、资金模拟模式及首笔入场风险/加权成本字段，执行独立设计审查并给出放行或整改清单

## 必读上下文（仅读以下指针，勿凭空猜测）
1. 状态锚点：`handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/state.json`
2. 证据包：`handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/evidence-bundle.md`
3. 冻结裁定：`docs/screener/当前演进基线与人工裁定.md`
4. 核心设计：`docs/screener/回测数据库设计.md`、`docs/screener/回测数据库设计.sql`、`docs/screener/回测与实盘数据契约.md`、`docs/screener/交易模拟规则与订单记录.md`

## 不可突破的硬约束
* 严格遵守已冻结的人工裁定与四仓 SHA 基线（见 `state.json`）。
* 遵循 `HYBRID` 独立评审铁律：如发现回测与实盘口径、DDL 精度/约束或资金模拟模式存在闭环漏洞，标记为 P0 并退回整改；无 P0 后方可批准进入 `Antigravity / Neon (High)` 研发实施规划阶段。
* 评审记录请落盘至 `handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/reviews/r1.md`，不再写入旧 `review-handoffs/` 或 `handoff-packs/`。

## 期望输出格式
1. **门禁结论**：`approved` / `rejected` / `blocked`（一句话说明依据）。
2. **问题清单**：按 P0 / P1 / P2 标明具体文档/SQL 字段与修改建议。
3. **本轮新增冻结裁定（≤ 10 行）**：供同步至 `state.json` 与人工裁定文档。
