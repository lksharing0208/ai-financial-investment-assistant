# 独立代码盲审与修复复验交接

## 任务与结论

| 项目 | 核验结果 |
|---|---|
| 任务 | `TASK-20260417-SCREENER-V22-V30-EVOLUTION` |
| 项目与范围 | `ai-finance-investment-assistant` · MCP、Backend、Frontend、specs |
| 工作区阶段 | `code-review`，实现 Gemini，独立审查 GPT |
| 本次阶段 | `finance-code-review` · 四仓工作区静态复核 |
| 任务状态 | `WAITING_APPROVAL` |
| 阶段结论 | **`WAITING_HUMAN`** |
| 人工门禁 | `requires_human: true` |
| Findings | **3 项 Blocker/P0 · 9 项 Major/P1 · 1 项 Minor/P2** |
| 下一步 | 人工确认 F01–F03 的隔离范围、数据恢复责任和清理审批边界。确认后由 Gemini 修复并提交复审证据。 |

## 证据与审查边界

本次检查点为 `review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md` 和同目录 `LATEST_GATE.md`。会话权限禁止写入 `.agents/handoff-packs/`，原有全局文件与本任务状态文件保持原样。

- `LATEST_CODE-REVIEW.md` 与任务归档 `04-code-review.md` 逐字节一致。任务号、四仓模块、四仓 HEAD 和 `state.json` 对齐。状态文件记录的是 Gemini 刚生成实现审查包、下一棒为 GPT 的检查点。
- 审查包第 16 行指向的全局 `LATEST_DESIGN.md` 实际属于 `TASK-20261128-SCREENER-MAIN`。本轮采用用户明确指定的 `specs/docs/指标选股基线梳理与实盘演进计划-V2.2-V3.0.md`（SHA-256 `dbe5e6e90b56de65f6de73536ed8d4517f0c97144943c8551b3e486955dc5035`）。审查包摘要宣称七级漏斗与相对强度排名门槛，验收采用设计第 5.4 节的六级漏斗和第 1.3 节的五组满分口径。
- 审查包四段可见 diff 与本地 `git diff HEAD` 文本前缀一致，specs 段完整。三个业务仓的包内 diff 均截断。本轮补读工作区的实际 diff、未跟踪的规则、财务引擎、脚本、迁移及相关调用链。148 是审查包使用普通 Git 状态得到的路径数，目录展开后为 152 条文件状态记录。备份、锁、旧任务归档和历史补丁没有被认定为本任务交付。
- 工作区混有此前任务及同步可靠性、竞价调度、供应商和部署改动。下表是实际工作区差异指纹。任务提交边界仍需 Gemini 在修复交接时给出逐仓清单并复核关联依赖。本轮结论覆盖本任务调用链和列明的问题，四仓整体合并状态仍需复审。
- GitHub 逐仓回读远端 main，与本地 `origin/main` 一致。工作区任务改动以本地 HEAD 为基准，四仓暂存区均为空。

| 仓库 | 本地 main HEAD | 远端 main | 本地领先 | 已跟踪差异 | 普通状态路径数 | 展开后未跟踪文件 |
|---|---|---|---:|---:|---:|---:|
| mcp-server-finance-data | `092c095e18c4b13102c7a32b67d0dc2f612016b3` | `4e33b41f19db6b9068a0359c745b8591a76cfd77` | 3 | 57 | 80 | 23 |
| ai-finance-backend | `2b31727b4124e3a1088dd14654375ca471e863d8` | `7b84c68a3714cc3cc65d000a52c063de203892a8` | 3 | 29 | 29 | 0 |
| ai-finance-frontend | `adadfc1b1a9b9311d39b1ec6abfa73cf8fdcaa46` | `ee5c3d8161e1675016f599cef0916369ae6100b1` | 3 | 13 | 13 | 0 |
| specs | `78aa64d6973873c8943ed539b57f452e716f3b35` | `16ec2bff1b077ec8c3548c0e21c22ab8e30d54ce` | 2 | 9 | 26 | 21 |

