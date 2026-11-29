# AI金融研发助手（Antigravity 插件）

由 `ai-agent/dev-skills` 打包而成的插件，包含 8 个 Skills：`dual-engine`、`req-clarify`、`design-outline`、`design-detail`、`design-review`、`code-implement`、`code-review`、`human-gate`，以及项目适配器、规范文档和始终生效的双引擎规则。

- 源码：`ai-agent/dev-skills/`（唯一维护处）。修改后需重新同步到 `~/.gemini/config/plugins/ai-finance-dev-assistant/`。
- 一键落盘/接力脚本 `gen-handoff-pack.sh` 仍在工作区 `.agents/` 下，不在插件内。
- 阶段文件写入工作区 `.agents/handoff-packs/`。
