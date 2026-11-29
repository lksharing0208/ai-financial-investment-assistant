# TASK-20261124-SCREENER-V2 · GPT 实施任务卡

执行引擎为 GPT（Engine C），独立审查引擎为 Gemini（Engine G）。当前阶段为 /plan，业务实现与运行验证待执行。

参考同目录 LATEST_DESIGN.md 和 参数基线.md；逐条对照真实源码。用户允许直接移除旧选股业务与参数。保留用户其他改动与历史数据。

| 任务 | 入口与新增事实 | 实现约束 | 验收与输出 |
|---|---|---|---|
| 刷新勘探 | 核对四仓与已有 diff；全局旧勘探为演示任务 | 记录本轮起点，区分已有改动 | 生成当前任务勘探记录 |
| MCP | core.py、kline_patterns.py、strategy_engine.py、strategy_daily.py、候选REST/tool与规则配置；g2～g4仍读当前日 | 执行设计中时点、数据质量、必要规则缺失策略；生产路径全部统一 | 边界与逐日前缀测试、回放覆盖报告 |
| Backend | trend-pullback 候选服务、strategy_operations.py、decision_loader 与 dashboard | 传递同一证据；预检/提交均绑定权威计划及账户、价格、日期 | API契约、价格变化、并发幂等与拒绝场景 |
| Frontend | IndicatorScreenerView、PullbackCandidatePool、ScreenerCandidateDetail、API类型与其它候选入口 | 退出旧池与规则合成；只展示服务端结果 | 正常、缺失、待确认、过期与失效；typecheck/build |
| specs 与交付 | 同步三仓 README、契约及代表性样例 | 旧历史版本可追溯；无破坏性数据迁移 | 汇总改动、未完成及验证状态，用 gen-handoff-pack.sh 生成真实 diff 给 Gemini 独立复审 |
