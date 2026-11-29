# 项目适配器目录

项目适配器将项目专属的模块、技术栈和编码规则与通用研发流程隔离。协调器按项目加载对应适配器，不得将某项目的规范套用到其他项目。

## 使用规则

1. 优先依据用户明确提供的项目名、仓库地址或工作区根目录识别项目。
2. 通过本目录查找对应适配器；未找到时使用 `references/project-adapter-template.md` 约定的通用识别方式。
3. 适配器中的路径仅是定位线索。每次任务必须检查当前工作区路径是否存在并读取真实文件。
4. 一个任务涉及多个项目时，每个项目分别加载适配器，并明确跨项目 API、数据和事务边界。
5. 项目规范冲突时记录来源、适用范围和证据，不能将不同模块的规范简单合并。

## 已接入项目

| 项目 ID | 项目名称 | 适配器 | 用途 |
|---|---|---|---|
| `ai-finance-investment-assistant` | AI金融投资助手 | `project-adapters/ai-finance-investment-assistant/README.md` | A 股金融投资助手（MCP `mcp-server-finance-data` / Backend / Front / Assistant 契约仓） |

## 新项目接入

按 `references/project-adapter-template.md` 新建独立目录。通用 Skill 不因新项目接入而添加项目专属模块名、包名、响应体或数据库规则。
