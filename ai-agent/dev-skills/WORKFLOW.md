# 研发阶段工作流

跨客户端状态契约以 ai-software-workbench 的网页端与客户端协同接力规范和 handoff-state.schema.json 为准。本文件只定义金融研发项目的阶段顺序和门禁，不重复实现状态存储。

~~~text
用户需求
  -> exploration（真实仓库/源码/基线）
  -> requirement_design（需求/业务裁定）
  -> architecture_design（概要/详细设计）
  -> design_review（独立设计审查）
  -> implementation（单写者）
  -> code_review（独立代码盲审）
  -> bugfix（修复并重新审查）
  -> verification（测试/构建/联调）
  -> final_acceptance（独立业务验收）
  -> delivery（提交与交付）
~~~

## 阶段规则

1. 每阶段开始读取活动指针、state、证据包、项目 Adapter 和必要源码。
2. 每个仓库都记录真实 URL、分支、完整 SHA 和工作区状态。
3. 需求、设计、实现和验证按阶段授权；用户未授权的动作不得执行。
4. 代码实现保持单写者；代码作者不得对自己的产物签独立 Review PASS。
5. 评审基于最新完整 Diff 和真实上下文；修复后必须审查新 Diff。
6. 测试、构建、联调、历史回放、样本外验证和生产验收分别记录。
7. 任何 P0/Blocker、权限不明、关键输入缺失或基线漂移均暂停推进。
8. 金融业务规则、风险阈值、账户和交易授权以用户确认和当前 Specs 为准。

## 交接产物

每棒更新 handoffs/<TASK_ID>/state.json、evidence-bundle.md、next-prompt.md；阶段报告写入 artifacts/ 或 reviews/。活动指针只保存在根目录 handoffs/ACTIVE_TASK.json。任务完成/取消时清空指针。