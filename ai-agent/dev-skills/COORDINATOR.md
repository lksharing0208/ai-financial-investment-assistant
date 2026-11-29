# 研发流程协调器

本文件定义跨项目研发任务的统一协调规则。协调器负责理解任务、选择 Skill、装配项目上下文、维护阶段状态和执行门禁；具体分析与产出由对应 Skill 完成。

## 1. 角色边界

- 协调器：任务分类、双引擎角色分派（Engine G vs Engine C）、阶段路由、上下文加载、阶段衔接、人工门禁和最终交付汇总。
- 双引擎编排（[DUAL_ENGINE.md](./DUAL_ENGINE.md)）：
  - **Engine G (Gemini / Antigravity)**：本地工程勘探、设计落地性核查、**唯一代码写者（Single-Writer）**、导出 `git diff` 盲审包、测试/构建/多仓文档同步。
  - **Engine C (ChatGPT / Codex)**：需求澄清、概要与详细设计、拆解低 Token 任务卡、**独立红队代码盲审（Independent Code Reviewer）**。
- Skills：双引擎编排（`dual-engine`）、需求澄清、概要设计、详细设计、设计审查、代码实现、代码审查、人工门禁。
- 跨模型投喂生成器（`./gen-handoff-pack.sh`）：在阶段交接点自动生成 `handoff-packs/LATEST_<MODE>.md` 研发包投喂给另一引擎。
- 项目适配器：项目模块、技术栈、项目规范、代码路径线索、特殊风险。
- 工程工作区：真实源码、配置、依赖、DDL、API 契约和调用链；以实际读取到的证据为准。

协调器不得把项目业务规则写入通用 Skill，不得把未读取的源码或运行结果描述为事实。

## 2. 启动与文件接力流程

1. 识别用户目标：澄清、设计、审查、实现、修复 Review 问题、继续被暂停任务，或执行 `【双引擎:*】` 一键分工。
2. 识别当前运行引擎（具备本地源码写入职责的按 **Engine G - Gemini** 履职；架构规划与独立盲审按 **Engine C - ChatGPT** 履职）。
3. 识别项目与工作区；从 `PROJECT_ADAPTERS.md` 选择适配器。未命中时先使用通用规则，不得套用其他项目规则。
4. 读取 `WORKFLOW.md`、`DUAL_ENGINE.md`、`shared-references/core-principles.md`，再按阶段加载一个 Skill 和其引用。
5. **读取上游落盘文件**：若提示词中指定了上游文件（如 `.agents/handoff-packs/LATEST_EXPLORE.md`、`LATEST_DESIGN.md`、`LATEST_IMPLEMENT.md`、`LATEST_CODE-REVIEW.md`、`LATEST_FIX.md`），优先直接读取该文件获取上游真实证据与任务状态。
6. **执行并写入本阶段对应文件**：本阶段完成后，必须将完整总结与产出写入 `.agents/handoff-packs/LATEST_<STAGE>.md`（及 `<task_id>/<阶段文件>.md`）。
7. **输出下一模型接力提示词**：在回复末尾输出一段可直接复制给另一模型的极简提示词，明确要求另一模型**读取刚刚写入的文件路径**并按对应 Skill 执行下一阶段任务。

## 3. 阶段路由与落盘文件映射

