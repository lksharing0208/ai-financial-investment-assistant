# 自然语言任务路由

## 路由原则

- 默认识别用户自然语言中的项目、目标、范围、阶段和授权；用户明确指定角色/阶段时优先。
- 复杂研发任务先读取 ACTIVE_TASK 与 state，不凭聊天摘要猜测上游。
- 一次只指定一个主角色；辅助 Skills 按需加载，通常最多 3 个。
- 任务缺少项目、源码、权限或关键业务裁定时进入 WAITING_INPUT，不补造事实。

## 阶段路由

| 用户意图 | 阶段 | 主 Skill | 必须更新 |
|---|---|---|---|
| 盘点仓库、查入口、查调用链 | exploration | dual-engine | 仓库基线与工程事实 |
| 澄清需求、梳理功能 | requirement_design | req-clarify | 需求范围、验收、待确认项 |
| 概要/详细设计、接口/DDL | architecture_design | design-outline / design-detail | 设计、数据/接口契约 |
| 独立审设计 | design_review | design-review | reviews/design-review-rN.md |
| 编码/重构 | implementation | code-implement | 真实源码与 Diff |
| 独立审代码 | code_review | code-review | reviews/code-review-rN.md |
| 修复审查问题 | bugfix | code-implement | Findings 对照与新 Diff |
| 测试/构建/联调 | verification / service_integration | test / integration Skills | 实际命令、环境、退出码 |
| 验收/交付 | final_acceptance / delivery | validator / dual-engine | 验收记录与最终交付 |

## 旧式触发词兼容

- 【双引擎:勘探】→ exploration
- 【双引擎:设计】→ requirement_design / architecture_design
- 【双引擎:审设计】→ design_review
- 【双引擎:实现】→ implementation
- 【双引擎:审代码】→ code_review
- 【双引擎:收口】→ bugfix / verification / delivery
- 【确认】只表示用户确认当前明确列出的事项，不自动扩大实施、数据库、生产或交易授权。

## 接力路径

所有阶段读写编排仓库 handoffs/<TASK_ID>/state.json、evidence-bundle.md、diff.patch、next-prompt.md。活动指针仅为 handoffs/ACTIVE_TASK.json。禁止写入 handoff-packs/LATEST_* 或 review-handoffs。