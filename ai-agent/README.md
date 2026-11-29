# AI金融投资助手 · Agent 与研发 Skills

本目录维护 AI金融投资助手的研发向 Agent 能力。研发基础设施位于 `dev-skills/`，源自 [ai-recruitment-assistent/ai-agent/dev-skills](https://github.com/lksharing0208/ai-recruitment-assistent/tree/main/ai-agent/dev-skills)（通用协调器 + 阶段 Skills + 项目适配器），已适配本项目并升级为 ChatGPT × Gemini 双引擎「文件落盘 + 提示词接力」模式。

## 入口

- [研发基础设施入口](./dev-skills/README.md)
- [协调器](./dev-skills/COORDINATOR.md) · [工作流与门禁](./dev-skills/WORKFLOW.md)
- [双引擎规范](./dev-skills/DUAL_ENGINE.md) · [双引擎使用教程](./dev-skills/DUAL_ENGINE_TUTORIAL.md)
- [生产级 Review 规范](./dev-skills/QUALITY_REVIEW.md)
- [项目适配器](./dev-skills/project-adapters/ai-finance-investment-assistant/README.md)

## 与上游模板的差异

| 项 | 上游（AI职达） | 本项目 |
|---|---|---|
| 项目适配器 | `project-adapters/ai-zhida` | `project-adapters/ai-finance-investment-assistant`（四仓：MCP / Backend / Front / specs） |
| 项目规范 | `shared-references/ai-zhida-norms.md` | `shared-references/ai-finance-norms.md` |
| Skills | 7 个 | 8 个（新增 `dual-engine`），全部内置落盘 + 接力提示词 |
| 阶段文件总线 | 无 | `dev-skills/handoff-packs/LATEST_*.md` + `gen-handoff-pack.sh` |

通用文档（QUALITY_REVIEW、ENGINEERING_CONTEXT 等）保持通用，不写入项目专属规则；项目差异统一放在项目适配器。
