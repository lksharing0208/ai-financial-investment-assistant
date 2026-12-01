# 回测与实盘交易需求设计

任务：TASK-20261201-BACKTEST-TRADING-DESIGN

本轮新增需求澄清：明确允许回测模块新增专用业务表。数据库归属 Backend 现有 PostgreSQL 业务库，新增 14 张 backtest_* 表；MCP 负责计算，Backend 负责鉴权、编排和结果持久化。上一轮评审中“不得新增表”的限制性建议不再约束本轮新增需求。D16 继续约束候选事件日常发布，不禁止独立回测结果表。

## 当前设计入口
- docs/screener/回测与策略验证需求.md
- docs/screener/回测工作台交互与页面设计.md
- docs/screener/交易模拟规则与订单记录.md
- docs/screener/实盘交易工作台需求与交互设计.md
- docs/screener/回测与实盘数据契约.md
- docs/screener/回测验收与参数研究计划.md
- docs/screener/回测数据库设计.md
- docs/screener/回测数据库设计.sql
- docs/screener/参考基线文件.md

D01–D17 业务规则保持不变。回测模拟数据与实盘账本逻辑隔离。当前仅提交设计和 DDL，不创建 ORM/Alembic migration，不执行数据库升级、CI/CD 或真实交易。
