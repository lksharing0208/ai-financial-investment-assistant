# GPT 独立代码复审 · TASK-20260417-SCREENER-V22-V30-EVOLUTION

## 结论

**代码结论 REVISE。发布门禁 WAITING_HUMAN，requires_human 为 true。** 已采信用户明确选择的 1-A、2-A、3-B。财务来源、买入预检时点和物理清理仍有阻断缺陷。新增待决事项是清理后的全市场广度证据如何保全、补足，以及已受影响日期如何处理。既有本地迁移、备份和清理授权有效。当前工作树不具备发布条件。

GPT 负责独立复审，Gemini 是本任务执行引擎。复审覆盖 MCP、Backend、Frontend 和 specs，采用本任务 V2.2–V3.0 设计及上一轮 F01–F13 为验收基准。全局 DESIGN 和 IMPLEMENT 的任务号为 TASK-20261128-SCREENER-MAIN，属于另一项任务。本轮核对交付包、同名 CODE-REVIEW 包、04/06 归档、任务 state、原门禁和 review-handoffs 下的首轮 FIX。四份交付正文 SHA-256 均为 `15d699c9f34ea41fa9133c17ef052233d8027473f589d0eda875a91e7de0bb25`。LATEST_GATE 尾部旧模板写 3-A，以用户明确选择及文件头的 3-B 为准。

## 原 Findings 逐项复核

路径中，MCP 的 `jobs/`、`application/`、`infrastructure/` 均相对 `mcp-server-finance-data/src/mcp_server_finance_data/`。以下缺陷均为高置信度静态结论。涉及的异常输入、重放和交易场景为代码推导，本轮无真实买入或账户写入。

### Blocker / P0

- **F01 · 未闭环。未验证来源仍能取得财务准入。** 已移除运行时哈希合成回退，缺财报时能保留已生效负面预告。可是 `application/screening/fundamental_engine.py:34–41` 接受五个禁用名之外的任意非空来源；`infrastructure/db/repository.py:3030–3033` 只排除同一黑名单。`scripts/sync_financials_pit.py:48–64,100–105,123–137` 直接相信 JSON 中的来源字符串，唯一供数入口为文件导入；没有获批 1-A 指定的真实 Provider 拉取链路。一个来源未知但指标齐全的快照可进入正式评价，`--codes` 还可替换核心池（第 39 行）。采用受信 Provider 和可追踪披露标识，查询及导入使用同一来源约束，显式代码与核心池取交集。复验未知来源、负面预告、修订和同键重放。
- **F02 · 部分修复。成交前已生效的财务红线可漏检。** Backend `app/api/v1/strategy_operations.py:115–121,170–179,414–432` 将信号日和成交日分别发给 MCP，趋势回踩买入严格要求两项布尔真，拒绝在写流水前发生，卖出绕开买入预检。但 MCP `application/market_data/market_tools.py:2773–2775,2797–2805,3007–3016` 的财报、预告查询和评估全部使用信号日。若 T 日有有效计划，T+1 已公开首亏预告，T+2 在计划有效期内录入买入，权威布尔值仍按 T 日计算。其余门禁均通过时可写入。按执行前已知的披露及有效核心归属复检，保留信号日计划证据，明确公告时间精度，将取证截止传至 Backend 并校验。用实际序列化链覆盖隔日否决、零流水/零现金变化/零持仓变化及卖出。Backend 的非本策略分支第 180–189 行还对显式 False 执行相同拦截，须与 2-A 限定范围对齐。
- **F03 · 部分修复。部分成分文件仍可成为物理删除白名单。** 参数互斥，预演分支仅校验及查询（`scripts/purge_non_core_theme_stocks.py:31–61`）。`jobs/theme_seed.py:121,159–161,202–205` 只要求每个主题至少有一个股票与 ETF，未核对各板块公布的 stock_count、批准快照指纹或完整成员对。即使某板块从 80 项降到 1 项也可通过。第 82–93 行先重新读文件并提交种子，再另开清理；`infrastructure/db/repository.py:2942,3223–3224,3247,3307–3308` 比对的是刚从同一份文件写入的名单，种子与物理删除有两个提交点。意外遗漏的独有成分可被当作非核心删除；清理失败也会留下已替换的种子。一次解析并锁定独立批准的版本/摘要、逐主题成员及 ETF，使用同一事务完成核验、替换与删除。以少一只独有成员及种子后注入异常分别验证零变更。此次真实清理使用的清单计数正常，未据此认定实际误删核心股。

