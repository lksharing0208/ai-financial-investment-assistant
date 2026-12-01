# AGENTS.md — AI 金融投资研发助手

本仓库负责金融投资研发 Agent、Skills、项目 Adapter、任务编排与接力状态。通用跨客户端协议以 [ai-software-workbench 网页端与客户端协同接力规范](https://github.com/lksharing0208/ai-software-workbench/blob/main/docs/网页端与客户端协同接力规范.md) 为唯一权威来源。

## 任务开始前

1. 读取 handoffs/ACTIVE_TASK.json。用户明确指定 task_id 时，以用户指定为准，并检查活动任务冲突。
2. 读取对应 handoffs/<TASK_ID>/state.json、evidence-bundle.md、next-prompt.md。
3. 读取本项目 Adapter、相关 Specs 和目标仓库当前 main 的真实文件。
4. 核验每个仓库的真实 URL、分支、完整 40 位基线 SHA、当前 HEAD 和工作区状态。
5. 若业务源码、Specs、迁移或配置在冻结基线后变化，暂停并重新勘探；只允许忽略编排仓库 handoffs/** 的元数据提交。
6. 核验当前客户端实际模型 ID、思考档位、工具权限和 Reviewer 独立性；逻辑 Profile 不等于实际模型 ID。

## 唯一接力目录

- 当前任务只使用根目录 handoffs/；ACTIVE_TASK.json 仅是活动任务指针。
- 每个任务使用独立目录：state.json、evidence-bundle.md、diff.patch、next-prompt.md、artifacts/、decisions/、reviews/。
- 禁止新建或继续写入 ai-agent/dev-skills/handoff-packs/、review-handoffs/、LATEST_*.md、NEXT_PROMPT.md 等旧式全局快照。
- 通用模板和生成脚本维护在 ai-software-workbench；本仓库通过 Adapter 引用，不复制另一套协议。
- 子仓库只记录本仓库任务状态引用和自己的真实 SHA，不复制第二份 ACTIVE_TASK。

## 单写者与独立评审

- 同一文件范围同一时段只有一个主写者；领取 writer_lease 后方可修改，完成后释放。
- Reviewer 对被审产物只读。实现者、参与实质编写的子代理/模型不得对自己的产物签独立 PASS。
- 不同客户端、会话或角色标签不能证明模型独立；无法核验实际模型身份时，标记 WAITING_INPUT / WAITING_APPROVAL。
- 设计 Review、代码 Review、测试、构建、联调、业务验收和生产验证分别记录，不能互相替代。

## 金融项目硬约束

- 以用户本轮明确裁定和当前确认的 Specs 为业务基线；历史任务只作证据，不覆盖当前规则。
- 不编造行情、财务、指标、回测或生产验证结果；缺失/过期/冲突数据显式标记。
- Front 只访问 Backend；Backend 管账户/持仓/交易/风控；MCP 管行情、指标与确定性研究证据。
- 不自动下单，不擅自修改风险阈值、账户权限或人工裁定。
- 数据库迁移、生产数据、资金、账户、交易、部署和 CI/CD 必须有明确授权。
- 当前金融工作区按任务授权的 main 分支基线操作；不创建新分支、不强推，除非用户明确改变策略且仓库保护规则允许。

## 交付要求

每棒更新 state.json、evidence-bundle.md、next-prompt.md；记录真实 URL/branch/SHA、变更文件、Diff、命令/退出码、未执行项、剩余风险和下一步。没有证据不得标记通过。

## 接力实操补充（2026-12-01）

- 操作步骤以 [工作台接力实操手册](https://github.com/lksharing0208/ai-software-workbench/blob/main/docs/网页端与客户端接力实操手册.md) 为准，状态契约仍以工作台协同接力规范和 Schema 为准。
- 普通问答/纯投资研究不创建研发任务；涉及项目 Specs、Skills、源码或多仓交付时，才在本仓库 handoffs/ 建立唯一 task_id。
- 每棒先核验 ACTIVE_TASK、state、授权、模型 runtime_model_id、完整仓库 SHA、工作区和 writer_lease；任何漂移先暂停。
- 网页端 Review 仅基于可读取的提交和 Diff；本地未提交改动必须由桌面端提供脱敏补丁、SHA-256 和真实验证证据。
- 任务等待审批/Review/输入时保留活动指针；只有 COMPLETED/CANCELLED 才清空。独立 Review 按真实模型 ID 排除全部作者。