| 仓库 | 已跟踪 `git diff --no-ext-diff --no-textconv --binary HEAD` 的 SHA-256 |
|---|---|
| MCP | `b8594feb7157c3d711a20ade6599f13fbb332874f12da7e4ec2c4a78f66bba63` |
| Backend | `e00d2804bd6d8cfce965277ce8421686281f68bf6d7cb150723c0ea82c75d448` |
| Frontend | `030d810785c2297b6c1664c45e99f5b05b65b9f97df520d7feb5165eb8ee1c67` |
| specs | `c53b5021b181cd196055c1e7ff361f0e9e8bd6bb725502aa658dffc39360e2f5` |

新增关键文件也核对了内容。V2.2 规则、财务引擎、清理脚本、财务同步脚本与迁移 015 的 SHA-256 前 16 位分别是 `2d3cd5fdf7199c1e`、`30d621fec452b230`、`78710cf7ad7a38ea`、`06022a1a4a7904ea`、`c6242f5186e4e208`。

## Findings

### F01 · Blocker/P0 · 实盘候选以合成财报和预告替代缺失披露

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:1848`，`application/screening/fundamental_engine.py:26,90,113,137`，`mcp-server-finance-data/scripts/sync_financials_pit.py:27`。

**证据与场景**　候选接口查不到财报时按代码哈希生成营收、净利、估值、标准无保留审计意见及业绩预增，并用生成结果替换财务与预告对象。即使原先查到了真实的负面预告，只要财报缺失也会将它替换。拟用于同步的命令同样生成固定报告期及披露日的数据并写入正式 PIT 表。仓储按日期过滤，允许 `pit_baseline` 数据源，冲突更新可替换同主键的记录。

**影响**　缺失披露也能得到“财务准入通过”及合成的业绩亮点。早期历史日期也会得到事后构造的披露。同步路径若曾在实盘库运行，存在实际读数被合成数据污染的风险，实际运行情况待人工核验。

**最小修复与复验**　将合成数据构造移至测试隔离入口，生产读取拒绝合成及未验证来源。接入可审计的真实披露和更正来源，保留可用的真实负面预告，缺数返回结构化阻断。复验空财报、晚披露、只有负面预告、合成源、同主键重放与修订顺序，确认都不会伪造准入。若怀疑已经写入，先以只读方式识别来源和受影响快照，由责任人批准恢复计划。

**置信度**　高。

### F02 · Blocker/P0 · 买入预检与买入录入实际跳过双门禁

**位置**　`ai-finance-backend/app/api/v1/strategy_operations.py:115,154,170,338,403`，`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:2487,2693,2723`。

**证据与场景**　Backend 只在 `in_core_theme` 或 `fundamental_passed` 为布尔 `False` 时追加拒绝原因，但实际 MCP 逐股票预检响应没有生成这两个字段，MCP 的 `executable` 表达式也没有这两项。有效技术形态、正式行情和其他账户风控符合时，两项缺失均通过 Backend 检查。买入操作录入复用这一判断。

**影响**　不属于核心板块、命中财务红线或财务不可证实的候选仍可通过新增买入门禁并写入人工交易记录，破坏设计第 1.1 节与第三章要求。

**最小修复与复验**　在权威 MCP 预检输出逐标的板块及财务判定、取证日、质量和拒绝原因，明确评估与执行时点的使用规则。Backend 对适用的实盘策略只接受两项严格为布尔 `True`，缺失、非布尔、过期与未归属均拒绝。用真实序列化链路覆盖预检和买入录入，校验阻断路径无仓位、现金、流水写入。另覆盖非本策略和卖出路径，符合原账户契约。

**置信度**　高。

### F03 · Blocker/P0 · 清理预演先写入并删除，执行批次缺少完整白名单保护

**位置**　`mcp-server-finance-data/scripts/purge_non_core_theme_stocks.py:30–51`，`mcp-server-finance-data/src/mcp_server_finance_data/jobs/theme_seed.py:92,99,144,212`，`infrastructure/db/repository.py:2440,2961,3028`。验收依据为设计第八章第 2 项。

**证据与场景**　`--dry-run` 仍执行 `create_all()` 和种子函数。后者先删除退役主题及关联并提交，再分段写入主题、成分、基金和规则。两种模式参数同时出现时以 `--execute` 为准。执行路径忽略种子函数 `ok=False`，清理仅验证股票集合非空，随后删除白名单外的历史记录。部分核心主题缺失时仍可能有一个非空保留集。

**影响**　设计要求的备份前预演本身会改变数据库，正式删除前发生部分失败也可能留下已提交的数据变更。使用不完整保留集执行会把应保留的股票及历史误删。实际影响需核对运行记录。

**最小修复与复验**　使默认和显式预演严格只读，参数互斥。冻结并校验批准过的完整板块、成分、基金快照和清理范围，拒绝失败或不完整种子、未确认计划及备份条件未满足的执行。所有须共同生效的写入使用同一事务或经批准的独立版本切换。用隔离副本验证预演前后数据与结构一致、输入不完整时零写入、并发快照变化被拒、异常可回滚。真实库清理须另行审批。

**置信度**　高。

### F04 · Major/P1 · 基本面晚于计划生成，漏斗把技术达标混入财务通过数

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/jobs/strategy_daily.py:326` 与 `run_strategy_daily`，`application/screening/strategy_engine.py:1347`，`application/market_data/market_tools.py:2065,2124,2151–2193`。

