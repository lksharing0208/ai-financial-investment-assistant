# 证据包（Evidence Bundle）：TASK-20261201-BACKTEST-TRADING-DESIGN

> **生成时间**：2026-12-01T08:20:00Z  
> **当前阶段**：`design_review` ｜ **研发模式**：`HYBRID` ｜ **风险等级**：`L3`  
> **上一棒执行**：Codex / Astra（High）

## 1. 四仓基线快照（Commit SHA）
| 仓库 | 分支 | Commit SHA | 说明 |
| :--- | :--- | :--- | :--- |
| `primary`（总控文档仓） | `main` | `dcbb4c75112c` | 冻结首笔入场风险与加权成本字段 |
| `backend`（FastAPI 后端） | `main` | `6a784c4c0805` | 同步首笔入场风险与加权成本字段 |
| `front`（Vue 3 前端） | `main` | `94a73de384f3` | 冻结候选池人工裁定并同步设计契约 |
| `mcp`（金融数据 MCP） | `main` | `561d4b6df594` | 冻结候选池人工裁定并同步设计契约 |

## 2. 本轮关键设计契约指针（Pointer-First）
* **回测与策略验证需求**：`docs/screener/回测与策略验证需求.md`
* **回测与实盘数据契约**：`docs/screener/回测与实盘数据契约.md`
* **交易模拟规则与订单记录**：`docs/screener/交易模拟规则与订单记录.md`
* **回测数据库设计与 DDL**：`docs/screener/回测数据库设计.md`、`docs/screener/回测数据库设计.sql`
* **回测工作台交互与页面设计**：`docs/screener/回测工作台交互与页面设计.md`
* **实盘交易工作台需求与交互设计**：`docs/screener/实盘交易工作台需求与交互设计.md`
* **已冻结人工裁定**：`docs/screener/当前演进基线与人工裁定.md`
* **历史独立设计审查**：`docs/screener/独立设计审查.md`

## 3. 确定性校验说明
* 本轮为设计契约与 DDL 冻结阶段，进入编码前须先通过本轮独立设计审查并形成实施规划（`Antigravity / Neon High`）。
* 后续进入编码与提测阶段时，统一通过 `scripts/build_handoff.py` 自动刷新 `git diff --stat` 与单测运行日志。
