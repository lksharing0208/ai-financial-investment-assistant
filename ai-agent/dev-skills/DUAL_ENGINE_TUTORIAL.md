# ChatGPT × Gemini 双引擎生产级研发底座 —— 详细实战使用教程（文件总线 + 提示词接力版）

本教程演示如何使用重构后的 **ChatGPT (Engine C) × Gemini (Engine G) 双引擎「文件落盘 + 提示词接力」研发底座**。

---

## 1. 核心工作机制：告别长文复制，每次只做「写文件 + 传提示词」

重构后的双引擎调用方式非常纯粹——**每次模型执行完任务，固定完成以下两个动作**：

1. **总结写入对应文件**：模型将本阶段的完整产出（工程勘探事实、详细设计、五段式任务卡、实现总结与 `git diff`、独立盲审 Findings、最终交付报告）直接写入 `.agents/handoff-packs/LATEST_<STAGE>.md`（并归档至 `.agents/handoff-packs/<task_id>/`）。
2. **输出一段极简接力提示词**：模型在回复的最末尾，输出一个 ` ```markdown ` 代码块。这段提示词明确告诉另一个模型：
   - **去读取哪一个落盘文件**（如 `.agents/handoff-packs/LATEST_EXPLORE.md` 或 `LATEST_CODE-REVIEW.md`）
   - **根据文件内容按照哪个 Skill 执行什么任务**
   - **执行完后将结果写入哪一个下游文件，并同样输出交回提示词**

```text
[Gemini 勘探] ──写入──► LATEST_EXPLORE.md
      │
      └─输出提示词─► 让 ChatGPT 读取 LATEST_EXPLORE.md 做设计
                            │
[ChatGPT 设计] ──写入──► LATEST_DESIGN.md & LATEST_IMPLEMENT.md
      │
      └─输出提示词─► 让 Gemini 读取 LATEST_IMPLEMENT.md 写代码
                            │
[Gemini 实现] ──写入──► LATEST_CODE-REVIEW.md (含实现总结 + 多仓真实 git diff)
      │
      └─输出提示词─► 让 ChatGPT 读取 LATEST_CODE-REVIEW.md 做独立红队盲审
                            │
[ChatGPT 盲审] ──写入──► LATEST_FIX.md (含 Blocker~Info / P0~P3 Findings 与修复单)
      │
      └─输出提示词─► 让 Gemini 读取 LATEST_FIX.md 修复、跑测与同步三仓文档
                            │