**证据与场景**　每日状态机和正式计划依据技术结果生成，财务结果在返回候选和观察列表时才附加，未收回不达标标的的 `eligible` 与正式计划。财务通过数只遍历有限返回结果，并把第三关写成 `max(财务通过数, 突破数)`。第二关用已评估数替代达标数。一个已突破且命中财务红线的标的仍能推高第三关数字。

**影响**　落库正式计划、候选列表、漏斗以及财务复盘结果表达不同的准入结论。截断和分页可改变漏斗统计口径。

**最小修复与复验**　将同批次 PIT 决策纳入候选快照及正式计划准入，观察和排雷复盘独立表达且不可执行。以完整评估集逐环节统计实过数量和淘汰原因，最后分页。复验“技术满分、财务拒绝”、缺数、只观察和超过返回上限的样本，核对各关样本集合及两种读法。

**置信度**　高。

### F05 · Major/P1 · 财务红线和分层阈值遇到空字段或边界值时误判

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/application/screening/fundamental_engine.py:321,348,389,412,478,492,507,559,647`。验收依据为设计第 1.1 节及第 3.1–3.3 节。

**证据与场景**　审计意见缺失时默认为标准无保留，商誉占比缺失时当作零。第一层以合同负债达标豁免负经营现金流，缺少现金流占营收至少 -5% 的联合判断。第二层将流动比率为空视为满足至少 1.10。订单亮点在合同负债占营收比例不可计算时仍可命中。

**影响**　接入真实财报后，部分披露的企业和确实未达要求的企业会被放行或被评为经营亮点。

**最小修复与复验**　逐条对齐设计表中的空值、适用条件和临界值，区分证据缺失、实测不合格及明确披露的零值。将负现金流豁免的两个条件与二层流动比率做组合复验，覆盖审计、商誉未知和亮点缺项。

**置信度**　高。

### F06 · Major/P1 · 迁移 015 未接入正式升级入口

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/db/migrations/015_core_theme_etf_fundamental_pit.sql:4,55`，`infrastructure/db/migrate.py:67`，`infrastructure/db/database.py:118,133`，`mcp-server-finance-data/migrations/versions/0002_sync_job_audit.py:5,9`，`application/context.py:82`。

