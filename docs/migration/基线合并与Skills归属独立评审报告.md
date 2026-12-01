# AI 金融投资助手与 MCP 数据服务基线合并独立评审报告

> **评审对象**：五仓收口迁移方案（主线 A：`ai-finance-assistant` + `ai-invest-assistant` → `ai-financial-investment-assistant`；主线 B：`mcp-finance-data` → `mcp-server-finance-data`；以及 Skills 向 `ai-software-workbench` 迁移的必要性评审）  
> **评审结论**：**CONDITIONAL PASS（有条件放行）**  
> **评审日期**：2026-12-01

---

## 1. 评审总览与核心裁定

本次评审基于 2026-12-01 对 6 个关联仓库（含上游 [ai-software-workbench](https://github.com/lksharing0208/ai-software-workbench)）的提交历史、目录结构、文件 Blob SHA 与核心源码变更的实证核查，给出三项核心裁定：

1. **双主线收口方向成立**：保留 [ai-financial-investment-assistant](https://github.com/lksharing0208/ai-financial-investment-assistant) 与 [mcp-server-finance-data](https://github.com/lksharing0208/mcp-server-finance-data) 作为两条主线的唯一活跃基线，可彻底消除多仓规则漂移与维护碎片化。
2. **禁止立即盲目合入与切流**：实证审计暴露出 **4 项 P0/高风险阻断问题**（`mcp-server-finance-data` 提交 `93b6d6d` ORM 与 Alembic 漂移、`specs` gitlink 缺 `.gitmodules` 且滞后 9 次提交、文档同内容异名双写、活跃任务 `TASK-20261201-BACKTEST-TRADING-DESIGN` 尚未闭环），须按前置条件逐项销项后放行。
3. **Skills 必须分层归属至 `ai-software-workbench`，不可全量留守或全量搬迁**：通用研发 Skills 应彻底退役上移至工作台，跨项目金融合规策略与缺失投研子域择优并入 `verticals/finance/`，项目专属参数与产品编排留在 `ai-financial-investment-assistant`。

---

## 2. 实证级阻断与高风险问题清单

| 编号 | 级别 | 所属范围 | 实证发现（附提交/SHA 证据） | 评审整改要求 |
|---|---|---|---|---|
| **R-01** | **P0 阻断** | 主线 B (`mcp-server-finance-data`) | 提交 [`93b6d6d`](https://github.com/lksharing0208/mcp-server-finance-data/commit/93b6d6d0f3dd3f4cf78e7a66be9c1c42ac572295)（+7,035/-1,906 行，commit message 为 `init`）改动了 `infrastructure/db/models.py`（+188 行）与 `database.py`（+50 行），但 `migrations/versions/` **未新增 Alembic 迁移文件**（仍仅含 `0001_adopt_finance_schema.py`），且变更文件全为 `modified`（存在 `git commit -am` 漏提未跟踪模块风险）；后续 [`652248c`](https://github.com/lksharing0208/mcp-server-finance-data/commit/652248ce78918dc79116cf9a1f3a35c141b38b24) 与 [`561d4b6`](https://github.com/lksharing0208/mcp-server-finance-data/commit/561d4b6df5941e704e6565467d5877f3dc79e17a) 仅改 `docs/` 契约未改代码 | 切流前在全新克隆目录运行 `uv sync --frozen --all-extras && python -m compileall src && pytest -q`；核查本地未提交文件并补齐 ORM 增量变更对应的 `0002_*` Alembic 迁移脚本 |
| **R-02** | **P0 阻断** | 主线 A (`ai-financial-investment-assistant`) | 基线根目录 `specs` 为 gitlink，指向 `ai-finance-assistant` 的 [`1c375797`](https://github.com/lksharing0208/ai-finance-assistant/commit/1c375797cd47a6ebca14bf4d26143826f1fa5cf6)（2026-11-30），滞后最新 HEAD [`de39ae1`](https://github.com/lksharing0208/ai-finance-assistant/commit/de39ae1fbc876364ea36faa974eb7d49b279324a)（2026-12-01）整整 **9 次提交**（遗漏回测资金模式、成交回合约束、首笔入场风险与加权成本字段），且仓库根目录**缺失 `.gitmodules`** | 彻底移除残缺 `specs` gitlink，将 `ai-finance-assistant` 权威规范实体迁入基线 `specs/` 目录，消除跨仓子模块断链 |
| **R-03** | **P1 高风险** | 主线 A 文档双写 | 字节级 SHA 比对显示，基线 `docs/screener/`（19 文件）与旧仓 `docs/十五五核心板块候选池工作台/`（16 文件）有 **9 份核心文件完全一致**（如 `回测数据库设计.sql` SHA `c33f53c3`、`回测数据库设计.md` SHA `f0074095`、`交易模拟规则与订单记录.md` SHA `783f919b`），其中 `参考基线文件.md` 与 `回测与实盘参考基线.md` 属于**同内容异名重复**（SHA `88435368`） | 严禁整目录拷贝覆盖；删除异名重复件，仅增量迁入旧仓独有的 7 份规格文档并维护统一 `README.md` 索引 |
| **R-04** | **P1 高风险** | 主线 A 研发态锁 | 基线 `handoffs/ACTIVE_TASK.json` 当前挂起活跃任务 `TASK-20261201-BACKTEST-TRADING-DESIGN`（阶段 `design_review`，状态 `WAITING_APPROVAL`）；同时基线 8 个旧研发 `SKILL.md` 及 `dist/*.zip` 仍停留在 11-29 版本 | 在独立分支（如 `feat/repo-consolidation`）执行合并或在当前设计评审闭环后合入 `main`，避免破坏进行中的跨客户端接力上下文 |

---

## 3. 专项评审：是否有必要将 Skills 迁移至 `ai-software-workbench`？

### 3.1 现状核查结论
经遍历 [ai-software-workbench](https://github.com/lksharing0208/ai-software-workbench)（HEAD `3a437d24`），该仓库已具备完整的两层 Skill 架构与工程化底座：
- **通用研发层（`skills/`，18 个）**：`ai-rd-workflow`、`intent-router`、`project-analysis`、`requirement-analysis`、`architecture-design`、`api-design`、`database-design`、`ui-prototype`、`design-detail`、`design-review`、`code-implementation`、`code-refactoring`、`code-review`、`test-design`、`service-integration`、`acceptance-review`、`project-delivery`、`human-gate`。
- **金融垂直层（`verticals/finance/skills/`，12 个）**：`finance-account-ledger-review`、`finance-data-validation`、`finance-market-research`、`finance-mcp-integration`、`finance-portfolio-risk`、`finance-production-readiness`、`finance-quant-research`、`finance-scenario-risk`、`finance-strategy-design`、`finance-strategy-validation`、`finance-trade-review`、`finance-trader-expert`，配套 `DOMAIN.md`、`adapter.yaml`、`references/`、`scripts/`、`templates/`。
- **多端分发与校验底座**：`clients/`（`antigravity`/`chatgpt`/`codex`/`gemini`）+ `scripts/validate_skills.py` + `scripts/package_clients.py` + `scripts/build_handoff.py`。

### 3.2 必要性评审裁定（三分法）

| Skill 来源与类别 | 是否有必要迁入 `ai-software-workbench` | 评审依据与风险分析 |
|---|---|---|
| **1. 基线旧版 8 个研发 Skills**<br>（`ai-financial-investment-assistant/ai-agent/dev-skills/skills/`） | **必须上移退役（无需拷贝）** | `ai-software-workbench/skills/`（18 个）已是其完整超集且持续同步最新 12-01 接力协议；在项目仓继续保留旧版 8 个 Skill 与过期 `.zip` 包只会造成多端行为不一致。项目仓仅需保留 `project-adapters/` 项目适配器即可。 |
| **2. `ai-invest-assistant` 中的通用金融合规策略与 6 个缺失投研子域** | **有必要择优并入 `verticals/finance/`** | 工作台 `verticals/finance/` 目前缺少机器可读 `policies/*.yaml`（金融安全、数据质量、用户隔离）以及宏观/行业/个股基本面/ETF/交易计划/综合投研报告 6 个通用子域；将其规范化为 `finance-*` 沉淀进工作台，可复用于所有金融项目并由工作台统一校验打包。 |
| **3. `ai-invest-assistant` 中与工作台重叠的 7 个 Skill + 本项目专属配置** | **禁止重复迁入；专属绑定项留驻本项目仓** | `market-data`、`strategy-analysis`、`portfolio-management`、`risk-management`、`trade-journal` 等与工作台现有 `verticals/finance/skills/` 存在明显同义重叠，直接搬入会导致意图路由冲突（仅应吸收其低 Token 约束与输出模板）；而绑定**十五五 14 核心板块、D01–D17 硬评分、`mcp-server-finance-data` 64 工具契约**的配置和产品级主控必须留在 `ai-financial-investment-assistant`，保持工作台的跨项目通用性。 |

---

## 4. 合并放行检查清单（Sign-off Checklist）

在正式执行合并提交与旧仓归档前，须逐项确认以下 6 条门禁全部打勾：

- [ ] **门禁 1（主线 B 代码完整性）**：`mcp-server-finance-data` 在全新目录执行 `uv sync --frozen --all-extras && python -m compileall src && pytest -q` 全部通过，无 `ModuleNotFoundError`。
- [ ] **门禁 2（主线 B 数据库安全）**：已对生产 PostgreSQL 完成 `pg_dump` 备份，`0001_adopt_finance_schema` 纳管与 `93b6d6d` 增量 `0002_*` Alembic 迁移在预演库验证无误。
- [ ] **门禁 3（主线 B 流量验收）**：新服务 `GET /readyz` 返回 HTTP 200，`tools/probe_mcp_http.py` 探测全绿，`ai-finance-backend` 与 Nginx 已切换至新 Token 与端点。
- [ ] **门禁 4（主线 A 单一真源）**：已移除基线残缺 `specs` gitlink，完成 `docs/screener/` 与 `specs/` 去重落盘，且全仓无 `ai-finance-frontend` 及废弃 `ngrok` 残留。
- [ ] **门禁 5（Skills 分层与校验）**：已完成通用研发 Skills 退役、通用金融策略/缺失子域并入 `ai-software-workbench/verticals/finance/`，且统一校验脚本对工作台与项目配置全部通过。
- [ ] **门禁 6（旧仓退役公告）**：已在 `ai-finance-assistant`、`ai-invest-assistant`、`mcp-finance-data` 首页 `README.md` 标注迁移目标地址并设为 GitHub Read-Only Archive。


---

## 7. GPT 交叉评审补充（2026-12-01）

> 本节是对 Gemini 提供的迁移方案和原评审报告进行的第二视角交叉评审，不覆盖或改写原始评审记录。  
> 评审范围：迁移拓扑、当前 main、Specs gitlink、Skills 归属、MCP 数据库迁移、回测任务门禁、用户既定执行约束。  
> 结论：**CONDITIONAL PASS（仅认可目标架构方向）；NO-GO（不批准直接执行全量迁移）。**

### 7.1 本次核验基线

本次核验的五个目标仓库：

| 仓库 | 当前 main SHA |
|---|---|
| ai-software-workbench | 3a437d24ce96543a765c4d585e2eb6775dd6430e |
| ai-financial-investment-assistant | bc47cd481302ed9dfee01b9da496095bcef58554 |
| ai-finance-front | 9a27153a384d983e417beffc4c30ce5242d8fd54 |
| ai-finance-backend | b8783966264d65d1d71a1d31da52e2b5a3ddb18d |
| mcp-server-finance-data | 6e97439ce0fbe0ff075c15c8463ada5ce88352df |

三个迁移来源仓库：

| 仓库 | 当前 main SHA | 当前是否归档 |
|---|---|---|
| ai-finance-assistant | de39ae1fbc876364ea36faa974eb7d49b279324a | 否 |
| ai-invest-assistant | 1e4c6c55d58a57f8d19bf45e5cd1fea42e1fa633 | 否 |
| mcp-finance-data | 46256211cf080c665571bb37b54d1bf96b91fb89 | 否 |

原评审报告记录的 ai-financial-investment-assistant HEAD dab3edfa 已不是当前 main HEAD。当前 main 为 bc47cd48；两者之间有 6 个提交，包含迁移方案、迁移评审和任务接力记录变化。冻结任务基线与当前仓库 HEAD 必须分别记录，不得混用。

### 7.2 GPT Findings

#### G-01｜P0：原六仓矩阵不等于五仓目标架构

证据：原方案“六仓现状与角色定位矩阵”未列出 ai-finance-front、ai-finance-backend，但当前任务 state 和五仓基线均将两者列为独立核心仓库。

影响：迁移目标可能遗漏 Front/Backend 的独立职责、API 契约和部署配置，造成“总控仓吸收业务代码”或职责不清。

裁定：目标拓扑明确为五个活跃仓库；另将 ai-finance-assistant、ai-invest-assistant、mcp-finance-data 列为三个迁移来源仓库。Front、Backend 不合并。

#### G-02｜P0：MCP Alembic 迁移不能直接放行

证据：当前 migrations/versions 只有 0001；0001 调用 init_schema；0001 downgrade 不可用；migrate.py 对非空数据库要求备份。当前 main 相比 93b6d6d 只有后续文档/协作文件变化，未看到新增 0002 migration。

影响：已经登记 0001 的数据库不会重跑 0001，模型增量可能未应用；不同历史数据库状态可能得到不同结果。

裁定：按空库、无版本历史库、已登记 0001 的数据库三类分别设计和验证；显式补齐 0002；执行真实恢复演练。生产迁移暂不放行。

#### G-03｜P0：切流方案缺少可验证回退闭环

证据：原方案提出备份、迁移、改配置、切换 launchd，但没有完整定义影子验证、只读切换、观察窗口、旧服务保留、Token 回退、数据库回退和触发条件。

影响：即使 /readyz 返回 200，也不能证明业务数据、工具语义和调用方兼容；失败时可能无法快速恢复。

裁定：新增工具兼容矩阵、影子请求、分阶段切换、旧服务保留和回退演练门禁。

#### G-04｜P1：Specs gitlink 断链判断正确，但迁移必须有逐文件证据

证据：specs gitlink 指向 1c375797；ai-finance-assistant 当前 main de39ae1f，比较结果 ahead_by=9；主项目根目录没有 .gitmodules。

裁定：实体迁移后移除 gitlink；每个文件记录源/目标 SHA、路径和链接检查结果。历史 task state 中的旧仓库地址与 SHA 保留，不得回写历史证据。

#### G-05｜P1：回测任务状态与原迁移方案描述不一致

证据：当前 ACTIVE_TASK 指向 TASK-20261201-BACKTEST-TRADING-DESIGN；state 为 WAITING_INPUT、gate blocked、review REVISE、独立性门禁 BLOCKED_AUTHOR_RUNTIME_MODEL_ID_UNVERIFIED；F01–F12 尚未关闭。

裁定：原文 WAITING_APPROVAL 更正为真实状态。回测文档可以作为待审设计资产迁移，但不得标为已批准实施基线；不得借本迁移任务修改回测 DDL、ORM、数据库或业务源码。

#### G-06｜P1：D01–D17 与五组 10/10 评分必须分层表述

证据：当前演进基线明确 D01–D17 是人工冻结业务裁定；五组硬指标同日全部通过才满足 10/10 技术准入；十四个核心主题限定证券池。

裁定：不得写成“D01–D17 五组评分规则”。必须分别描述 14 个核心主题、17 项业务裁定、5 组硬指标和 10/10 准入。

#### G-07｜P1：Skills 迁移需要完整映射，不能只证明数量覆盖

证据：ai-invest-assistant 有 16 个 Skills、3 份 YAML 策略和 6 份模板；工作台当前有 18 个通用研发 Skills、12 个金融垂直 Skills。旧 dual-engine 的文件总线语义不等同于单个 ai-rd-workflow 文件。

裁定：明确 16 个金融 Skills 的去向、8 个旧研发 Skills 的行为映射、YAML Schema、模板归属和路由回归；finance-backtest-review 作为项目级扩展处理，除非另行批准上移工作台。

#### G-08｜P1：工作台接力安全问题关闭前不能退役旧流程

证据：当前回测任务独立 Review r1.md 的 F09 指出 build_handoff.py 可能覆盖其他活动任务或同 task_id 历史产物；F10 指出 tracked/untracked Diff 缺少内容级敏感信息扫描。

裁定：F09/F10 修复并通过本地负向测试之前，不得将工作台接力脚本设为唯一入口，不得清理旧流程的最后一条可恢复路径。

#### G-09｜P1：分支、CI/CD 和仓库归档必须服从用户授权

证据：用户既定项目约束为只在 main 工作、不新建分支、不执行 CI/CD；三个迁移来源仓当前均未归档。

裁定：文档迁移在 main 串行提交；本轮不执行 CI/CD；旧仓归档必须在所有消费者、Issues、PR、发布物和迁移资产核验完成后，再由用户明确批准。GitHub Archive 会使仓库内容和协作对象只读，不能作为普通清理步骤。

#### G-10｜P1：模块地图与插件/工作台 Skills 归属需要同步

证据：当前 module-map.md 仍以 ai-finance-frontend 作为模块 ID/路径线索；工作台金融 Skills 为 12 个，而插件已有 13 个。

裁定：将新任务默认模块 ID 和路径统一为 ai-finance-front；明确插件的 13 个 Skills = 工作台 12 个金融 Skills + 项目级 finance-backtest-review 扩展，避免来源数量和能力归属不一致。

#### G-11｜P2：Specs 文档去重数量需精确表达

证据：Blob SHA 核验发现 8 份同名文件一致，另有 1 份异名重复（回测与实盘参考基线.md 与 参考基线文件.md）；另有 6 份实质独有文档，README 内容不同。

裁定：迁移时按 9 份重复内容、6 份独有文档、1 份需合并的 README 索引处理，不整目录覆盖。

### 7.3 交叉评审后的最终裁定

1. 保留五个目标活跃仓库、两条业务主线和一个上游工作台的架构方向。
2. 原迁移方案修订为“五个目标仓库 + 三个迁移来源仓库”，不再遗漏 Front/Backend。
3. Specs gitlink 迁移方向成立，但实体迁移和路径校验完成前不能移除来源依据。
4. MCP 迁移仍是 P0 阻断；缺少 0002、数据库状态分类、恢复演练和完整切流回退证据。
5. Skills 分层方向成立，但须完成 16 个金融 Skills、8 个研发 Skills 的逐项行为映射；工作台 F09/F10 关闭前不得退役旧接力流程。
6. 当前回测任务仍为 WAITING_INPUT / REVISE / BLOCKED；本交叉评审不替代该任务的正式独立复审，也不解除其门禁。
7. 只允许按用户约束在 main 串行更新文档；不新建分支、不执行 CI/CD、不修改生产数据库、不切换生产服务、不归档旧仓。

### 7.4 本次未执行与下一步

本次只读取 GitHub 文件、目录树、提交比较和任务状态；没有执行代码测试、构建、数据库连接、数据迁移、生产切流、CI/CD、部署或仓库归档。

**唯一下一步：先确认修订后的五仓目标拓扑和三仓迁移来源边界；随后按 Phase 0 关闭 P0 迁移门禁。**

