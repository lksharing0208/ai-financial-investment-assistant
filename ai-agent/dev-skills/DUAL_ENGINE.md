# ChatGPT × Gemini 双引擎协同研发底座规范（文件总线 + 提示词接力版）

本规范定义 **Gemini（Engine G）** 与 **ChatGPT（Engine C）** 的生产级协同调用方式：
**两个模型不再通过聊天窗口粘贴长篇上下文，而是采用「总结写入标准文件 + 输出极简接力提示词（让另一模型直接读取对应文件并按指令执行）」的文件总线接力架构。**

---

## 1. 核心调用范式：每次执行的三步闭环

无论当前执行任务的是 **Gemini** 还是 **ChatGPT**，每完成一个阶段任务，**必须固定执行以下三步**：

```text
第一步：读取上游文件
  读取上一模型写入的 `.agents/handoff-packs/LATEST_<UPSTREAM>.md` 及 `<task_id>-state.json`
      ↓
第二步：执行本阶段 Skill 并将产出总结写入当前阶段对应文件
  将本阶段完整产出、代码证据/diff、状态与未决项写入 `.agents/handoff-packs/LATEST_<CURRENT>.md`
  （同时归档至 `.agents/handoff-packs/<task_id>/<阶段编号>-<stage>.md`）
      ↓
第三步：在回复末尾输出【投喂给另一模型的接力提示词】
  提示词中明确告知另一模型：
  1) 认领哪个角色与阶段 Skill
  2) 直接读取哪一个落盘文件路径
  3) 按文件内容执行什么具体动作
  4) 执行完后将结果写入哪一个下游文件，并同样输出交回提示词
```

---

## 2. Gemini 与 ChatGPT 阶段分工及落盘文件映射表

所有阶段文件统一存放在 `.agents/handoff-packs/`（即 `ai-finance-investment-assistant/ai-agent/dev-skills/handoff-packs/`）：

| 阶段序号 | 阶段名称 | 执行模型 | 触发 Skill | 必须读取的上游文件 | 本阶段执行完必须写入的文件 | 下一棒接力模型 |
|---|---|---|---|---|---|---|
| **Stage 0** | **工程勘探** | **Gemini** (Engine G) | `dual-engine` | 用户原始需求 + 本地多仓真实源码 | `.agents/handoff-packs/LATEST_EXPLORE.md`<br>*(归档: `<task_id>/00-explore.md`)* | **ChatGPT** |
| **Stage 1** | **需求澄清** | **ChatGPT** (Engine C) | `req-clarify` | `.agents/handoff-packs/LATEST_EXPLORE.md` | `.agents/handoff-packs/LATEST_CLARIFY.md`<br>*(归档: `<task_id>/01-clarify.md`)* | **ChatGPT** (续做设计) 或 **人工确认** |
| **Stage 2** | **概要与详细设计** | **ChatGPT** (Engine C) | `design-outline`<br>`design-detail` | `.agents/handoff-packs/LATEST_EXPLORE.md`<br>`LATEST_CLARIFY.md` | 1. 设计全文：`.agents/handoff-packs/LATEST_DESIGN.md`<br>2. 实现任务卡：`.agents/handoff-packs/LATEST_IMPLEMENT.md`<br>*(归档: `<task_id>/02-design.md` & `03-implement.md`)* | **Gemini** (审设计或直接实现) |
| **Stage 3** | **异构设计审查** | **Gemini** (核源码匹配)<br>或 **ChatGPT** (核状态机) | `design-review` | `.agents/handoff-packs/LATEST_DESIGN.md`<br>+ 本地真实源码 | `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`<br>*(归档: `<task_id>/02b-design-review.md`)* | `PASS` ➔ **Gemini** (实现)<br>`REVISE` ➔ **ChatGPT** (修设计) |
| **Stage 4** | **代码实现** | **Gemini** (唯一写者) | `code-implement` | `.agents/handoff-packs/LATEST_IMPLEMENT.md`<br>`LATEST_DESIGN.md` | `.agents/handoff-packs/LATEST_CODE-REVIEW.md`<br>*(内含实现总结 + 真实多仓 `git diff`，归档: `<task_id>/04-code-review.md`)* | **ChatGPT** (独立盲审) |
| **Stage 5** | **独立代码盲审** | **ChatGPT** (独立盲审官) | `code-review` | `.agents/handoff-packs/LATEST_CODE-REVIEW.md`<br>+ `.agents/QUALITY_REVIEW.md` | `.agents/handoff-packs/LATEST_FIX.md`<br>*(内含 P0-P3 / Blocker-Info Findings 与修复单，归档: `<task_id>/05-fix.md`)* | **Gemini** (修复收口) |
| **Stage 6** | **修复、验证与交付** | **Gemini** (唯一写者) | `dual-engine`<br>`code-implement` | `.agents/handoff-packs/LATEST_FIX.md` | `.agents/handoff-packs/LATEST_DELIVERY.md`<br>*(若需复审则同时更新 `LATEST_CODE-REVIEW.md`，归档: `<task_id>/06-delivery.md`)* | `REVISE` ➔ **ChatGPT** (复审)<br>`COMPLETED` ➔ **交付用户** |
| **Gate** | **人工门禁暂停** | 当前触发模型 | `human-gate` | 当前阶段上下文 | `.agents/handoff-packs/LATEST_GATE.md`<br>+ 更新 `<task_id>-state.json` | **人工决策** (`【确认】` 恢复) |