**证据与场景**　015 修改既存 `strategy_rule_version` 和 `etf_kline_daily`。正式迁移入口执行 Alembic `upgrade head`，当前仅到 0002，其 `init_schema` 没有补这两张既有表的新列。生产上下文也跳过自动建表。新建内存库的建表会掩盖存量库路径。

**影响**　存量 PostgreSQL 按现有升级命令运行后，种子、基金行情与候选查询仍可能因缺列或缺表失败。无法以新库的单测结论证明升级兼容。

**最小修复与复验**　接入有唯一修订号的正式迁移，兼顾既有手工升级库、已有版本和新装库，明确备份、预检、回滚或恢复路径。审批后在隔离的存量副本中分别验证这些入口及启动后的候选读链路。

**置信度**　高。

### F07 · Major/P1 · 定时同步会重新写回非核心股票

**位置**　`mcp-server-finance-data/scripts/daily_sync.py:42,179–235`，`src/mcp_server_finance_data/jobs/sync_market_bulk.py:70,93,131`，`scripts/sync_daily.py:29`，`jobs/compute_indicators.py:59`，`jobs/strategy_daily.py:326`。

**证据与场景**　主日更入口先全量刷新证券主数据，再不带 `codes` 调用全市场日线同步。替代路径混入关注清单，不与核心名单取交集。单脚本、指标和策略读到空名单时又退回全市场。执行完数据清理后，只要进入常规定时路径，非核心证券就能重新入库。

**影响**　清理后的数据边界无法维持，覆盖率、成本和核心池统计与设计第四章不符。

**最小修复与复验**　主日更、补偿、回填、手工范围和策略计算共用已校验的核心快照，并明确 A 股个股与指数、基金的职责。空或不完整白名单显式阻断。复验普通调度、空池、混入非核心关注项和清理后的下一次日更。

**置信度**　高。

### F08 · Major/P1 · 历史候选读当前板块映射，成分修订后无法回放原判定

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/infrastructure/db/repository.py:2457,2586,2624,2652,2700`，`jobs/theme_seed.py:144,195–213`，`application/market_data/market_tools.py:1799,1965,1981,1995,3441–3508`。

**证据与场景**　核心名单只过滤主题 ID，可选版本没有由候选查询传入。映射的 `as_of` 只用于 ETF 日线查询，股票与板块关系读取当前关系行。种子按现有版本覆盖关系。缓存分支先过滤状态统计的用数，却再次从未携带白名单过滤的函数读取正式候选。

**影响**　某股票后续移出班底、增加关系或改层后，回查同一个落库交易日会变更候选集、层级、财务准入和基准 ETF。缓存候选还可能与该日观察列表使用不同股票池。

**最小修复与复验**　冻结日报使用的板块、成分、ETF 及财务证据引用，历史查询使用对应版本或有效期。候选与观察使用同一集合，缺失历史版本时显示不可复现。复验换板块、改层、改主基金后回查同一日，缓存和重算应在已知输入版本下逐字段一致。

**置信度**　高。

### F09 · Major/P1 · 基金时点及收益口径混用，缺基金证据可提升质量等级

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:1826–1846,1877`，`infrastructure/db/repository.py:3086–3137`。验收依据为设计第 1.2 节及第七章第二阶段。

**证据与场景**　个股 20 日自身收益缺失时改用相对沪深 300 超额 `rs_20d` 再与基金收益相除。基金端使用 `as_of` 之前最后可用的记录，未验证两端使用相同交易日区间。基金不存在或 `above_ema20` 未知时，`is not False` 让趋势条件通过，可将满分再启动标的提升至甲级。

**影响**　前端展示的“跑赢板块基金”可能方向错误，缺数也会触发更高质量分级，影响交易员仓位判断。

