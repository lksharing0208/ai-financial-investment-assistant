# 跨项目通用 AI 研发基础设施

面向多项目、多语言和多类研发任务的统一 AI 研发工作流。通用流程与项目规则分离：基础设施定义如何研发，项目适配器定义在目标项目中如何研发。

## 1. 架构

```text
用户任务 / 一键双引擎指令
   ↓
COORDINATOR + DUAL_ENGINE（双引擎角色分派 / 阶段路由 / 状态维护 / 门禁）
   ↓
通用研发工作流 + 8 个 Skills
   ├─ dual-engine       ChatGPT × Gemini 双引擎一键分工与投喂包生成
   ├─ req-clarify       需求澄清 (Engine C 主导)
   ├─ design-outline    概要设计 (Engine C 主导)
   ├─ design-review     设计审查 (G/C 异构交叉)
   ├─ design-detail     详细设计 (Engine C 主导)
   ├─ code-implement    代码实现 (Engine G 唯一写者)
   ├─ code-review       代码 Review (Engine C 独立盲审)
   └─ human-gate        人工门禁与恢复
   ↓
gen-handoff-pack.sh（一键生成跨模型 Markdown 投喂包 → handoff-packs/）
   ↓
ENGINEERING_CONTEXT（真实工程探索与证据）
   ↓
PROJECT_ADAPTERS（项目模块 / 技术栈 / 编码规范）
   ↓
目标仓库源码、配置、契约、DDL、调用链
   ↓
静态 Review 结果与交付记录
```

## 2. 核心文档

| 文档 | 责任 |
|---|---|
| [COORDINATOR.md](./COORDINATOR.md) | 协调器规则、路由和阶段衔接 |
| [DUAL_ENGINE.md](./DUAL_ENGINE.md) | ChatGPT × Gemini 双引擎分工矩阵、一键指令与五大投喂包规范 |
| [DUAL_ENGINE_TUTORIAL.md](./DUAL_ENGINE_TUTORIAL.md) | 双引擎从 0 到 1 详细实战使用教程（含 4 大剧本与命令速查表） |
| [WORKFLOW.md](./WORKFLOW.md) | 阶段输入/输出、状态、双引擎接力与门禁 |
| [ENGINEERING_CONTEXT.md](./ENGINEERING_CONTEXT.md) | 仓库探索、调用链定位和证据要求 |
| [QUALITY_REVIEW.md](./QUALITY_REVIEW.md) | 生产级设计/代码 Review 检查维度与结论 |
| [HUMAN_GATE.md](./HUMAN_GATE.md) | 人工决策、暂停和恢复 |
| [PROJECT_ADAPTERS.md](./PROJECT_ADAPTERS.md) | 项目适配器索引 |
| [NL_ROUTING.md](./NL_ROUTING.md) | 自然语言与双引擎一键指令路由 |
| [TOKEN_EFFICIENCY.md](./TOKEN_EFFICIENCY.md) | 渐进加载与低 Token 规则 |

## 3. 工作流

`需求澄清 → 概要设计 → 设计 Review → 详细设计 → 设计 Review → 代码实现 → 代码 Review`

用户提供已确认的需求或设计时，可从指定阶段开始；实现后必须进行代码 Review。任何 `NEED_INPUT`、`NEED_DECISION`、`WAITING_HUMAN` 或 Blocker 都会暂停后续阶段。

## 4. 项目接入

当前已接入 AI金融投资助手（`ai-finance-investment-assistant`）：

- 项目入口：[project-adapters/ai-finance-investment-assistant/README.md](./project-adapters/ai-finance-investment-assistant/README.md)
- 模块映射：[project-adapters/ai-finance-investment-assistant/module-map.md](./project-adapters/ai-finance-investment-assistant/module-map.md)
- 项目规则：[project-adapters/ai-finance-investment-assistant/project-rules.md](./project-adapters/ai-finance-investment-assistant/project-rules.md)

接入其他项目时，按 [项目适配器模板](./references/project-adapter-template.md) 新建项目目录；不修改通用 Skills 来塞入项目特殊规则。

## 5. 执行边界

当前工作流默认做源码修改和静态代码 Review；当目标项目（如 AI金融投资助手）明确要求执行验证时，按目标仓库 `AGENTS.md` 执行并如实记录：

- 未显式要求执行时，不擅自运行数据库变更、CI/CD 或生产部署。
- 可以阅读测试源码作为设计证据，可以列建议测试点，未执行的验证必须明确标注“未执行”。
- 不得声称未实际执行的测试、构建或部署结果。

## 6. 推荐调用

自然语言即可触发；前缀是可选的阶段提示：

```text
项目：AI金融投资助手
模块：mcp-server-finance-data
任务：按已确认详设新增行业资金流查询工具。
约束：遵循四层架构与只读模式隔离，保持现有工具输出信封兼容。
```

代码 Review 示例：

```text
【审代码】
项目：AI金融投资助手
模块：ai-finance-backend
对象：本次变更及相关 MCP Gateway 调用链
要求：按生产级检查清单静态 Review，只报告有代码证据的问题。
```

双引擎一键分工与生成投喂包示例（详见 [DUAL_ENGINE.md](./DUAL_ENGINE.md)）：

```bash
# 1. 本地 Gemini 勘探真实代码后，一键生成投喂给 ChatGPT 做方案设计的 Markdown 包并复制到剪贴板
./.agents/gen-handoff-pack.sh explore --task TASK-01 --module mcp-server-finance-data --goal "新增行业资金流查询工具" --copy

# 2. 本地 Gemini 完成编码后，一键采集多仓 git diff 生成投喂给 ChatGPT 做独立盲审的 Markdown 包
./.agents/gen-handoff-pack.sh code-review --task TASK-01 --module "mcp-server-finance-data,ai-finance-backend" --goal "行业资金流工具与 Gateway 白名单" --copy
```

## 7. 维护原则

- 通用规则单点维护；项目差异放项目适配器。
- SKILL.md 保持短小，复杂规则按阶段按需加载。
- 规则必须有证据、有边界，未知事项不能臆造。
- 改动流程、门禁或项目适配器时同步更新本目录导航。