[Gemini 收口] ──写入──► LATEST_DELIVERY.md (闭环交付)
```

---

## 2. Gemini 与 ChatGPT 全阶段读写文件与 Skills 规划表

| 阶段 | 执行模型 | 调用的 Skill | 读取的上游文件 | 执行完写入的目标文件 | 输出提示词指挥谁 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **① 工程勘探** | **Gemini** | `dual-engine` | 本地四仓真实源码 | `.agents/handoff-packs/LATEST_EXPLORE.md` | 指挥 **ChatGPT** 读 `LATEST_EXPLORE.md` 做设计 |
| **② 需求澄清** | **ChatGPT** | `req-clarify` | `LATEST_EXPLORE.md` | `.agents/handoff-packs/LATEST_CLARIFY.md` | 指挥 **ChatGPT** 续做设计或等人工确认 |
| **③ 概要/详设与拆卡** | **ChatGPT** | `design-outline`<br>`design-detail` | `LATEST_EXPLORE.md`<br>`LATEST_CLARIFY.md` | `.agents/handoff-packs/LATEST_DESIGN.md`<br>`.agents/handoff-packs/LATEST_IMPLEMENT.md` | 指挥 **Gemini** 读 `LATEST_DESIGN.md` 审设计或读 `LATEST_IMPLEMENT.md` 实现 |
| **④ 异构审设计** | **Gemini / ChatGPT** | `design-review` | `LATEST_DESIGN.md` + 真实源码 | `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` | `PASS` 指挥 **Gemini** 实现；`REVISE` 指挥 **ChatGPT** 修设计 |
| **⑤ 代码实现** | **Gemini** *(唯一写者)* | `code-implement` | `LATEST_IMPLEMENT.md`<br>`LATEST_DESIGN.md` | `.agents/handoff-packs/LATEST_CODE-REVIEW.md`<br>*(含实现总结 + 多仓 `git diff`)* | 指挥 **ChatGPT** 读 `LATEST_CODE-REVIEW.md` 独立盲审 |
| **⑥ 独立审代码** | **ChatGPT** *(独立盲审)* | `code-review` | `LATEST_CODE-REVIEW.md`<br>`QUALITY_REVIEW.md` | `.agents/handoff-packs/LATEST_FIX.md` | 指挥 **Gemini** 读 `LATEST_FIX.md` 修复收口 |
| **⑦ 修复与收口** | **Gemini** *(唯一写者)* | `dual-engine`<br>`code-implement` | `LATEST_FIX.md` | `.agents/handoff-packs/LATEST_DELIVERY.md` | 闭环交付（或大改后更新 `LATEST_CODE-REVIEW.md` 请 ChatGPT 复审） |
| **★ 门禁暂停** | 当前模型 | `human-gate` | 当前阶段文件 | `.agents/handoff-packs/LATEST_GATE.md` | 输出给用户的 `【确认】` 恢复提示词模板 |

---

## 3. 从 0 到 1 完整实战演练（每一步你只需复制末尾提示词）

### 第一步：给 Gemini 发任务，执行 `【双引擎:勘探】`

你在 Antigravity (Gemini) 输入：
```text
【双引擎:勘探】
任务标识：TASK-20261123-01
模块：mcp-server-finance-data,ai-finance-backend
目标：新增行业资金流只读查询工具 get_sector_money_flow，并在 Backend MCP Gateway 增加白名单映射。
```

**Gemini 执行后会做两件事**：
1. 扫描四仓 `main` 基线 SHA、真实入口文件与调用链，调用 `./.agents/gen-handoff-pack.sh explore ... --copy` 将完整勘探事实写入 `.agents/handoff-packs/LATEST_EXPLORE.md`。
2. 在回复末尾直接输出一段**已经为你复制好**的简短提示词：
   ```markdown
   【双引擎:设计】
   任务标识：TASK-20261123-01
   目标模块：mcp-server-finance-data,ai-finance-backend
   请你作为 Engine C（ChatGPT 架构与设计规划师），直接读取以下文件：
   1. 本阶段工程勘探总结文件：`.agents/handoff-packs/LATEST_EXPLORE.md`
   2. 任务状态与规范文件：`.agents/handoff-packs/TASK-20261123-01-state.json`、`.agents/DUAL_ENGINE.md`、`.agents/project-adapters/ai-finance-investment-assistant/project-rules.md`

   请根据上述文件内容按照以下提示词执行：
   1. 严格基于 `.agents/handoff-packs/LATEST_EXPLORE.md` 中的 CONFIRMED 真实源码证据，加载 `req-clarify`、`design-outline`、`design-detail` Skills 完成需求澄清与概要/详细设计。
   2. 执行完成后，将完整设计方案总结写入 `.agents/handoff-packs/LATEST_DESIGN.md`，并将拆分好的五段式低 Token 实现任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`。
   3. 最后在回复末尾输出一段接力提示词，让 Gemini (Engine G) 直接读取 `.agents/handoff-packs/LATEST_DESIGN.md` 与 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 执行【双引擎:审设计】或【双引擎:实现】。
   ```

---

### 第二步：把上面那段提示词发给 ChatGPT（执行 `【双引擎:设计】`）

你切到 ChatGPT (Codex / 本地 IDE)，直接按 `Cmd+V` 发送上面那段提示词。

**ChatGPT 执行后会做两件事**：
1. 自动读取 `.agents/handoff-packs/LATEST_EXPLORE.md`，完成概要与详细设计，将完整设计写入 `.agents/handoff-packs/LATEST_DESIGN.md`，并将五段式低 Token 任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`。
2. 在回复末尾输出给 Gemini 的接力提示词：
   ```markdown
   【双引擎:实现】
   任务标识：TASK-20261123-01
   请你作为 Engine G（Gemini 唯一代码写者），直接读取以下文件：
   1. 五段式实现任务卡：`.agents/handoff-packs/LATEST_IMPLEMENT.md`
   2. 详细设计文档：`.agents/handoff-packs/LATEST_DESIGN.md`

   执行要求：
   1. 先对照本地真实源码核验设计中的路径、方法签名与边界。
   2. 核验无误后，按 `code-implement` 规范与任务卡约束完成最小化代码实现（跨仓按 mcp -> backend -> front -> specs 顺序）。
   3. 代码完成后，运行 `./.agents/gen-handoff-pack.sh code-review --task "TASK-20261123-01" --copy`，将实现总结与多仓真实 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`。
   4. 最后在回复末尾输出提示词，让 ChatGPT (Engine C) 读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 执行【双引擎:审代码】独立盲审。
   ```

---

