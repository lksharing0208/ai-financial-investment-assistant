# 下一棒接力卡：TASK-20261201-BACKTEST-TRADING-DESIGN

目标客户端：Antigravity
逻辑模型 Profile：Carbon；实际模型 ID：UNKNOWN（接手时必须在客户端核验）
思考档位：High（接手时核验）
模式/风险：HYBRID / L3

## 必读
1. handoffs/ACTIVE_TASK.json
2. handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/state.json
3. handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/evidence-bundle.md
4. 如存在，读取 diffs/<repo>.patch；当前设计阶段无业务代码 Diff
5. artifacts/需求设计.md 与 decisions/人工门禁.md
6. docs/screener/回测与策略验证需求.md、回测数据库设计.md、回测数据库设计.sql、回测与实盘数据契约.md、交易模拟规则与订单记录.md
7. docs/screener/当前演进基线与人工裁定.md

## 唯一目标
独立审查回测数据库设计、DDL、资金模拟口径和四仓契约；输出 P0/P1/P2/P3 Findings 及 approved / rejected / blocked 结论。报告写入 reviews/r1.md。

## 硬约束
- 以 state.repos 当前 main SHA 为审查基线；业务源码或 Specs 继续变化时先暂停。
- Reviewer 必须未参与本轮设计编写；实际模型身份未核验不得声称独立。
- 只读审查，不修改业务源码，不创建 ORM/Alembic migration，不执行数据库升级/降级。
- 不执行 CI/CD、部署、生产历史回测、账户资金写入、真实下单或交易。
- D01-D17 保持不变；回测专用 backtest_* 表族与实盘账本隔离。
- 未执行的测试/迁移/回测明确标记 not_run。

完成后更新 reviews/r1.md、state.json、evidence-bundle.md 和 next-prompt.md，并释放 writer_lease。