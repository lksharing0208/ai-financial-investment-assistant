# 自然语言任务路由

## 1. 路由原则

- 默认从用户自然语言识别任务，不要求必须使用固定前缀。
- 用户显式指定阶段/Skill 时优先使用；不得因此绕过必要的前置材料或 Review 门禁。
- 一条请求包含多个阶段时，由协调器按工作流逐阶段推进；遇到门禁立即停止。
- 项目识别后加载对应项目适配器；未识别项目时先询问，或只执行不依赖项目特定规则的通用分析。

## 2. 可选阶段前缀与双引擎一键指令

### 2.1 单阶段通用前缀

| 前缀 | Skill | 适用任务 |
|---|---|---|
| `【澄清】` | `req-clarify` | 目标、范围、验收标准尚不明确 |
| `【概要】` | `design-outline` | 模块职责、架构、主流程和方案 |
| `【详设】` | `design-detail` | 接口、字段、类、SQL、事务和异常细节 |
| `【审设计】` | `design-review` | 审查概要或详细设计 |
| `【实现】` | `code-implement` | 按已确认设计修改代码 |
| `【审代码】` | `code-review` | 静态审查代码与调用链 |
| `【待确认】` | `human-gate` | 汇总必须人工决策的事项 |
| `【确认】` | 恢复任务 | 回答门禁问题并从暂停阶段继续 |

### 2.2 ChatGPT × Gemini 双引擎一键分工前缀（详见 [DUAL_ENGINE.md](./DUAL_ENGINE.md)）

| 一键前缀 | 执行引擎 | 触发 Skill / 脚本动作 | 产出的投喂研发包 |
|---|---|---|---|
| `【双引擎:勘探】` | **Engine G** (Gemini) | `dual-engine` + `./gen-handoff-pack.sh explore` | `EXPLORE_PACK`（投喂 ChatGPT 做设计） |
| `【双引擎:设计】` | **Engine C** (ChatGPT) | `req-clarify` → `design-outline` → `design-detail` | `DESIGN_REVIEW_PACK` / `IMPLEMENT_PACK` |
| `【双引擎:审设计】` | **G / C 异构交叉** | `design-review` + `./gen-handoff-pack.sh design-review` | `IMPLEMENT_PACK`（投喂 Gemini 实现） |
| `【双引擎:实现】` | **Engine G** (唯一写者) | `code-implement` + `./gen-handoff-pack.sh code-review` | `CODE_REVIEW_PACK`（含 diff，投喂 ChatGPT 盲审） |
| `【双引擎:审代码】` | **Engine C** (独立盲审) | `code-review`（零偏见盲审 diff） | `FIX_VERIFY_PACK`（投喂 Gemini 修复收口） |
| `【双引擎:收口】` | **Engine G** (唯一写者) | `dual-engine`（修复 P0-P2 + 验证 + 文档同步） | 最终生产交付清单 |
| `【打包投喂】` | **Engine G** (本地终端) | 直接运行 `./gen-handoff-pack.sh <mode> --copy` | `.agents/handoff-packs/LATEST.md` + 剪贴板 |

## 3. 项目和模块解析顺序

1. 用户明确给出的仓库、项目、模块字段。
2. 当前工作区根目录和实际目录结构。
3. `PROJECT_ADAPTERS.md` 中已接入项目的模块地图。
4. 项目构建文件、包声明、入口类、依赖和调用关系。
5. 仍不明确且影响实现时返回 `NEED_INPUT`，列出候选并停止。

关键词匹配只负责缩小范围，不能代替源码核验；不能因模块名猜测完整包路径。

## 4. 最小请求模板

```text
项目：<项目名或仓库>
模块：<模块 ID；不清楚可省略>
任务：<目标与验收要求>
输入：<需求/设计/文件/变更范围>
约束：<兼容、安全、执行边界等>
```

## 5. AI金融投资助手示例

```text
【实现】
项目：AI金融投资助手
模块：mcp-server-finance-data
任务：按已确认详细设计新增只读研究工具并更新契约。
```

AI金融投资助手模块定位以 `project-adapters/ai-finance-investment-assistant/module-map.md` 为入口；其他项目不得套用这张表。
