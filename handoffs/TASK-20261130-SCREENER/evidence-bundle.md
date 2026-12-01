# Evidence Bundle：TASK-20261130-SCREENER

归档时间：2026-12-01 16:27（UTC+08:00）
原任务日期：2026-11-30
状态：PAUSED / waiting_review；不是当前活动任务

## 原任务仓库基线

| 仓库 | 分支 | 2026-11-30 核验 SHA |
|---|---|---|
| ai-financial-investment-assistant | main | e084812a69e6b782ee367a5a9a755fb3620fe9cb |
| ai-finance-front | main | 13b628aa50deb57d7077a6515c0ad92d2e399d05 |
| ai-finance-backend | main | 5b33ef1097d45179b0287cfa7ccff209deb61e51 |
| mcp-server-finance-data | main | 652248ce78918dc79116cf9a1f3a35c141b38b24 |
| ai-finance-assistant（Specs） | main | eb805e816ab4f31ad1db522f4710a1bbf51d3edd |
| ai-software-workbench | main | b6421ebc5b5d4130031e05672d7f293fbc81521e |

上述 SHA 来自 2026-11-30 独立设计审查材料及任务状态。它们是历史快照，不代表当前 main。

## 冻结裁定

- 用户已确认 D01-D17；完整内容见 decisions/人工门禁.md。
- 未选择的规则细节仍待确认。
- 首轮独立设计审查为 REVISE：1 项 Blocker、8 项 Major、1 项 Minor；完整报告见 reviews/r1.md。
- 需求与界面设计交接见 artifacts/需求澄清与界面设计.md。

## 首轮归档时的验证状态

- 工程设计修订：未完成。
- 第二轮独立设计 Review：not_run。
- 历史回放、样本外验证：not_run。
- 业务源码实施、数据库变更、CI/CD、生产启用：未授权、未执行。

## 归档说明

该任务保留为 2026-11-30 的历史决策与设计证据，不是活动任务。当前 ACTIVE_TASK 指向 TASK-20261201-BACKTEST-TRADING-DESIGN。若用户明确恢复本任务，必须重新核验所有仓库最新 main、重新评估 F01-F10 和基线差异；不得直接按旧 SHA 实施。

## 本次按指定任务复审

技术结论 REVISE，实施 BLOCKED。F04 逐股暂存可破坏旧批次完整性。当前证据与关闭条件见 reviews/工程设计独立复审.md，基线见 state.json 的 repos；被审正文见 docs/screener/工程设计修订.md，摘要见 artifacts/工程设计修订摘要.md。已只读对比五仓 main 与修订稿所用 SHA，重新核对最新规格。任务归档与报告同文。准确运行模型身份待核验。D17 两项 not_run。