---

## 3. 各阶段落盘文件标准结构与末尾输出的「接力提示词模板」

每次模型执行完任务后，先将总结写入对应文件，再在聊天窗口末尾输出如下**极简接力提示词代码块**（用户只需复制这短短几行发给另一个模型）：

### 3.1 Stage 0：Gemini 完成【工程勘探】后
* **写入文件**：`.agents/handoff-packs/LATEST_EXPLORE.md`（可通过 `./.agents/gen-handoff-pack.sh explore ...` 自动生成，或由 Gemini 直接写入四仓基线 SHA、真实目录/入口/调用链行号证据、DDL 与项目红线）。
* **Gemini 在对话末尾必须输出的接力提示词（复制给 ChatGPT）**：
  ```markdown
  【双引擎:设计】
  任务标识：<task_id>
  请你作为 Engine C（ChatGPT 架构与设计规划师），直接读取以下文件：
  1. 工程勘探事实包：`.agents/handoff-packs/LATEST_EXPLORE.md`
  2. 双引擎规范与项目红线：`.agents/DUAL_ENGINE.md`、`.agents/project-adapters/ai-finance-investment-assistant/project-rules.md`

  执行要求：
  1. 基于文件中的 CONFIRMED 真实源码证据（严禁臆造未出现的路径或类名），依次完成需求澄清（`req-clarify`）、概要设计（`design-outline`）与详细设计（`design-detail`）。
  2. 执行完毕后，将完整设计方案写入 `.agents/handoff-packs/LATEST_DESIGN.md`，并将拆分好的五段式低 Token 实现任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`。
  3. 最后在回复末尾输出一段提示词，让 Gemini 读取 `.agents/handoff-packs/LATEST_DESIGN.md`（或 `LATEST_IMPLEMENT.md`）继续执行【双引擎:审设计】或【双引擎:实现】。
  ```

---

### 3.2 Stage 1 & 2：ChatGPT 完成【需求澄清 / 概要与详细设计】后
* **写入文件**：
  - `.agents/handoff-packs/LATEST_DESIGN.md`（含需求范围、验收标准、模块职责、API/工具契约、字段/DDL、事务/幂等/并发、异常与回滚方案）
  - `.agents/handoff-packs/LATEST_IMPLEMENT.md`（含五段式低 Token 任务卡：`任务 / 参考 / 新增事实 / 约束 / 验收 / 输出`）
* **ChatGPT 在对话末尾必须输出的接力提示词（复制给 Gemini）**：
  - **情况 A（高风险/跨仓改动，需 Gemini 先做落地性设计审查）**：
    ```markdown
    【双引擎:审设计】
    任务标识：<task_id>
    请你作为 Engine G（Gemini 本地工程核查官），直接读取以下文件：
    1. 待审详细设计：`.agents/handoff-packs/LATEST_DESIGN.md`
    2. 实现任务卡草案：`.agents/handoff-packs/LATEST_IMPLEMENT.md`
    3. 质量审查规范：`.agents/QUALITY_REVIEW.md`

    执行要求：
    1. 对照本地工作区真实源码、现有调用链、Alembic 迁移与项目适配器规范，执行 `design-review`，核查设计是否存在路径/签名冲突、职责越界或边界遗漏。
    2. 将设计审查结论（PASS/REVISE/WAITING_HUMAN）与分级 Findings 写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md`。
    3. 若审查结论为 PASS，请直接读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 进入【双引擎:实现】；若为 REVISE，请在末尾输出提示词让我（ChatGPT）读取 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` 修订设计。
    ```
  - **情况 B（常规需求且设计已确认，直接让 Gemini 编码实现）**：
    ```markdown
    【双引擎:实现】
    任务标识：<task_id>
    请你作为 Engine G（Gemini 唯一代码写者），直接读取以下文件：
    1. 五段式实现任务卡：`.agents/handoff-packs/LATEST_IMPLEMENT.md`
    2. 详细设计依据：`.agents/handoff-packs/LATEST_DESIGN.md`

    执行要求：
    1. 严格按 `code-implement` 规范与任务卡约束，在授权文件范围内完成最小化代码实现（跨仓遵循 mcp -> backend -> front -> specs 顺序）。
    2. 代码修改完成后，严禁自评 PASS；必须运行 `./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --copy`（或将实现总结与真实多仓 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`）。
    3. 最后在回复末尾输出提示词，让我（ChatGPT）读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 执行【双引擎:审代码】独立盲审。
    ```

---

