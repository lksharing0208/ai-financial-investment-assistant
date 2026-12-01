# 下一棒接力卡：TASK-20261201-BACKTEST-TRADING-DESIGN

目标客户端：Antigravity
模型 Profile：Carbon；实际 runtime_model_id：UNKNOWN
思考档位：UNKNOWN；模式/风险：HYBRID / L3

## 唯一目标

先核验当前 Antigravity 会话实际 runtime_model_id，并要求任务作者补齐 Codex/Astra 的实际 runtime_model_id。只有能证明 Reviewer 与全部设计作者身份不重叠时，才对以下报告进行正式独立复核：

handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/reviews/r1.md

## 接手前必须

1. 读取 ACTIVE_TASK.json、state.json、本 evidence-bundle.md 和本文件。
2. 核验五个核心仓库 URL、main、冻结 SHA、观察 HEAD 和工作区状态。
3. 核验 Reviewer 与作者的实际模型身份；不同客户端、Profile 或会话不能证明模型独立。
4. 若任一身份无法核验或存在重叠，保持 BLOCKED，不得签独立 PASS。
5. 对 F01–F12 逐项给出确认、反证或补充，不覆盖 r1.md。

## 权限边界

本棒仅允许独立复核和写入 reviews/ 及接力元数据。不得修改业务源码、Specs、DDL、ORM、Alembic、数据库或策略规则；不得运行生产回测、CI/CD、部署或真实交易。用户未明确授权前不得进入设计整改或实施。

完成后更新 state.json、evidence-bundle.md、next-prompt.md；测试/构建/迁移/回测未执行时保持 not_run。
