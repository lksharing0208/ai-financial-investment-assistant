# AI金融投资助手项目适配器

## 项目身份

- project_id：ai-financial-investment-assistant
- 编排仓库：https://github.com/lksharing0208/ai-financial-investment-assistant
- 通用接力协议：https://github.com/lksharing0208/ai-software-workbench/blob/main/docs/网页端与客户端协同接力规范.md
- 唯一活动状态：仓库根目录 handoffs/ACTIVE_TASK.json

## 仓库映射

| 角色 | 仓库 | 职责 |
|---|---|---|
| 编排/Agent | ai-financial-investment-assistant | 研发 Skills、Adapter、handoffs |
| Specs | ai-finance-assistant | 策略、需求、接口、架构和验收规则 |
| Front | ai-finance-front | Vue 页面和交互 |
| Backend | ai-finance-backend | API、账户、交易、账本和风控 |
| MCP | 按 state.repos 精确选择 | 当前活动任务为 mcp-server-finance-data |

mcp-server-finance-data 与 mcp-finance-data 是两个独立仓库。旧 Specs/README 可能仍引用 mcp-finance-data；不得将两个仓库的 SHA、接口或代码目录混用。ai-finance-frontend 是历史名称，不是当前 Front GitHub 仓库名。

## 关键规则

- Front 只访问 Backend；不直连 MCP，不复制指标/策略/仓位/风控算法。
- Backend 是用户、账户、持仓、交易计划/日志和组合风控的权威入口。
- MCP 提供行情、指标、市场环境和确定性研究证据，不持有账户/成交账本，不执行券商委托。
- 缺失、过期、冲突或不可复核的数据必须显式标记并 fail-closed。
- 业务规则以用户本轮裁定和当前 Specs 为准；历史任务只作证据。
- 数据库、资金、账户、交易、生产和 CI/CD 操作必须有明确授权。

## 接力

跨客户端状态、Schema、证据包和生成脚本遵循工作台统一协议。当前任务状态只保存在本仓库 handoffs/；业务子仓库不得创建重复活动指针。