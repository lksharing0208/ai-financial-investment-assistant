# Evidence Bundle：TASK-20261201-BACKTEST-TRADING-DESIGN

更新时间：2026-12-01T09:43:35.722Z
阶段：design_review
任务状态：WAITING_INPUT
Review 结论：REVISE
独立评审门禁：BLOCKED（设计作者 Codex/Astra 的 runtime_model_id 未核验）

## 1. 五个核心仓库基线

| 仓库 | 分支 | 冻结基线 SHA | 本轮观察 HEAD | 工作区 |
|---|---|---|---|---|
| ai-software-workbench | main | 3a437d24ce96543a765c4d585e2eb6775dd6430e | 3a437d24ce96543a765c4d585e2eb6775dd6430e | clean |
| ai-financial-investment-assistant | main | 2aa425fd7ea1e593b3dbfd5780cde14e2de0a57d | 9173e8ac6a47ac6c06f0aca4cfff196aa17bcc79 | handoffs 元数据新增 Review 报告 |
| ai-finance-front | main | 9a27153a384d983e417beffc4c30ce5242d8fd54 | 9a27153a384d983e417beffc4c30ce5242d8fd54 | clean |
| ai-finance-backend | main | b8783966264d65d1d71a1d31da52e2b5a3ddb18d | b8783966264d65d1d71a1d31da52e2b5a3ddb18d | clean |
| mcp-server-finance-data | main | 6e97439ce0fbe0ff075c15c8463ada5ce88352df | 6e97439ce0fbe0ff075c15c8463ada5ce88352df | clean |

只读支持：ai-finance-assistant Specs main de39ae1fbc876364ea36faa974eb7d49b279324a。
编排仓库冻结基线之后的差异经 compare 核验仅为 handoffs 状态元数据；按 ignore_handoff_metadata_only 策略处理。Review 报告提交本身位于 handoffs/**，不改变业务设计冻结基线。

## 2. Review 产物

- 独立审查报告：handoffs/TASK-20261201-BACKTEST-TRADING-DESIGN/reviews/r1.md
- Findings：F01–F12
- 技术结论：REVISE
- 正式独立 Review：BLOCKED，原因是作者 runtime_model_id 未核验
- 当前任务唯一下一步：核验作者与下一棒 Reviewer 的实际模型身份；身份独立可证明后再复核 Findings

## 3. Findings 摘要

P1：
- F01 BATCH_INDEPENDENT 缺少逐标的每日权益曲线持久化维度
- F02 trade/order/fill/run_symbol/event 之间跨实体一致性约束不足
- F03 user 与 workspace 的租户归属缺少数据库级一致性保障
- F04 ON DELETE CASCADE 与完成回测结果可审计、不可误删目标冲突
- F05 当前 MCP 研究回测不是 D01–D17 正式回测引擎
- F06 Front/Backend/MCP 回测 API 与批次协议未冻结到可实施粒度
- F07 PORTFOLIO 同日多信号资金分配规则未冻结
- F08 未确认退出规则需要显式隔离，不能隐式启用
- F09 build_handoff.py 可覆盖活动任务指针和同任务历史产物
- F10 接力 Diff 缺少内容级敏感信息检查

P2：
- F11 订单/成交金额、数量和权益快照需要完整对账契约
- F12 实验 baseline 与参数 variant 关系需要强校验

正向确认：14 张回测表获人工授权；回测账本与真实 Position/StrategyOperation/TradeLog 隔离；两处 SQL DDL 内容一致；D01–D17 未被擅自修改。

## 4. 验证状态

- 静态 Review：已执行
- Front typecheck/build：not_run
- Backend pytest / Alembic 检查：not_run
- MCP pytest / MCP-REST 冒烟：not_run
- 数据库升级/降级：not_run（未授权）
- 历史回测/样本外验证：not_run
- CI/CD、部署、真实交易：not_run（未授权）

本轮未修改五仓业务源码、ORM、迁移、数据库或策略规则。Review 不能替代测试、构建、迁移验证、历史回放或生产验收。
