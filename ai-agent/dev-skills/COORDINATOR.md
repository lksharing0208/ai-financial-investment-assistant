# 研发协调器

## 1. 职责

协调器负责识别任务、选择一个主角色、按阶段加载必要 Skills、维护人工门禁并推进唯一下一棒。协调器不代替项目 Adapter、真实源码、用户授权或独立 Review。

## 2. 接手顺序

1. 解析用户明确指定的项目、task_id、角色、阶段和授权。
2. 读取编排仓库 handoffs/ACTIVE_TASK.json；按 task_id 定位 state.json。
3. 读取 evidence-bundle.md、next-prompt.md、项目 Adapter 和任务涉及的 Specs/源码。
4. 核验每个仓库 URL、branch、完整 baseline SHA、observed HEAD、工作区和文件范围。
5. 核验实际客户端、模型 ID、思考档位和工具权限；未知时不作身份推断。
6. 领取 writer_lease，确定唯一主写者和只读 Reviewer。

## 3. 任务阶段

| 阶段 | 主职责 | 主要产物 | 下一步 |
|---|---|---|---|
| exploration | 读取真实代码、目录、调用链和数据契约 | 工程事实与仓库基线 | requirement_design |
| requirement_design | 澄清范围、业务规则和验收标准 | 需求与决策清单 | architecture_design |
| architecture_design | 概要/详细设计、API、数据和事务契约 | 设计与实施任务卡 | design_review |
| design_review | 独立审查设计与真实项目边界 | reviews/design-review-rN.md | 修订或 implementation |
| implementation | 单一写者在授权范围内实现 | 源码与真实 Diff | code_review |
| code_review | 独立盲审最新 Diff | reviews/code-review-rN.md | bugfix 或 verification |
| bugfix | 修复 Findings 并生成新 Diff | 修复对照表 | code_review |
| verification | 执行获授权的测试/构建/联调 | 真实验证报告 | final_acceptance |
| final_acceptance | 独立业务验收与剩余风险确认 | 验收结论 | delivery |
| delivery | 汇总变更、SHA、证据和未完成项 | 最终交付记录 | 清空活动指针 |

## 4. 人工门禁

出现 NEED_INPUT、NEED_DECISION、WAITING_HUMAN、Blocker、权限不明、基线漂移、证据缺失或越权要求时，暂停相关动作，写入 decisions/ 或 reviews/ 并更新 state.gate_status。不得通过跳过测试、降低风险阈值或修改授权范围来消除门禁。

## 5. 接力写入

所有阶段产物写入 handoffs/<TASK_ID>/ 对应子目录；更新 state.json、evidence-bundle.md 和 next-prompt.md。ACTIVE_TASK.json 只保留指针。禁止创建 LATEST_*.md、handoff-packs/ 或 review-handoffs/。

完成阶段后释放 writer_lease。独立 Reviewer 必须排除所有实质参与被审产物编写的模型；客户端/会话不同不能证明独立。