# 下一棒 · 第三轮工程设计只读独立复审

任务：`TASK-20261130-SCREENER` · 模式：`HYBRID` · 风险等级：`L3` · 当前状态：**待独立复审**（设计未冻结，业务实施、数据库变更、测试/构建、CI/CD 与生产启用门禁均关闭）。

## 一、独立复审者准入与只读约束

1. **必须由排除全部设计作者的独立 GPT 模型执行**：排除集为 `ChatGPT/Sol`、`Gemini (first revision draft)`、`Gemini 4 Carbon`、`Gemini 4 Neon`。开始前须先核验并如实记录当前客户端、真实 `runtime_model_id`、思考档位、核验时间与来源；无法核验身份时暂停并标记 `WAITING_INPUT`，不得签署独立 `PASS`。
2. **严格只读被审产物**：禁止修改 `docs/screener/工程设计修订.md`、`artifacts/工程设计修订摘要.md`、`diffs/primary.patch`、业务四仓、Specs、人工门禁及历史两轮复审报告；仅在完成复审后追加第三轮报告至 `handoffs/TASK-20261130-SCREENER/reviews/` 并更新本任务 `state.json`、`evidence-bundle.md`、`next-prompt.md`。不要修改指向并行回测任务的 `handoffs/ACTIVE_TASK.json`。

## 二、接手核验清单

1. 依次读取：`handoffs/ACTIVE_TASK.json`、`handoffs/TASK-20261130-SCREENER/state.json`、`evidence-bundle.md`、`decisions/人工门禁.md`、`reviews/第二轮工程设计复审核验.md`、`artifacts/工程设计修订摘要.md`、`docs/screener/工程设计修订.md`。
2. 核验六仓远端受控 `origin/main` 完整 40 位 SHA（本地 `mcp@1685c1f` 临时提交与 `primary` 本地领先提交不计入受控源码基线）：
   - `primary`：`5ace38b2dc72431210765bee9e8bcdc927875f5b`
   - `front`：`9a27153a384d983e417beffc4c30ce5242d8fd54`
   - `backend`：`b8783966264d65d1d71a1d31da52e2b5a3ddb18d`
   - `mcp`：`6e97439ce0fbe0ff075c15c8463ada5ce88352df`
   - `specs`：`de39ae1fbc876364ea36faa974eb7d49b279324a`
   - `workbench`：`3a437d24ce96543a765c4d585e2eb6775dd6430e`
3. 核验本轮交付产物 SHA-256，并在隔离临时目录从 `primary@5ace38b` 原文件应用 `diffs/primary.patch` 验证逐字节一致：
   - `docs/screener/工程设计修订.md`：`3b4cc04110573dfe4e0c18dde9e62efd5b72ad1a76f77d54c535c9d3d1783c92`
   - `handoffs/TASK-20261130-SCREENER/artifacts/工程设计修订摘要.md`：`6e4ee8394cb198f10f33c38efceca01bfff92428ff0940e6cc5107f08d9e4939`
   - `handoffs/TASK-20261130-SCREENER/diffs/primary.patch`：`435d3830bec98f06208b859460c400f15dcb94e9008de7d201565fc20bd69f73`

## 三、第三轮重点核查项

1. **F04 四项 P0 反例**：核验 `batch_content_digest`（覆盖阻断零行→完整零突破、成员不变分母变化、全同输入复用）；核验 `snapshot_id` 四元组绑定（周二/周三双空串号返 `400 SNAPSHOT_SCOPE_MISMATCH`）与跨日归档 `archive_chain_digest`（早日终态修订致 `409 ARCHIVE_SNAPSHOT_SUPERSEDED`）；核验 `repository.py:1042-1101` 全部权威计划读者废除 `COALESCE` 防止旧 `tf-%` 复活及 `001_init.sql:63` 唯一键冲突留证 `LEGACY_PK_COLLISION`；核验锁连接断开、首次空批次、提交成功丢响应三条时序与 `uq_sync_job_run_one_published_per_day` 的 P-08b 标注。
2. **F02 / P3、F03、F05、F06 / P-08e、F07、F09**：核验冻结实际可见截止、`security_status_history` 多版本选版与五值覆盖 6 步唯一顺序；核验零事件阻断发现日定向补跑与周三已有事件级联撤销对账；核验 F05 多次更正与异源异步逐行找回及失败 fail-closed；核验 F06 除权尺度前置、三类结果区分及 P-08e 挂起占额与原日重放不复活过期计划；核验 F07 `effective_at` / `received_at` 契约与 `10:00 / 14:00 / 16:00` 推演；核验 F09 真实路由 `/indicator-screener` 与 `/suggestions`、`DashboardView.vue` 两处写入入口与三日兜底/按股关联清零及两例只读回退。
3. **既有门禁完整性**：确认保留 F08/P-08c `409` 阻断、10 个 ≤22 字符审计短码、F01 四类依赖前置、F10 平台三态、D01–D17 冻结裁定、P-01..P-08e 未代填参数与 D17 双验证门禁。
4. 给出明确书面复审结论（`PASS` 仅代表书面工程设计可进入冻结评估，不替代 F01/P-01..P-08e/D17 及实施/生产授权；若仍有阻断缺口则给 `REVISE` 并列出可执行反例）。