### 第三步：把提示词发回给 Gemini（执行 `【双引擎:实现】`）

你把 ChatGPT 输出的提示词发给 Gemini。

**Gemini 执行后会做两件事**：
1. 读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 与 `LATEST_DESIGN.md`，作为**唯一代码写者**修改业务仓库代码；
2. 完成后自动运行 `./.agents/gen-handoff-pack.sh code-review --task "TASK-20261123-01" --copy`，把实现总结和所有仓库的真实 `git status` + `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`，并在末尾输出给 ChatGPT 的盲审提示词（同时已自动复制到剪贴板）：
   ```markdown
   【双引擎:审代码】
   任务标识：TASK-20261123-01
   目标模块：mcp-server-finance-data,ai-finance-backend
   请你作为 Engine C（ChatGPT 独立红队代码盲审官），直接读取以下文件：
   1. 代码实现总结与多仓真实 git diff 文件：`.agents/handoff-packs/LATEST_CODE-REVIEW.md`
   2. 设计与任务卡基准：`.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`
   3. 生产级质量审查标准：`.agents/QUALITY_REVIEW.md`、`.agents/project-adapters/ai-finance-investment-assistant/project-rules.md`

   请根据上述文件内容按照以下提示词执行：
   1. 加载 `code-review` Skill，以零偏见视角对 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 中的真实 `git diff` 执行独立静态盲审（严禁替实现者辩护，严禁直接修改业务源码）。
   2. 按 `[Blocker/P0 | Major/P1 | Minor/P2 | Info/P3]` 输出带精确文件与行号证据的 Findings，并将完整审查报告与最小修复指令单写入 `.agents/handoff-packs/LATEST_FIX.md`。
   3. 最后在回复末尾输出一段接力提示词，让 Gemini (Engine G) 直接读取 `.agents/handoff-packs/LATEST_FIX.md` 执行【双引擎:收口】完成问题修复、测试验证与三仓文档同步。
   ```

---

### 第四步：把盲审提示词发给 ChatGPT（执行 `【双引擎:审代码】`）

你切到 ChatGPT 直接按 `Cmd+V` 发送。

**ChatGPT 执行后会做两件事**：
1. 读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 中的真实 `git diff`，按 `QUALITY_REVIEW.md` 进行严苛盲审，将 `Blocker / Major / Minor / Info` 问题清单与最小修复方案写入 `.agents/handoff-packs/LATEST_FIX.md`。
2. 在回复末尾输出给 Gemini 的收口提示词：
   ```markdown
   【双引擎:收口】
   任务标识：TASK-20261123-01
   请你作为 Engine G（Gemini 唯一代码写者与交付收口官），直接读取以下文件：
   1. 独立代码盲审报告与修复单：`.agents/handoff-packs/LATEST_FIX.md`

   执行要求：
   1. 逐条定位并修复 `LATEST_FIX.md` 中的所有 Blocker (P0)、Major (P1) 及应修 Minor (P2) 问题。
   2. 按目标子仓库 `AGENTS.md` 执行相关测试/类型检查/构建（如实记录命令、退出码与结果；未执行的必须明确标注“未执行”）。
   3. 按三仓库影响矩阵检查并同步受影响仓库文档。
   4. 将逐条修复对照表、验证证据与最终交付总结写入 `.agents/handoff-packs/LATEST_DELIVERY.md`。
   ```

---

### 第五步：把收口提示词发给 Gemini（执行 `【双引擎:收口】`）

你把提示词发回给 Gemini，Gemini 读取 `.agents/handoff-packs/LATEST_FIX.md` 完成修复、跑通测试验证、同步三仓文档，并将最终交付报告写入 `.agents/handoff-packs/LATEST_DELIVERY.md`！

---

## 4. 高频快捷命令：手动触发落盘并获取下一模型提示词

任何时候你想在终端一键把当前状态落盘并拿到发给另一模型的提示词（`--copy` 会自动把那段简短提示词复制到剪贴板）：

```bash
# 1. 本地已有代码改动，一键把多仓 git diff 写入 LATEST_CODE-REVIEW.md 并复制发给 ChatGPT 的盲审提示词
./.agents/gen-handoff-pack.sh code-review \
  --task "TASK-01" \
  --module "mcp-server-finance-data,ai-finance-backend" \
  --goal "审查当前多仓代码改动" \
  --notes "已完成核心逻辑与异常边界处理" \
  --copy

# 2. 查看当前四仓基线、所有已落盘的 LATEST_*.md 文件更新时间，以及最近一条接力提示词
./.agents/gen-handoff-pack.sh status
```
