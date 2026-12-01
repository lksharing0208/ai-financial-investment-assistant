# Evidence Bundle：TASK-20261201-BACKTEST-TRADING-DESIGN

重基线时间：2026-12-01 16:42（UTC+08:00）
阶段：design_review；模式：HYBRID；风险：L3
上一棒：Codex / Astra（High；实际 runtime_model_id 未核验）

## 当前仓库基线（已重核）

| 仓库 | 角色 | 分支 | 当前基线/观察 HEAD |
|---|---|---|---|
| ai-financial-investment-assistant | 编排/设计 Specs | main | 903d7483796750b808c00fa206edb731f4c9c452 |
| ai-finance-backend | Backend | main | 5285e87e2a3d60d761caa8b88be116c231cfb7a9 |
| ai-finance-front | Front | main | e44d5e066f1625327ddb86643168f8d87dc17c41 |
| mcp-server-finance-data | MCP | main | 5cb6801706326dfc68f584f057c0abb6df18ac38 |
| ai-finance-assistant | Specs | main | 968cbad1372b363435cd47993f513f8f158ef85f |
| ai-software-workbench | 接力协议 | main | e20d16ca505c27ec168b90043e89afd8256b57b5 |

## 原始任务基线

| 仓库 | 初始 SHA |
|---|---|
| ai-financial-investment-assistant | dcbb4c75112c25f5f82749f3745dae5b53728dfe |
| ai-finance-backend | 6a784c4c0805c3ec6eef728e8e4a669f5a9966ae |
| ai-finance-front | 94a73de384f30b93b957897c911dba6b384d1777 |
| mcp-server-finance-data | 561d4b6df5941e704e6565467d5877f3dc79e17a |
| ai-finance-assistant | 0e8573afc6246dcafc94ae83bef6da6b584aaa5c |
| ai-software-workbench | e9b835d357e0211f7032d80c7e05b89204cc7f6c |

原始基线到当前 HEAD 的提交均已逐仓比较。变更仅为跨客户端协议、AGENTS/项目规则、Specs 接力说明、handoffs 元数据、Diff 生成器修复及历史任务包清理；Front、Backend、MCP 业务源码未改动。恢复任务仍须按当前 SHA 读取真实文件。

## MCP 仓库映射

当前任务选择 mcp-server-finance-data。mcp-finance-data 是另一独立仓库，本任务未选择；禁止混用 SHA、接口和代码。

## 本轮设计产物

- 回测需求：docs/screener/回测与策略验证需求.md
- 数据库设计：docs/screener/回测数据库设计.md
- PostgreSQL DDL：docs/screener/回测数据库设计.sql
- 数据契约：docs/screener/回测与实盘数据契约.md
- 交易模拟规则：docs/screener/交易模拟规则与订单记录.md
- 人工裁定：docs/screener/当前演进基线与人工裁定.md
- 本轮任务需求/门禁：artifacts/需求设计.md、decisions/人工门禁.md

## 验证状态

- 独立设计 Review：not_run
- pytest / typecheck / build：not_run
- Alembic / 数据库升级：not_run，且未授权
- CI/CD / 部署：not_run，且未授权
- 生产历史回测 / 真实交易：not_run，且未授权

## Diff 约定

接力生成器已改为每个仓库独立输出 diffs/<repo>.patch，避免多仓补丁拼接后不可应用。当前任务处于设计审查阶段，无业务代码 Diff，因此 state.artifacts.diff_path 为 null。

## 下一步

Antigravity 接手后先核验当前 main SHA、实际模型 ID 和 Reviewer 独立性；只审查数据库关系、DDL、精度、外键、索引、租户隔离、事务/幂等和四仓契约。审查报告写入 reviews/r1.md。