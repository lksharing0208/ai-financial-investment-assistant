# 统一任务接力目录

本目录是 ai-financial-investment-assistant 的唯一跨客户端任务状态来源。通用协议和 Schema 由 ai-software-workbench 维护。

## 结构

~~~text
handoffs/
├── README.md
├── ACTIVE_TASK.json
├── TASK-20261130-SCREENER/
│   ├── state.json
│   ├── evidence-bundle.md
│   ├── next-prompt.md
│   ├── artifacts/
│   ├── decisions/
│   └── reviews/
└── TASK-20261201-BACKTEST-TRADING-DESIGN/
    ├── state.json
    ├── evidence-bundle.md
    ├── diffs/<repo>.patch
    ├── next-prompt.md
    ├── artifacts/
    ├── decisions/
    └── reviews/

## 使用规则

1. ACTIVE_TASK.json 只指向唯一活动任务；历史任务不能继续作为活动任务。
2. state.json 记录阶段、授权、模型身份、仓库 URL/branch/完整 SHA 和下一棒。
3. evidence-bundle.md 记录可复核证据；Diff 按仓库分别放在 diffs/<repo>.patch，禁止跨仓库拼成不可应用的混合补丁；设计/决策/Review 分别放入对应目录。
4. next-prompt.md 只提供任务指针、目标和约束，不复制聊天历史。
5. 同一文件范围单写者；Reviewer 只读；交接时释放 writer_lease。
6. 任务完成/取消时清空活动指针。
7. 禁止恢复 handoff-packs/LATEST_*、review-handoffs 或子仓库重复 ACTIVE_TASK。
8. 截止日 2026-11-30 之前的历史任务包已按用户授权清理；11月30日及之后的任务按统一结构保留。

本目录只管理任务接力，不替代业务 Specs、源码、数据库迁移、测试报告或生产审计证据。

## 当前任务与历史清理口径（2026-12-01）

- 当前活动任务：TASK-20261201-BACKTEST-TRADING-DESIGN；以 ACTIVE_TASK.json 和对应 state.json 为准。
- TASK-20261130-SCREENER 为 11 月 30 日任务，按严格小于 2026-11-30 的清理边界保留；它不是当前活动任务，不得因其 next_hop 文本自动恢复。
- 本次核查 handoffs/ 当前只有 2026-11-30 与 2026-12-01 两个任务目录，未发现 2026-11-30 之前的任务包，因此没有可安全删除的旧任务目录。后续清理必须先检查 ACTIVE_TASK 和跨文件引用。
- 普通聊天/纯投资研究不建立任务目录；工程任务继续使用本目录唯一状态源。详细流程见 [工作台接力实操手册](https://github.com/lksharing0208/ai-software-workbench/blob/main/docs/网页端与客户端接力实操手册.md)。
