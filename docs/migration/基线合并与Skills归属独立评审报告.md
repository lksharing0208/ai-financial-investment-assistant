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
