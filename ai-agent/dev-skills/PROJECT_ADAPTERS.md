# 项目适配器目录

项目适配器将项目专属模块、技术栈和编码规则与通用研发流程隔离。协调器按任务读取真实仓库与 Adapter，不得将某项目规范套用于其他项目。

## 使用规则

1. 用户明确提供项目名、仓库 URL 或工作区根目录时优先。
2. 任务 state.repos 是本轮仓库映射的权威来源；本表只提供默认定位线索。
3. 每次任务必须核验 GitHub URL、main 分支、完整 SHA 和真实文件，不得只按仓库别名猜测。
4. 一个任务涉及多个项目时，分别加载 Adapter，明确 API、数据、身份、事务和发布边界。
5. 仓库名称相近但 URL 不同，视为不同仓库；不得自动替换。

## AI 金融投资研发助手项目映射

| 角色 | 仓库 | 说明 |
|---|---|---|
| 编排与研发 Agent | ai-financial-investment-assistant | Skills、项目 Adapter、handoffs/任务状态 |
| 产品 Specs / 规则 | ai-finance-assistant | 业务规格、策略、架构和接口契约 |
| Front | ai-finance-front | 前端唯一业务入口为 Backend |
| Backend | ai-finance-backend | 用户、账户、持仓、交易、风控 |
| MCP 当前任务仓库 | state.repos 中明确指定 | 当前活动任务使用 mcp-server-finance-data |
| 另一个 MCP 仓库 | mcp-finance-data | 与 mcp-server-finance-data 是不同仓库；旧产品文档仍有引用，需按任务明确选择 |

特别说明：

- ai-finance-front 是当前 Front 仓库名；ai-finance-frontend 只在旧目录/历史文档中出现，不得当作同名 GitHub 仓库。
- mcp-server-finance-data 与 mcp-finance-data 是两个独立仓库。当前 TASK-20261201 的 state 指向 mcp-server-finance-data；其他任务必须以自己的 state.repos 为准。
- ai-finance-assistant 是 Specs 仓库，不是 MCP 服务仓库。
- 不得仅凭某个 README 的旧名称修改当前任务的 MCP 仓库映射。

## 新项目接入

按 references/project-adapter-template.md 新建独立目录。通用 Skill 不因新项目接入而写入项目专属模块名、包名、响应体或数据库规则。