**最小修复与复验**　只使用设计定义的两套原始收益及严格对齐的区间端点，返回基金取证日期和缺数原因。基金趋势必须获得显式确认才参与分级。复验基金缺报、历史长度不足、沪深 300 非零收益及多板块主基金选择。

**置信度**　高。

### F10 · Major/P1 · 历史日期没有传到候选路由

**位置**　`ai-finance-frontend/src/views/IndicatorScreenerView.vue:365–386`，`ai-finance-frontend/src/api/backend.ts:577`，`ai-finance-backend/app/api/v1/trend_pullback.py:20–24`。

**证据与场景**　页面以 `as_of` 调用候选接口，客户端按原参数名生成查询串，Backend GET 只绑定 `date`。选定历史日期时，候选接口仍以默认最新日期返回，Dashboard 单独使用所选日期，页面把两者合成同一工作台。该错配在本地 HEAD 已存在，改造后仍影响本任务新增的历史查询验收。

**影响**　页面可能同时显示历史市场门禁和最新候选及计划，错误关联历史交易日的决策证据。

**最小修复与复验**　统一 Frontend 至 Backend 的日期参数，保留对已发布 `date` 的兼容。以返回的 `trade_date` 对齐同一页面用数，并阻止旧请求覆盖新选择。复验两天返回不同候选及不同市场门禁的端到端场景。

**置信度**　高。

### F11 · Major/P1 · 多维查询只过滤短列表且将缺证据显示为通过

**位置**　`ai-finance-backend/app/api/v1/trend_pullback.py:20–65`，`ai-finance-frontend/src/views/IndicatorScreenerView.vue:54,114–132,241–277,373–377,761–768`，`mcp-server-finance-data/src/mcp_server_finance_data/application/market_data/market_tools.py:2039–2045,2222`。

**证据与场景**　实现摘要宣称 Backend 支持四个筛选参数和漏斗开关，实际只声明日期、上限、账户。页面请求最多 50 个正式结果，观察列表再被 MCP 截断为 200，随后才在前端筛选与排序。缺 `fundamental` 的记录会留在“通过”筛选，显示“财务准入通过”，默认筛选选项当前为全部，和设计默认仅看通过不符。

**影响**　真实符合条件且排在返回边界后的标的无法被检索，空证据会误导用户。财务红线复盘也只能搜索碰巧被技术短列表返回的记录。

**最小修复与复验**　在同日落库候选/排雷数据上先做组合筛选和稳定排序，再分页。同步 Backend、MCP 和 Frontend 参数、返回总数和状态约定。财务通过需显式为真，缺失单独反馈，默认仅显示通过。复验目标记录位于原截断界限之外及旧响应缺字段的场景。

**置信度**　高。

### F12 · Major/P1 · 规则落库没有成为运行权威

**位置**　`mcp-server-finance-data/src/mcp_server_finance_data/jobs/theme_seed.py:33–82`，`application/context.py:76–85`，`application/screening/strategy_config.py:21,81`，`application/screening/fundamental_engine.py:197–209,344–444`，`application/market_data/market_tools.py:1858–1867,1917–1958`。验收依据为设计第四章第 1 项。

**证据与场景**　种子将 JSON 写入规则版本表，运行时仍按文件选择硬编码版本，财务评估调用没有传入该版本的财务配置，多个阈值直接写在评估函数中。策略缓存标识组合两个文件哈希，未绑定实际评估的财务和板块证据。数据库切换规则时，运行态可以继续使用文件及硬编码参数。

**影响**　数据库规则治理、实际决策和审计版本脱节，同一策略标识下的历史结果无法据此完整重放。

**最小修复与复验**　以版本化、不可原地覆盖的已发布数据库规则作为实盘权威。同步、候选、预检和日报共享解析结果，存下财务及板块版本与快照引用。复验两份不同阈值规则的读取、启用、旧版回放及绑定缺失时报错。

**置信度**　高。

