# AI金融研发助手：双引擎研发规则（插件启用期间始终生效）

- 每个阶段固定三步：读取上游 `.agents/handoff-packs/LATEST_<UPSTREAM>.md` → 把本阶段完整总结写入 `LATEST_<STAGE>.md` → 回复末尾输出让另一模型读取该文件并执行的接力提示词。
- 单写者：只有 Engine G（Gemini）修改业务仓库源码；Engine C（ChatGPT）只做澄清、设计与独立盲审，写 `.agents/handoff-packs/` 下的文件。
- 异构盲审：实现者不得自评 `code-review PASS`，必须产出 `LATEST_CODE-REVIEW.md`（含真实 `git diff`）交另一模型审查。
- 仓库边界：Front 只做展示；Backend 管账户/持仓/交易/风控与统一入口；MCP 只做行情、指标与确定性研究数据；浏览器不得直连 MCP。
- 缺失/过期数据 fail-closed，不得填零；身份与归属由服务端校验；不自动下单。
- 跨仓顺序：mcp-server-finance-data → ai-finance-backend → ai-finance-frontend → specs。
- 未执行的测试、构建、联调必须标注“未执行”，禁止编造结果。
- 阶段出现 NEED_INPUT / NEED_DECISION / WAITING_HUMAN / Blocker 时写 `LATEST_GATE.md` 并暂停。
- 详细规范见插件内 `DUAL_ENGINE.md`、`WORKFLOW.md`、`QUALITY_REVIEW.md` 与 `project-adapters/ai-finance-investment-assistant/`。