### Major / P1

- **F03 关联影响 · 全市场宽度的样本被改成核心股。** 清理包含 `stock_kline_daily`（`repository.py:3242`）。`Repository.daily_advance_ratio`（第 1840–1889 行）用存留的日线计算全市场上涨占比；`application/market_regime/market_regime.py:598–605,615–628` 将它用于五日广度和市场进攻门禁。离线读取备份，按同一复权收盘、上涨/(上涨+下跌)口径核算，2026-11-19 清理前为 601/4966 = 12.10%，保留核心池为 149/418 = 35.65%。已经归档的市场快照与重新计算的输入具有不同口径。没有证据表明已有账户因此成交。保留可版本化的全市场宽度输入/日聚合，缺覆盖时关闭依赖该证据的正式判定；如需补历史，由数据责任人决定恢复范围。复验清理前后市场指标与市场门禁，选股仍限核心股。
- **F04 · 部分修复。降级后旧正式计划仍在表中。** 日报写入前已撤回准入（`jobs/strategy_daily.py:446–465`），返回候选也会降级（`market_tools.py:1962–1972,2329–2337`）。同标的、同一日、同规则先通过再被财报更正否决时，`strategy_daily.py:95–100` 传入空计划，`repository.py:681–690` 只更新评分，旧计划仍可被 `query_plans_for_date` 读出。应在同事务按计划身份撤销或标记失效，保留审计记录，验证直接查计划与查候选一致。
- **F04 · 第二关仍把缺证据样本计作达标。** `market_tools.py:2391–2404` 只看形态状态及 `data_readiness.missing`；`strategy_engine.py:554–559` 的 readiness 没有该键。平台态且 20 日均额低于一亿元仍可计入第二关。新测试 `tests/unit/test_core_theme_etf_fundamental_v22.py:374–436` 给三条评分都未提供价格、成交额和有效日线证明，却断言第二关通过 3。按设计 §5.4 从同一评估集检验 ≥3 元、≥1 亿、≥130 根后逐关计数，未知项单列。动态缓存截断也会改变漏斗，见 F11。
- **F05 · 原列五类空值/阈值已落实，缺项归类仍错误。** `fundamental_engine.py:335–345,404–415,472,487–495,574–579,689–697` 可核到审计、商誉、毛利率变化、现金流豁免、流动比率和订单占比修复。但部分财报缺商誉或必需审计意见会记缺项，同时在第 731–736 行一律归为 VETOED。工作台以 VETOED/FAIL 进入红线复盘（`IndicatorScreenerView.vue:325–326`），无法区分待补披露与实测越线。对已证实红线优先否决，其余不可判定者返回 MISSING，均阻断买入。用缺商誉、明确零商誉、超阈值和缺项并存真实负面预告验证。
- **F06 · 0003 已接入，已执行过旧 0003 的库仍需前滚修订。** `migrations/versions/0003_core_theme_etf_fundamental_pit.py:5–10` 调用可变的 `init_schema`。列宽修正（`infrastructure/db/database.py:138–145`）晚于第一次成功升级，随后依靠独立 `repo.create_all()` 修好本机。相同旧修订号的另一台库执行 `upgrade head` 会跳过修正，种子仍可遭遇已观察到的 VARCHAR(16) 错误。增加不可变后继修订，验证原 0002、已经登记旧 0003、手工扩列三类库，保留数据及正式迁移回执。降级第 13–20 行会删除五张表，对已手工导入数据的库用备份恢复路径处理。
- **F07 · 部分修复。补偿及显式代码仍能扩大同步范围。** 常规日更已读核心池。空池时 `jobs/data_compensation.py:121–133` 将范围传为 None 或允许显式代码；`jobs/sync_market_bulk.py:93–103`、`scripts/sync_daily.py:29–34` 通过 `not core_codes or …` 接受任意显式代码。`jobs/backfill.py:53–64` 原样将 codes 传给日线同步。指标补偿还在 `data_compensation.py:432–446` 从全市场建池后显式传入。缺映射或手工回填时可重新写入非核心数据。所有股票写入入口共用校验后的池与显式范围交集，空池、空交集、部分主题快照分别阻断。指数及市场聚合按自己的范围保全。
- **F08 · 冻结字段已写，历史成员仍由当前池预先剔除。** `jobs/strategy_daily.py:438–444` 存储板块、ETF、财务证据；`market_tools.py:2206–2247,2255–2260` 却用当前规则哈希和当前成分选历史行，已被移出的股票进不了恢复冻结证据的分支。空的冻结列表又在第 1850–1856、1868–1875 行回退当前关系。新测试第 459–463 行仅查询，没有实际修改成员关系。历史读先按指定日的快照身份选行，明确区分冻结为空和老数据从未冻结。验证换主题、退池、换规则后同日回查。
- **F09 · 甲级的基金趋势门禁已修，区间起点未知仍产出超额收益。** `repository.py:3362–3364,3384–3390` 在 ETF 不足 21 根时可同时返回供应商预存收益和空起点；`market_tools.py:1911–1922` 只在起点非空且不同时拒绝，仍可能显示、排序一个无法证明同区间的收益。第 1982–1987 行已要求当日 EMA20 显式为真。双端起止交易日及复权依据齐全才计算相对收益，补缺起点但已有预存收益的用例。
- **F10 · 日期参数贯通，换日失败仍显示上一日交易门禁。** Front `src/api/backend.ts:592–596`、Backend `app/api/v1/trend_pullback.py:22–23,40,60–62`、`app/services/mcp_client.py:157–158` 至 MCP REST 均传递同日日期。可是在 `IndicatorScreenerView.vue:448–453` 候选请求失败只清空 pullback；第 143–145、609–625 行继续从上次 result 取正式状态并显示“允许…预检”。A 日成功再查 B 日失败即触发。以同一请求版本原子替换或清空所有日期相关状态，包括关注清单第 405–410 行。复验两日成功、第二日失败及交错返回。
- **F11 · 服务端支持筛选，但动态缓存命中时先截前 50。** `market_tools.py:4087–4096,4359–4363` 同键首次返回最多 1000 个候选，命中缓存只返回前 50；上游第 2320–2325、2485–2513 行才做财务降级、筛选和切片。若第 51 只才符合条件，同一查询可首次有结果、第二次为空，漏斗也会缩小。服务层始终交还未截断的同一集合，最后统一排序、计数、分页。页面 `IndicatorScreenerView.vue:291–330,424–433` 仍在 100/500 条上本地处理关键字、财务和阶段，服务端只收到主题与层级；接口也未提供 offset/cursor。把完整查询条件和分页接通，验证冷/热缓存与第 51/101 条唯一命中场景。默认 PASSED 与严格布尔显示已修。
- **F12 · 数据库查询已接入，规则撤销或不可用仍会回落。** `application/screening/strategy_config.py:rule_for_strategy` 查不到有效活动规则或数据库异常时回退固定版本；`settings.py:255–268,288–296` 的指定版本读取不校验发布状态，可复用归档行或本地 JSON。`repository.py:2940–2942` 同一版本原地更新。停用最后一份规则后仍能生成决策，与设计 §4 的权威发布语义冲突。明确实时发布与历史回放两种解析方式，运行入口缺绑定时结构化阻断；以不可变版本和内容摘要绑定快照。复验撤销唯一活动版本、重复版本内容变更及旧日回放。

