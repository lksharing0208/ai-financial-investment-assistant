# Evidence Bundle：TASK-20261201-BACKTEST-TRADING-DESIGN

生成/核对时间：2026-12-01 16:27（UTC+08:00）
阶段：design_review；模式：HYBRID；风险：L3
上一棒：Codex / Astra（High；实际 runtime_model_id 未核验）

## 仓库基线

| 仓库 | 角色 | 分支 | 任务基线 SHA | 观察 HEAD SHA | 状态 |
|---|---|---|---|---|---|
| ai-financial-investment-assistant | 编排/设计 Specs | main | dcbb4c75112c25f5f82749f3745dae5b53728dfe | 13fd1e3249124e67b531a18729fee82b8d2196ff | clean |
| ai-finance-backend | Backend | main | 6a784c4c0805c3ec6eef728e8e4a669f5a9966ae | 同基线 | clean |
| ai-finance-front | Front | main | 94a73de384f30b93b957897c911dba6b384d1777 | 同基线 | clean |
| mcp-server-finance-data | MCP | main | 561d4b6df5941e704e6565467d5877f3dc79e17a | 同基线 | clean |
| ai-finance-assistant | Specs | main | 0e8573afc6246dcafc94ae83bef6da6b584aaa5c | 同基线 | clean |
| ai-software-workbench | 接力协议 | main | e9b835d357e0211f7032d80c7e05b89204cc7f6c | c3f548c5f20a2bc1b6576ec0e0f6d7bb6052296d | clean |

## 基线差异说明

ai-financial-investment-assistant 的任务代码基线 dcbb4 与观察 HEAD 13fd1e 之间只有 1 个提交。GitHub compare 已核实该提交只新增 handoffs/ACTIVE_TASK.json、README、evidence、next-prompt、state 等接力元数据，没有业务源码差异。恢复任务时仍须重新核对当前 main。

当前任务指定 MCP 仓库为 mcp-server-finance-data。mcp-finance-data 是另一个独立仓库，不得混用其 SHA 或代码。

## 本轮设计产物

- 回测需求：docs/screener/回测与策略验证需求.md
- 数据库设计：docs/screener/回测数据库设计.md
- PostgreSQL DDL：docs/screener/回测数据库设计.sql
- 数据契约：docs/screener/回测与实盘数据契约.md
- 交易模拟规则：docs/screener/交易模拟规则与订单记录.md
- 人工裁定：docs/screener/当前演进基线与人工裁定.md
- 本轮任务需求和授权细节：artifacts/需求设计.md、decisions/人工门禁.md

## 验证状态

- 独立设计 Review：not_run
- pytest / typecheck / build：not_run
- Alembic / 数据库升级：not_run，且未授权
- CI/CD / 部署：not_run，且未授权
- 生产历史回测 / 真实交易：not_run，且未授权

## 下一步

Antigravity 接手后先核验 state 与当前 main SHA，确认实际模型 ID 和 Review 独立性；只审查数据库关系、DDL、精度、外键、索引、租户隔离、事务/幂等和四仓契约。审查报告写入 reviews/r1.md。