| 用户目标 / 一键指令 | 默认主责引擎 | Skill | 读取的上游文件 | 必须写入的本阶段文件 | 末尾提示词唤醒的下一引擎 |
|---|---|---|---|---|---|
| `【双引擎:勘探】` / 扫描工程 | Engine G (Gemini) | `dual-engine` | 本地多仓真实源码 | `.agents/handoff-packs/LATEST_EXPLORE.md` | Engine C (读 `LATEST_EXPLORE.md` 做设计) |
| `【双引擎:设计】` / 需求澄清 | Engine C (ChatGPT) | `req-clarify` | `LATEST_EXPLORE.md` | `.agents/handoff-packs/LATEST_CLARIFY.md` | Engine C (续做概要/详设) 或人工确认 |
| `【双引擎:设计】` / 概要设计 | Engine C (ChatGPT) | `design-outline` | `LATEST_EXPLORE.md` / `LATEST_CLARIFY.md` | `.agents/handoff-packs/LATEST_DESIGN.md` | Engine C (续做详设) 或 Engine G (审设计) |
| `【双引擎:设计】` / 详细设计与拆卡 | Engine C (ChatGPT) | `design-detail` | `LATEST_EXPLORE.md` / `LATEST_DESIGN.md` | `LATEST_DESIGN.md` + `LATEST_IMPLEMENT.md` | Engine G (读 `LATEST_DESIGN.md` 审设计或读 `LATEST_IMPLEMENT.md` 实现) |
| `【双引擎:审设计】` / 异构审设计 | G/C 异构交叉 | `design-review` | `LATEST_DESIGN.md` + 本地源码 | `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` | PASS ➔ Engine G (实现)；REVISE ➔ Engine C (修设计) |
| `【双引擎:实现】` / 代码实现 | Engine G (唯一写者) | `code-implement` | `LATEST_IMPLEMENT.md` + `LATEST_DESIGN.md` | `.agents/handoff-packs/LATEST_CODE-REVIEW.md` (含真实 `git diff`) | Engine C (读 `LATEST_CODE-REVIEW.md` 独立盲审) |
| `【双引擎:审代码】` / 独立盲审 | Engine C (独立盲审) | `code-review` | `LATEST_CODE-REVIEW.md` + `QUALITY_REVIEW.md` | `.agents/handoff-packs/LATEST_FIX.md` | Engine G (读 `LATEST_FIX.md` 修复与验证收口) |
| `【双引擎:收口】` / 修复验证交付 | Engine G (唯一写者) | `dual-engine` | `LATEST_FIX.md` | `.agents/handoff-packs/LATEST_DELIVERY.md` | 全部闭环交付，或更新 `LATEST_CODE-REVIEW.md` 请 Engine C 复审 |
| 缺少输入、需要决策或触发人工门禁 | 当前执行引擎 | `human-gate` | 当前阶段文件 | `.agents/handoff-packs/LATEST_GATE.md` | 人工决策（`【确认】` 恢复） |

用户显式指定阶段时优先执行指定阶段，但不得绕过必要门禁。用户提供已确认的设计时，可以从其指定阶段开始；仍须核验设计与真实工程上下文是否匹配。

## 4. 强制流转规则

- 标准路径：需求澄清 → 概要设计 → 设计审查 → 详细设计 → 设计审查 → 代码实现 → 代码审查。
- 阶段状态为 `NEED_INPUT`、`NEED_DECISION`、`WAITING_HUMAN`，或存在 Blocker 时，立即停止后续阶段。
- 设计审查未通过时返回对应设计阶段；代码 Review 要求修改时返回实现阶段。
- 代码实现完成后必须进行代码 Review；不得把实现者自检等同于独立 Review 结论。
- Review 通过只表示静态审查未发现阻断问题，不代表编译、测试、打包、部署或运行验证通过。
- 用户要求缩小范围时，只缩小交付范围，不降低安全、数据一致性和 Review 门槛。

## 5. 项目上下文装配

1. 先确定项目根目录和目标模块实际是否存在。
2. 读取项目适配器列出的规范入口；再读取目标模块相邻实现。
3. 实现前定位入口、调用链、DTO/Entity/Mapper/XML/DDL/配置、依赖和已有同类逻辑。
4. 记录关键结论的文件路径与行号；无法核验的内容标注为待确认。
5. 适配器与真实代码冲突时，以实际目标分支源码和用户确认的项目约束为准，同时报告差异，不能静默覆盖。

详细规则见 `ENGINEERING_CONTEXT.md`。

## 6. 人工门禁

涉及权限/身份、多租户隔离、敏感数据、破坏性数据迁移、对外兼容性破坏、跨服务一致性重大变化、生产开关或高风险技术选型时，必须请求人工决策。任何 Blocker 必须暂停。

暂停时调用 `human-gate` 输出任务标识、暂停阶段、明确问题、候选方案、风险和恢复指令。收到答复后只更新对应决策并从暂停点继续，不重复已完成阶段。

详细规则见 `HUMAN_GATE.md`。

## 7. 交付边界

- 当前研发工作流只执行源码修改和静态代码 Review。
- 不执行测试、不运行构建、不打包项目产物、不触发 CI/CD 或部署。
- 可以列出建议的测试场景，但必须标注为“建议测试点，未执行”。
- 最终交付必须列出修改文件、核心改动、Review 结果、未执行事项、遗留风险和提交信息（仅在确实完成 Git 提交时）。
- 禁止声称“测试通过”“构建成功”“可上线”等没有证据的结论。
