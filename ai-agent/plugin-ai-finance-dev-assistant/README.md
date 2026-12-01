# AI金融研发助手（Antigravity 插件）

由 ai-agent/dev-skills/ 打包而成，包含 8 个研发 Skills、项目适配器和项目规则。

- 唯一源码：ai-agent/dev-skills/。
- 跨客户端接力状态：仓库根目录 handoffs/。
- 通用协议和 Schema：ai-software-workbench/docs/网页端与客户端协同接力规范.md 与 templates/handoff-state.schema.json。
- 本插件不再维护 handoff-packs/LATEST_*；生成器仅调用工作台统一 scripts/build_handoff.py。
- 插件同步/安装状态与 GitHub 源码提交状态分开记录；提交源码不代表客户端已安装或更新。