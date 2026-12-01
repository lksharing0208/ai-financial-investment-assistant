# 下一阶段接力提示词

【HYBRID / 回测与实盘交易独立设计审查】
任务：TASK-20261201-BACKTEST-TRADING-DESIGN

执行终端：Codex。使用当前可用高能力模型及高思考强度；独立审查应由未独立编写全部设计的引擎完成。

读取：
1. ai-financial-investment-assistant/docs/screener/README.md 及回测与实盘交易全部设计文件。
2. ai-financial-investment-assistant/ai-agent/dev-skills/handoff-packs/TASK-20261201-BACKTEST-TRADING-DESIGN/需求设计.md、人工门禁.md。
3. ai-finance-assistant/docs/十五五核心板块候选池工作台/README.md 及回测/交易规格。
4. ai-software-workbench/verticals/finance/DOMAIN.md 与中文交付规范。
5. 四仓最新 main 的回测、策略、成交、风险、账户、持仓、交易日志和前端页面真实源码。

只做独立设计审查。重点检查 D01–D17 继承、历史PIT数据、回测时点、单股/批量/组合资金模拟、订单与交易回合、D12–D15入场计划、移动止损与2.5R目标待裁定、T+1和成交模型、实盘账本隔离、D16存储可行性、Backend三交易日与D15冲突、D17样本外验证。

输出《独立设计审查.md》，逐项列明事实与文件路径、问题等级、修订建议、待人工裁定、存储阻断及关闭条件。不得修改业务源码、新增表、新建分支、执行CI/CD、运行生产回测或真实交易。