### 3.3 Stage 4：Gemini 完成【代码实现】后
* **写入文件**：`.agents/handoff-packs/LATEST_CODE-REVIEW.md`
  - Gemini 完成代码修改后，运行 `./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --module "<module>" --goal "<goal>" --copy`，脚本会自动将**实现总结、四仓基线 SHA、项目红线、`git status -s`、`git diff --stat` 与完整 `git diff`** 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`。
* **Gemini 在对话末尾必须输出的接力提示词（复制给 ChatGPT）**：
  ```markdown
  【双引擎:审代码】
  任务标识：<task_id>
  请你作为 Engine C（ChatGPT 独立红队代码盲审官），直接读取以下文件：
  1. 代码变更与多仓真实 Diff 盲审包：`.agents/handoff-packs/LATEST_CODE-REVIEW.md`
  2. 详细设计与验收基准：`.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`
  3. 生产级质量审查标准：`.agents/QUALITY_REVIEW.md`

  执行要求：
  1. 以零偏见视角对 `git diff` 执行独立静态审查（严禁替实现者辩护，严禁直接修改业务源码），重点核查：业务逻辑正确性、三仓职责边界、服务端身份与双凭证鉴权、缺失数据 fail-closed、事务/幂等/并发、API 与迁移兼容性。
  2. 按 `[Blocker/P0 | Major/P1 | Minor/P2 | Info/P3]` 输出带精确文件与行号证据的 Findings，并将完整审查报告与最小修复指令单写入 `.agents/handoff-packs/LATEST_FIX.md`。
  3. 最后在回复末尾输出一段提示词，让 Gemini 读取 `.agents/handoff-packs/LATEST_FIX.md` 执行【双引擎:收口】完成修复、验证与文档同步。
  ```

---

### 3.4 Stage 5：ChatGPT 完成【独立代码盲审】后
* **写入文件**：`.agents/handoff-packs/LATEST_FIX.md`（包含审查结论 `PASS|REVISE|WAITING_HUMAN`、`requires_human`、分级 Findings 清单、必改项修复指南、建议补充的测试点与三仓文档同步检查项）。
* **ChatGPT 在对话末尾必须输出的接力提示词（复制给 Gemini）**：
  ```markdown
  【双引擎:收口】
  任务标识：<task_id>
  请你作为 Engine G（Gemini 唯一代码写者与验证收口官），直接读取以下文件：
  1. 独立代码盲审报告与修复指令单：`.agents/handoff-packs/LATEST_FIX.md`

  执行要求：
  1. 逐条修复 `LATEST_FIX.md` 中列出的所有 Blocker (P0)、Major (P1) 及应修 Minor (P2) 问题（若认为某条 Finding 与本地事实不符，必须给出精确源码文件与行号证据）。
  2. 按目标子仓库 `AGENTS.md` 执行相关测试/类型检查/构建（如实记录命令、退出码与结果；未执行的必须标注“未执行”）。
  3. 按三仓库影响矩阵检查并同步受影响仓库文档（`mcp-server-finance-data` / `ai-finance-backend` / `ai-finance-frontend` / `specs`）。
  4. 将修复对照表、验证证据与最终交付总结写入 `.agents/handoff-packs/LATEST_DELIVERY.md`。若本次修复改动较大需复审，请重新更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出提示词让我（ChatGPT）复审。
  ```

---

### 3.5 Stage 6：Gemini 完成【修复、验证与交付收口】后
* **写入文件**：`.agents/handoff-packs/LATEST_DELIVERY.md`（包含四仓基线 SHA、变更文件清单、评审问题逐条闭环对照表、测试/构建真实执行结果、三仓文档同步记录、剩余风险）。
* **若需复审**：同时运行 `./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --copy` 更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`，并输出让 ChatGPT 读取 `LATEST_CODE-REVIEW.md` 与 `LATEST_DELIVERY.md` 进行复审的提示词。
* **若已全部 PASS**：向用户输出精简交付摘要，并给出 `.agents/handoff-packs/LATEST_DELIVERY.md` 文件链接。

---

## 4. 生产级双引擎五条铁律

1. **文件落盘先行，提示词只传指针**：每次模型执行完任务，必须先把完整总结和证据写入 `.agents/handoff-packs/LATEST_<STAGE>.md`，输出的接力提示词只传文件路径与执行要求，彻底告别万字长文复制粘贴。
2. **单写者原则（Single-Writer Principle）**：只有 **Engine G (Gemini)** 修改工作区业务源码；**Engine C (ChatGPT)** 只读写 `.agents/handoff-packs/` 下的设计/评审文件（及 `specs/docs/` 设计文档），严禁双模型并发改业务代码。
3. **异构盲审隔离（Cross-Model Blind Review）**：编写代码的模型严禁自评 `code-review PASS`；必须将真实 `git diff` 落盘到 `LATEST_CODE-REVIEW.md` 交由另一模型读取盲审。
4. **无证据不设计**：ChatGPT 执行设计前必须先读取 `LATEST_EXPLORE.md` 中的真实分支 SHA、入口文件与调用链证据，禁止臆造类名或路径。
5. **门禁强制暂停**：任何阶段遇到 `NEED_INPUT`、`NEED_DECISION`、`WAITING_HUMAN` 或 Blocker，必须写入 `.agents/handoff-packs/LATEST_GATE.md` 并暂停，等待人工 `【确认】` 后再继续。
