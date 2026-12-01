# 双引擎与异构独立评审规范

## 1. 适用原则

HYBRID、GPT_FULL、GEMINI_FULL 是研发模式。Engine C / Engine G 是职责角色，不是固定客户端或固定模型。逻辑 Profile 与实际模型 ID 分开记录，Reviewer 必须按真实模型身份排除所有作者。

## 2. 标准阶段分工

| 阶段 | 可承担角色 | 必须遵守 |
|---|---|---|
| 需求/设计 | GPT 或 Gemini 主设计者 | 读取真实勘探证据和用户裁定 |
| 设计 Review | 未参与设计编写的异构模型 | 只读设计和源码，输出 PASS/REVISE/BLOCK 与证据 |
| 实现 | 当前授权的唯一代码写者 | 严格遵循文件范围和项目 Adapter |
| 代码 Review | 未参与被审 Diff 编写的独立模型 | 读取完整 Diff，禁止替实现者辩护或修改被审源码 |
| 修复 | 原实现者或新授权写者 | 逐条关闭 Findings，生成新的 Diff |
| 验证/交付 | 有相应工具权限的客户端 | 记录实际命令、环境、退出码和未执行项 |

## 3. 文件总线

唯一任务目录是编排仓库根目录 handoffs/<TASK_ID>/：

- state.json：状态、模式、授权、模型身份、仓库 SHA 和下一棒。
- evidence-bundle.md / diffs/<repo>.patch：真实证据和补丁。
- artifacts/：需求、设计、实现计划。
- decisions/：人工裁定。
- reviews/：独立 Review 和复审记录。
- next-prompt.md：下一棒最小提示词。

活动指针为 handoffs/ACTIVE_TASK.json。不得使用 .agents/handoff-packs/LATEST_* 或 review-handoffs。

## 4. 独立性判定

1. 记录产物的作者客户端、模型 Profile、实际 runtime_model_id 和身份核验状态。
2. 将所有参与实质编写的模型加入 author_models。
3. Reviewer 必须从作者集合中排除；不同客户端、会话或角色名不能证明模型不同。
4. 实际模型 ID 未核验、模型身份重叠或无法读取真实 Diff 时，结论只能是 WAITING_INPUT / BLOCKED，不得签独立 PASS。
5. 子代理、工具代理或其他模型对产物有实质贡献时，也计入作者集合。

## 5. 阶段结束

当前模型先写完整阶段产物和证据，再更新 state/evidence/next-prompt，释放 writer_lease。提示词只包含任务 ID、文件指针、下一步目标和硬约束，不复制整段历史聊天。

完整协议与 Schema 由 ai-software-workbench 维护。