### Minor / P2

- **F13 · 五组状态已中文化，真实缺数码仍透出。** `application/screening/strategy_engine.py:564,1327–1335` 的五组失败消息已改中文，缺未复权收盘价仍传出 `unadjusted_close`。`src/components/ScreenerCandidateDetail.vue:235–269,494–495` 做固定替换后直接拼接；这个码及未知码均原样显示。使用统一原因码文案，未知码展示可理解的缺数提示，保留诊断码供日志使用。以真实缺收盘载荷及未知码验收。

## PostgreSQL 执行证据

证据来自本任务对应的 Gemini 原始命令与外部命令输出。回执根目录为 `~/.gemini/antigravity/brain/972145d7-d95f-4f88-a97d-003c1a969ce9/.system_generated/`，命令可在 `logs/transcript_full.jsonl` 对应 step_index 定位。以下时间为上海时间。

| 动作 | 独立核到的记录 |
|---|---|
| 预演 | steps/598 为早期失败；修正后 steps/601/output.txt 退出 0，14 主题、430 股、25 ETF、14 规则，预计删除 1,616,719 行。 |
| 备份与迁移 | step 602 调用正式迁移入口并传入备份路径，steps/603 退出 0。已离线核对本地备份 `mcp-server-finance-data/backups/pre_0003_purge_20261128.dump`，139,963,909 字节，SHA-256 `10230f5ad64348296760fbfe2f4cced49ae3a32a6cbce2acab26c41d7fb3f604`。pg_restore --list 可读，CUSTOM，147 个 TOC 条目，ai_finance，PostgreSQL 17.11，创建于 22:45:17。备份存在与可读性已确认。当前目标库修订号未在线回读，整库恢复演练未执行。 |
| 首次正式清理 | steps/610 退出 1，规则种子 INSERT 遭遇字段过长，本地 PostgreSQL 日志 22:48:50 亦记录 VARCHAR(16) 错误。steps/617–619 随后修改 015 SQL、init_schema 和模型。 |
| 成功重试 | step 620 命令先独立运行 repo.create_all()，再执行 --execute 及 --purge-synthetic。steps/621/output.txt 退出 0，记录 14 主题、863 成员关系、25 ETF、26 主题基金关系、1621 三向映射和 14 规则。删除阶段统计 1,616,678 行，其中个股日线 1,341,239，策略评分 72,972，交易计划 70,250，指数成员 2,370。指定合成源的财报和业绩预告删除计数均为 0。 |
| 复演与对账 | steps/630/output.txt 退出 0，逐表剩余待清理为 0。预演与正式清理统计相差 41 行，恰为非核心主题 1、主题成员 40 两个计数从 1/40 变为 0；种子发生在正式删除统计之前。此统计不含种子替换里的所有删/插。 |
| 独立抽核 | 用 pg_restore 离线解码备份的 stock_kline_daily 流，无目标数据库连接。备份内有日线的 5,242 只证券，按交付 CSV 的 430 个唯一代码计算，池外恰有 1,341,239 条，与正式清理记录逐表一致。 |

