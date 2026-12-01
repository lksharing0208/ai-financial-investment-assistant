# AI金融投资助手 · Agent 与研发 Skills

本目录维护 AI 金融投资研发 Agent 能力。研发基础设施位于 dev-skills/，项目专属规则位于 project-adapters/。

## 入口

- 研发基础设施：[dev-skills/README.md](./dev-skills/README.md)
- 协调器：[COORDINATOR.md](./dev-skills/COORDINATOR.md)
- 阶段工作流：[WORKFLOW.md](./dev-skills/WORKFLOW.md)
- 双引擎协作：[DUAL_ENGINE.md](./dev-skills/DUAL_ENGINE.md)
- 质量审查：[QUALITY_REVIEW.md](./dev-skills/QUALITY_REVIEW.md)
- 项目适配器：[project-adapters/ai-finance-investment-assistant/README.md](./dev-skills/project-adapters/ai-finance-investment-assistant/README.md)

## 统一接力

跨网页端和桌面端的任务状态唯一保存在仓库根目录 handoffs/。通用协议、Schema、模板和生成脚本由 ai-software-workbench 统一维护。禁止恢复旧 handoff-packs/LATEST_* 全局快照。

本项目与上游模板的差异只放在项目 Adapter，不复制通用接力协议或通用阶段流程。