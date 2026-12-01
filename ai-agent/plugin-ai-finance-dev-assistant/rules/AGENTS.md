# AI金融研发助手：统一跨客户端研发规则

- 每个阶段读取 handoffs/ACTIVE_TASK.json、对应 state.json、evidence-bundle.md、next-prompt.md 和项目 Adapter。
- 唯一任务状态目录为编排仓库 handoffs/<TASK_ID>/；禁止写 LATEST_*.md、handoff-packs/ 或 review-handoffs/。
- 每次接力先核验 task_id、真实仓库 URL、分支、完整 SHA、当前 HEAD、工作区状态、授权动作和模型身份。
- 同一文件范围单写者；领取 writer_lease 后写入，交接时释放。Reviewer 对被审产物只读。
- 模型 Profile（Sol/Astra/Carbon/Neon 等）不是实际模型 ID；无法核验身份时不得签署独立 PASS。
- 设计/实现/Review/测试/构建/联调/业务验收分别记录；未执行必须标记 not_run。
- Front 只访问 Backend；Backend 管账户/持仓/交易/风控；MCP 管行情、指标和确定性研究证据；不自动下单。
- 数据库迁移、生产数据、资金、账户、交易、部署和 CI/CD 必须有明确授权。
- 通用接力协议见 ai-software-workbench/docs/网页端与客户端协同接力规范.md；项目规则见 project-adapters/ai-finance-investment-assistant/。