## 四仓完整性及覆盖边界

| 仓库（均为本地 main） | HEAD | 已跟踪变更 | 未跟踪 | 交付包收录未跟踪全文 |
|---|---|---:|---:|---:|
| mcp-server-finance-data | 092c095e18c4b13102c7a32b67d0dc2f612016b3 | 59 | 25 | 7 |
| ai-finance-backend | 2b31727b4124e3a1088dd14654375ca471e863d8 | 29 | 0 | 0 |
| ai-finance-frontend | adadfc1b1a9b9311d39b1ec6abfa73cf8fdcaa46 | 13 | 0 | 0 |
| specs | 78aa64d6973873c8943ed539b57f452e716f3b35 | 9 | 21 | 1 |

第 5 节四段已跟踪补丁与各仓 `git diff --no-ext-diff --no-textconv --binary HEAD` 逐字节一致。第 4 节八个正文与 SHA-256 均匹配。46 个未跟踪文件均已在本机逐一取指纹、构造新增文件 diff。交付包遗漏 38 个，其中包括 0003 的父修订 0002、缓存回归测试与共享筛选规则，还包含其他任务文档、历史补丁、锁文件及数据库备份。不能把当前目录里能运行等同于依赖已完整交付。补齐上线依赖或标明基线已包含依赖的 SHA。附录列全体文件及本地完整差异流指纹，备份只列摘要。该全量盘点包括混合工作树的无关变更，复审结论覆盖上述选股调用链。未执行远端基线同步。

## 复验与文档交付

