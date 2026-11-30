# AGENTS.md — 双引擎研发底座总入口（ChatGPT × Gemini 文件落盘 + 提示词接力）

本工作区启用 **ChatGPT (Engine C) × Gemini (Engine G) 双引擎生产级协同研发底座**。
所有研发流程、阶段门禁、项目适配器和跨模型文件接力规则统一维护于 `.agents/`（即 `ai-agent/dev-skills/`）。

## 1. 核心调用规则（读文件 ➔ 写文件 ➔ 输出提示词）

每次模型执行任务后，**不再将长篇产出只留在聊天窗口**，而是执行固定三步：
1. **读取上游文件**：直接读取提示词中指定的 `.agents/handoff-packs/LATEST_<UPSTREAM>.md`。
2. **写入本阶段总结文件**：将本阶段完整总结、设计、任务卡、实现说明或审查 Findings 写入对应的 `.agents/handoff-packs/LATEST_<STAGE>.md`（及 `.agents/handoff-packs/<task_id>/`）。
3. **输出下一模型接力提示词**：在回复末尾输出一个 ` ```markdown ` 代码块，明确指示另一模型**直接读取刚刚写入的文件路径**，并按对应 Skill 执行下一阶段动作。

## 2. 任务引擎与阶段文件

用户可指定“使用 GPT 执行”或“使用 Gemini 执行”。GPT/ChatGPT 对应 Engine C，Gemini 对应 Engine G。显式指定的引擎承担本任务的勘探、规划、实现与修复；独立审设计、审代码由另一引擎承担。/plan 仅完成规划并保存引擎选择。接力和恢复时沿用同任务的 execution_engine 与 review_engine，最新明确指定优先。实施阶段保持单写者。生成接力文件时首次指定 --engine gpt 或 --engine gemini，后续按任务状态恢复。

下列固定名称是未指定引擎时的默认分工；显式指定时按上述角色派发，对应阶段文件和质量要求继续适用。

- `【双引擎:勘探】`（**Engine G - Gemini**）：核验各仓 `main` 基线 SHA、真实入口、调用链与数据模型，调用 `./.agents/gen-handoff-pack.sh explore --copy` 写入 `.agents/handoff-packs/LATEST_EXPLORE.md`，并输出让 ChatGPT 读取该文件做设计的提示词。
- `【双引擎:设计】`（**Engine C - ChatGPT**）：读取 `.agents/handoff-packs/LATEST_EXPLORE.md`，完成 `req-clarify` → `design-outline` → `design-detail`，将详细设计写入 `.agents/handoff-packs/LATEST_DESIGN.md`、将五段式任务卡写入 `.agents/handoff-packs/LATEST_IMPLEMENT.md`，并输出让 Gemini 读取文件执行审设计或实现的提示词。
- `【双引擎:审设计】`（**G/C 异构交叉**）：读取 `.agents/handoff-packs/LATEST_DESIGN.md` 与本地源码，执行 `design-review`，将结论写入 `.agents/handoff-packs/LATEST_DESIGN-REVIEW.md` 并输出下一棒提示词。
- `【双引擎:实现】`（**Engine G - 唯一代码写者**）：读取 `.agents/handoff-packs/LATEST_IMPLEMENT.md` 与 `LATEST_DESIGN.md` 执行 `code-implement`，完成后自动调用 `./.agents/gen-handoff-pack.sh code-review --copy` 将实现总结与多仓真实 `git diff` 写入 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`，并输出让 ChatGPT 读取该文件进行独立盲审的提示词。
- `【双引擎:审代码】`（**Engine C - 独立盲审官**）：读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 和 [.agents/QUALITY_REVIEW.md](./.agents/QUALITY_REVIEW.md)，对 `git diff` 进行零偏见盲审，将分级 Findings 与修复建议写入 `.agents/handoff-packs/LATEST_FIX.md`，并输出让 Gemini 读取该文件修复收口的提示词。
- `【双引擎:收口】`（**Engine G - Gemini**）：读取 `.agents/handoff-packs/LATEST_FIX.md` 修复 Blocker/Major (P0-P2) 问题，按子仓库 `AGENTS.md` 执行或如实标注验证状态，同步三仓文档，将交付总结写入 `.agents/handoff-packs/LATEST_DELIVERY.md`。

## 3. 核心生产红线

- **单写者原则**：同一阶段仅允许一个引擎（默认 Engine G - Gemini）修改业务仓库源码，严禁双模型并发改同一工作区业务代码。
- **异构独立盲审**：谁写代码，谁严禁自评 `code-review PASS`；必须写入 `LATEST_CODE-REVIEW.md` 交由另一引擎读取并独立审查。
- **证据优先**：未读取的源码不得臆造路径或签名；未执行的测试/构建/联调必须明确标记“未执行”。

## 当前基线演进与中文交付规则

业务文档、目录、交互文案、接力提示词使用中文业务名称，不附加数字发布标签。任务标识、现有类名、方法、接口、固定机器契约文件名保留。读取历史基线与最新源码，记录冲突并以用户明确确认的当前演进规则为准；待确认事项不得自动放行。保留内部内容指纹、数据修订、提交证据与历史审计；不得为清理文档命名破坏数据或接口。每次执行完成列出真实参考基线文件、未核验项、人工门禁和唯一下一步。跨任务仅按任务标识读取交接包，不混用旧全局指针。当前选股设计入口：docs/screener/README.md。
