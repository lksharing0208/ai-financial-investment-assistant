# AI金融研发助手 Skills

本目录是研发 Agent、通用 Skills 和项目 Adapter 的唯一源码目录。通用阶段职责由本目录定义；跨客户端状态协议由 ai-software-workbench 统一维护。

## 核心入口

- COORDINATOR.md：任务识别、主角色和阶段协调。
- WORKFLOW.md：阶段状态机、人工门禁和交付条件。
- DUAL_ENGINE.md：异构模型独立 Review 和接力要求。
- QUALITY_REVIEW.md：代码/设计质量标准。
- ENGINEERING_CONTEXT.md：工程事实与证据边界。
- project-adapters/：项目专属仓库、模块和编码规范。
- gen-handoff-pack.sh：兼容入口，转调工作台统一 handoff builder，不再写旧目录。

## 统一接力路径

唯一活动指针为仓库根目录 handoffs/ACTIVE_TASK.json。任务目录为 handoffs/<TASK_ID>/，包含 state.json、evidence-bundle.md、diffs/<repo>.patch、next-prompt.md、artifacts/、decisions/ 和 reviews/。

## 本地使用

设置 AI_SOFTWARE_WORKBENCH_ROOT 指向 ai-software-workbench 仓库后：

~~~bash
bash ./.agents/gen-handoff-pack.sh --task-id TASK-YYYYMMDD-TOPIC --title "任务标题" --stage exploration
~~~

也可以直接运行工作台 scripts/build_handoff.py。生成脚本只采集仓库状态和 Diff，不执行测试、构建、CI/CD、数据库、生产或交易操作。

模型 Profile 与客户端实际模型 ID 分开记录；模型身份无法核验时标记 UNKNOWN。