- MCP 验证真实 Provider 到 PIT、执行日门禁、同日更正撤销、历史回放、热缓存、受控清理、升级前滚及市场宽度覆盖。所有破坏性回归在隔离副本验证，保存回执。
- Backend 覆盖真实 MCP 序列化、跨日预检、账户归属、非本策略及退出、拒绝后账本零变更。Frontend 验证多日加载/失败、筛选分页、真实缺项码、账户门禁显示。
- specs 及三仓文档同步说明信号日/执行时可知证据、发布规则、候选分页、数据覆盖、正式修订号及清理事务边界，纠正当前设计 §8 与执行回执差异。未核到三仓文档与残留问题完全一致。
- 实现方回执 steps/631、569、552 分别显示 MCP 指定 6 个文件的 pytest、Backend 指定 2 个文件的 pytest、Frontend typecheck + build 退出 0。复审阅读了测试源码及回执。本轮测试/构建/打包未执行，未运行应用、CI、SQL、DDL、清理或恢复。检查了文件、补丁、离线备份及命令记录。未验证当前库状态、全库可恢复性、账户实盘结果。
- 人工决定范围限于已清理库的全市场数据证据处置。修复与隔离库验证可以沿既定 1-A、2-A、3-B 推进。发布仍受 P0/P1 与新增数据处置门禁约束。

## Gemini 接力

```markdown
【双引擎:收口】 TASK-20260417-SCREENER-V22-V30-EVOLUTION · Gemini
按 code-implement 读取本次 GPT 的 LATEST_FIX.md 及本任务复审门禁。沿用 1-A、2-A、3-B，逐项修复 P0/P1 和 F13，在隔离副本复验并记录原始命令、退出码及清理前后逐表计数。已清理库的广度证据处置按新增门禁办理。更新 LATEST_DELIVERY.md、LATEST_CODE-REVIEW.md 和任务归档，附完整交付依赖与全部未跟踪文件清单，再交 GPT 独立复审。
```

## 附录 · 未跟踪文件及完整差异指纹

各仓指纹先取已跟踪 binary HEAD diff，再按 git ls-files --others --exclude-standard -z 原始顺序，对每一文件追加 git diff --no-index --no-ext-diff --no-textconv --binary -- /dev/null <相对路径> 的标准输出，计算 SHA-256。二进制补丁在本机流式读取。

### mcp-server-finance-data