### F13 · Minor/P2 · 异常分支直接渲染规则内部状态

**位置**　`ai-finance-frontend/src/views/IndicatorScreenerView.vue:189,598–600`，`ai-finance-frontend/src/components/ScreenerCandidateDetail.vue:452–455`，`mcp-server-finance-data/src/mcp_server_finance_data/application/screening/strategy_engine.py:1327–1336`。

**证据与场景**　组件把上游告警和 `failures` 原样渲染。新状态机在五组门禁未通过时把原始状态拼入失败文本，在选股详情可到达该显示分支。模板字面量扫描无法识别这一类载荷。

**影响**　异常路径仍展示内部枚举与缩写，偏离第 5.2–5.3 节要求。

**最小修复与复验**　以稳定原因码加中文消息映射覆盖失败、缺数、告警和未知码。使用真实形态拒绝、配置缺失及异步错误响应复验中文渲染。

**置信度**　高。

## 四仓契约与复审范围

规则 JSON 第 122–132 行的 11 项定参逐项与设计第六章一致。源码可定位次一交易日判断、止跌日 ATR 追价参考、信号日收盘固定 R 和基础 ATR 止损路径。运行结果仍须复验。

| 仓库 | 修复及复审证据 |
|---|---|
| MCP | 真实数据来源与修订、PIT 时点、核心池、每日落库、基金端点对齐、规则版本、清理与正式迁移。检查状态机 11 项参数、次一市场交易日、复权转换及正式计划证据与现行规范一致。 |
| Backend | 保留账户归属、服务端凭证和市场门禁，逐标的核对严格财务和板块准入。比对预检与录入错误载荷、零写入、价格尺度、计划身份和 2R 校验。 |
| Frontend | 由 Backend API 取数，针对选中日期、过滤、排序、分页和观察/拒绝状态验证界面。错误路径检查中文文本和缺证据状态。 |
| specs | 用本任务归档设计替代串任务的全局引用。统一候选、历史日期、漏斗、预检、PIT、清理及迁移契约和示例。列明各仓交付文件、主动排除的工作区其他改动和保留历史依据。 |

**待人工核实**　当前数据库是否执行过财务种子或清理，实际合成数据污染范围，目标库可恢复备份和数据责任人。设计第 7 章的附加主题、双创止损演进及第四阶段持仓退出未被本任务目标明确纳入，须在交付中标明对应阶段。涉及当前持仓、历史复盘、基准指数和非核心资产读链路的保留/清理范围需要批准后再执行。

**本次未执行**　单元、集成、端到端、手工功能、类型检查、编译、构建、静态扫描、打包、联调、数据库连接、SQL/DDL/迁移、同步、清理、CI/CD、部署及交易操作。实现方报告的 MCP 30 个测试、Backend 16 个测试及前端构建属于其自报，本轮仅静态复核其中相关测试源码及实际调用链。

## FIX_VERIFY_PACK

```markdown
【双引擎:收口】 TASK-20260417-SCREENER-V22-V30-EVOLUTION · Gemini
此接力以人工门禁明确解除为生效条件。待确认时先读取 LATEST_GATE.md 汇报门禁进度，保持 WAITING_HUMAN。
获准后读取 review-handoffs/TASK-20260417-SCREENER-V22-V30-EVOLUTION/LATEST_FIX.md、同目录 LATEST_GATE.md 和 .agents/handoff-packs/TASK-20260417-SCREENER-V22-V30-EVOLUTION-state.json，核对 task_id、批准范围、四仓 SHA 和当前改动。
按 F01–F03、F04–F12、F13 顺序修复，提交逐项复验与真实四仓 diff，覆盖未跟踪的新文件。清理、数据库恢复、迁移和任何生产操作按各自的授权执行。
将结论写入 LATEST_DELIVERY.md 并交回 GPT 独立复审。P0/P1 闭环且证据复核通过后才可放行。
```