| 未跟踪路径 | 字节 | 文件 SHA-256 | 包内全文 |
|---|---:|---|---|
| `.sync_daily.lock` | 6 | `b8660f37793b01cb97a643000bb7f088b315af34b2a46c76a72b6729f5a70304` | 缺 |
| `backups/pre_0003_purge_20261128.dump` | 139963909 | `10230f5ad64348296760fbfe2f4cced49ae3a32a6cbce2acab26c41d7fb3f604` | 缺 |
| `backups/sync_audit_20261128.dump` | 1348484 | `615d54fb9d79520e6bffcaf6de132a859107161ae9d168fadbd8ef800248460a` | 缺 |
| `config/rules/screening_v2.0.json` | 2312 | `e9fcf4388e7a17b06b4e1023aed3f02439da5886c5c3e673f3f794528505f956` | 缺 |
| `config/rules/strategy_trend-pullback-restart-v2.1.json` | 2063 | `0bc7e584893c4dc87c96a7f01226e55751e1ef9588051e5fad46b8944c78724a` | 缺 |
| `config/rules/strategy_trend-pullback-restart-v2.2.json` | 4823 | `2d3cd5fdf7199c1ea00a5c76246c257b82bdc5d6327aa08b715f02da545f263e` | 有 |
| `infra/dev.local.finance-daily-catchup.plist` | 1702 | `b497834c9ce538a2dd30dc659cc8f39e0860be0f07b02a646f4ce072238593bf` | 缺 |
| `infra/dev.local.finance-daily-compensate.plist` | 1747 | `97ed86342b70f3c4e96169c9cec9a661e117754307a1a844635a36aac344e825` | 缺 |
| `infra/dev.local.finance-daily-sync.plist` | 1689 | `dd6ccb436697cc16d34ab63c35932741015b5ef5d502675d343830deefe255b2` | 缺 |
| `infra/dev.local.finance-sync-watchdog.plist` | 1641 | `8b677d65250bd34143661f568ee373422748db461eb868973629127a399d3219` | 缺 |
| `infra/install_sync_jobs.sh` | 984 | `17a48ad0b750a6f8e4d3afeaa3abaebff797d6dddc7e30ee5238d67cb6301aea` | 缺 |
| `infra/setup_pmset_wake.sh` | 1971 | `fe105b06c6e96688be6abda990beff60fbab75c0a8066839ed8e4ab9fd7626c1` | 缺 |
| `migrations/versions/0002_sync_job_audit.py` | 337 | `044d16052aba72c6b92817e059fa99076cf512177765eeaa849a119f88f46139` | 缺 |
| `migrations/versions/0003_core_theme_etf_fundamental_pit.py` | 486 | `de195cad0481f2d18a013be6a906496667024e56423e1b350de4f1ac4f5e7cec` | 有 |
| `scripts/purge_non_core_theme_stocks.py` | 4156 | `66e8b9063fe17dc898413c9d8785f7ecc4dc56e33d0a435f2d742cc5dc8dcae6` | 有 |
| `scripts/run_job.sh` | 1035 | `c7dad4beee9511044040b34911a72d1873cfbc584d11551c42a9ada7984ed6e1` | 缺 |
| `scripts/sync_financials_pit.py` | 5522 | `aff95e365eca6e3a44f91e50d3abff2e5933ee0b85f71a5ce708d8340ef071bf` | 有 |
| `scripts/sync_watchdog.py` | 5605 | `8ff93fa8666452126758d1f6624c208f99dce56f3c732ba5a92a626eea6a09a8` | 缺 |
| `src/mcp_server_finance_data/application/screening/fundamental_engine.py` | 40521 | `4ca0625e11bea02377d1bccf0d230455039c9fb90db517e438cfa0e6fec588b4` | 有 |
| `src/mcp_server_finance_data/infrastructure/db/migrations/014_sync_job_audit.sql` | 2014 | `bd279a76c98f6e384ddebe18ffac21ca28a6a577f36617a1d15bb3046087f422` | 缺 |
| `src/mcp_server_finance_data/infrastructure/db/migrations/015_core_theme_etf_fundamental_pit.sql` | 5837 | `b58bd151081f9c5ae29d42a06c1330d405a2dedfbdd6f24bec290522aa2c3423` | 有 |
| `src/mcp_server_finance_data/jobs/readiness.py` | 6867 | `1aa021e304983fa4940c676a9e392b84e3fdaccc7b8a3d37636b1ac7129a9f00` | 缺 |
| `tests/test_screener_v2_baseline.py` | 26894 | `0e6d2c13e3a3026fa5c5d8786f01b130ba3950955d28345232062f63eb1264cf` | 缺 |
| `tests/unit/test_core_theme_etf_fundamental_v22.py` | 18944 | `1eaded56bb3c0e0fc31a60901228cd9786a8aae721a0717ea7785d650f83eb78` | 有 |
| `tests/unit/test_sync_reliability.py` | 14827 | `2bbfa04e897c1067a96fbbff9c21be535457df0bc4a88f7b959fc6d082e07515` | 缺 |

完整差异流 SHA-256 `8a29a80332cacad8e35ae70e4399a91fcc58f3f4870ae309bee63afe3e19124c`。

### ai-finance-backend

| 未跟踪路径 | 字节 | 文件 SHA-256 | 包内全文 |
|---|---:|---|---|

完整差异流 SHA-256 `9ab1dc9305cecbe83f99590b3e02bce6d032e9baad99cc882e9b10d474d2634e`。

### ai-finance-frontend

| 未跟踪路径 | 字节 | 文件 SHA-256 | 包内全文 |
|---|---:|---|---|

完整差异流 SHA-256 `b82f8dbc27a8dd9f5c56bb2fd2649cd26e04c6eef778cc4e5e6011f080424ae5`。

### specs

| 未跟踪路径 | 字节 | 文件 SHA-256 | 包内全文 |
|---|---:|---|---|
| `docs/AI金融数据MCP生产级架构与命名规范.md` | 20995 | `5311e05417ca548b9de052ca4cbdbcdf9dc40d98c1a1c735349e1b00758e7299` | 缺 |
| `docs/LATEST_TECHNICAL_RULES.md` | 11983 | `630970798aa85d3c8ce52816ac6837f797b05aca6c61b42e803430ddd443ae6f` | 缺 |
| `docs/LATEST_TRADING_INDICATORS.md` | 3053 | `2535a046e614b91559a240d24286104c78f724084377e39324ff37fdb9dcf66b` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/20261126-baseline/LATEST_DESIGN.md` | 3910 | `7a892b8fd944de6800408b6b02663c235e685db13e6dd7f140f5ef5d6c8ed526` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/20261126-baseline/LATEST_IMPLEMENT.md` | 1613 | `00dc525090140c1a3fda6aecdf503227a7e25f4507a9a6cccdc1a71409b38a88` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/20261126-baseline/参数基线.md` | 11118 | `a2d143cd96ecf3024c450f71e8e6e0a430db4229b9cd4d5355e09b45c9d0b839` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/20261126-baseline/基线落盘映射与契约样例.md` | 8419 | `eead9b2f5b6cf065db53ae3c2370e75c6109ef4a51d0939440225127da6ca420` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/20261126-baseline/实施检查点.md` | 4741 | `da1530eb4307f9cc83de0f0fb4b43164879c203f5e8bb98481f9bcba1ba3f1ac` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_CODE-REVIEW-R2.md` | 167366 | `7c5b968292b72bc7210705fd5f32116a46faeba80a5b54d91aaeb4e824f118ec` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_DESIGN-REVIEW.md` | 26301 | `65cf779f121a84ec03c39a1be59349e4ebadec8c0fb5e61d21b9d472f6f59aa2` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_DESIGN.md` | 31501 | `888ed05ac66fa75cfd1b019d5ad679484e5d0b6128870b3b13c4227946211513` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_FIX.md` | 30889 | `4873c4321cfeb2ca7db4e217506f8e426a805e9da7fb521ee626db856bd23b5d` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_GATE.md` | 1079 | `e6df75749925ec4417c25ad6799bd1f2cdb909ff03db89ed713daac549c9287d` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/LATEST_IMPLEMENT.md` | 8808 | `176f42349478f9ea93f92d1222e4db46482694f64aa70eb22dba085fe41aa4e4` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/phase-0-1.patch` | 16143 | `ce27358f43946b27b2b890b139454e498236a4ff5ac1f470054e79dff7651142` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/screener-contract-r2.examples.json` | 9454 | `ddaee9ead03f56dbd6732f1ba840524997f35d78f89bc84de6efa318bf761e97` | 缺 |
| `docs/TASK-20261124-SCREENER-V2/screener-contract-r2.schema.json` | 33453 | `a34e26e71f427d5fd529c4136176fa78504ba74e5cda9fbcdfaa112e7775b1e5` | 缺 |
| `docs/开发运维/三服务启动指南.md` | 4526 | `3844b2ee31547aad7b69cebd83dd51557563ca7546909309d834d5b8fd100c93` | 缺 |
| `docs/指标选股基线梳理与实盘演进计划-V2.2-V3.0.md` | 44519 | `6c9a16bfbf7d7edcd972c091df585c4cdec01a77a6885e0d713d744c2091fc3c` | 有 |
| `docs/生产级重构总体方案/07-选股前端工作台重构方案.md` | 8838 | `2bb37b88f489e7bc6a2334051dd461d5238cc0dc9ab7bdd44462042aa70ddce6` | 缺 |
| `docs/生产级重构总体方案/08-选股扫描500错误排查与验证.md` | 4425 | `9819fb3abd461a0b65c9bfd9b8bc0a44f7dd56db4ef2ed73d3c1c75f08cf4485` | 缺 |

完整差异流 SHA-256 `4e7d3acff9294031237e547b3d8f6fb0afc143974e52930d85e48d2d5c0383d7`。
