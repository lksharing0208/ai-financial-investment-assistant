# 研发工作流与阶段门禁

## 1. 工作流与双引擎文件总线接力

```text
任务进入
  ↓
[Stage 0] 项目识别 + 工程上下文勘探 (Engine G: Gemini)
  │  ├─ 写入文件：.agents/handoff-packs/LATEST_EXPLORE.md
  │  └─ 输出提示词：让 ChatGPT 读取 LATEST_EXPLORE.md 执行【双引擎:设计】
  ↓
[Stage 1-2] 需求澄清 → 概要设计 → 详细设计与拆卡 (Engine C: ChatGPT)
  │  ├─ 读取文件：.agents/handoff-packs/LATEST_EXPLORE.md
  │  ├─ 写入文件：.agents/handoff-packs/LATEST_DESIGN.md 与 LATEST_IMPLEMENT.md
  │  └─ 输出提示词：让 Gemini 读取 LATEST_DESIGN.md 审设计，或读取 LATEST_IMPLEMENT.md 实现
  ↓
[Stage 3] 异构设计审查 (Engine G 核查真实源码匹配度 / Engine C 核查状态机与安全边界)
  │  ├─ 读取文件：.agents/handoff-packs/LATEST_DESIGN.md + 本地源码
  │  ├─ 写入文件：.agents/handoff-packs/LATEST_DESIGN-REVIEW.md
  │  └─ 输出提示词：PASS 则让 Gemini 读取 LATEST_IMPLEMENT.md 实现；REVISE 则让 ChatGPT 读审查文件修订
  ↓
[Stage 4] 代码实现 (Engine G: Gemini 唯一写者 Single-Writer)
  │  ├─ 读取文件：.agents/handoff-packs/LATEST_IMPLEMENT.md + LATEST_DESIGN.md
  │  ├─ 写入文件：.agents/handoff-packs/LATEST_CODE-REVIEW.md (含实现总结 + 多仓真实 git diff)
  │  └─ 输出提示词：让 ChatGPT 读取 LATEST_CODE-REVIEW.md 执行【双引擎:审代码】
  ↓
[Stage 5] 独立代码盲审 (Engine C: ChatGPT 异构红队盲审)
  │  ├─ 读取文件：.agents/handoff-packs/LATEST_CODE-REVIEW.md + .agents/QUALITY_REVIEW.md
  │  ├─ 写入文件：.agents/handoff-packs/LATEST_FIX.md (含 Blocker~Info / P0~P3 Findings 与修复单)
  │  └─ 输出提示词：让 Gemini 读取 LATEST_FIX.md 执行【双引擎:收口】
  ↓
[Stage 6] 修复收口 + 验证记录 + 多仓文档同步 + 交付总结 (Engine G: Gemini)
     ├─ 读取文件：.agents/handoff-packs/LATEST_FIX.md
     └─ 写入文件：.agents/handoff-packs/LATEST_DELIVERY.md
```

用户已提供明确且已确认的需求/设计时，可以跳过已完成阶段；必须记录跳过依据，**不得跳过异构代码 Review（严禁代码编写者自评 PASS）**。双引擎分工细则见 [DUAL_ENGINE.md](./DUAL_ENGINE.md)。

## 2. 阶段状态

| 状态 | 含义 | 后续动作 |
|---|---|---|
| `READY` | 当前阶段输入完整，可继续 | 进入规定的下一阶段 |
| `NEED_INPUT` | 缺少事实或必要输入 | 停止，询问具体信息 |
| `NEED_DECISION` | 存在多个合理方案，需负责人选择 | 停止，给出选项与影响 |
| `WAITING_HUMAN` | 已触发人工门禁 | 等待明确答复 |
| `REVISE` | 当前产出有问题 | 返回当前阶段修订 |
| `PASS` | 当前阶段审查通过 | 按流程进入下一阶段 |
| `COMPLETED` | 约定范围内工作完成 | 输出交付记录 |

状态必须由本阶段证据支持，不得为了推进流程而把待确认事项改成 READY。

## 3. 阶段输入与输出

| 阶段 | 最小输入 | 必须输出 |
|---|---|---|
| 需求澄清 | 目标、背景、已有约束 | 范围、验收标准、假设、未知项、状态 |
| 概要设计 | 已确认需求、项目上下文 | 模块职责、主流程、边界、接口/数据概要、风险 |
| 设计审查 | 需求 + 概要/详细设计 + 项目规范 | 结论、分级问题、证据、人工门禁状态 |
| 详细设计 | 已审查概要、项目真实结构 | API、字段、类职责、SQL/DDL、事务、异常、幂等、兼容和迁移策略 |
| 代码实现 | 已确认详细设计、真实工作区 | 修改文件、实现说明、设计差异、待确认项 |
| 代码 Review | 改动 diff、相关源码、设计、项目规范 | 分级发现、证据、影响、修复建议、审查结论 |

## 4. 自动推进条件

只有同时满足以下条件才可进入下一阶段：

1. 本阶段必需输入齐全，事实与假设已区分。
2. 阶段产出包含必需章节，且与需求范围一致。
3. 不存在 `NEED_INPUT`、`NEED_DECISION`、`WAITING_HUMAN`。
4. 审查阶段不存在 Blocker，且人工门禁为 false。
5. 进入代码实现前，详细设计已确认；用户明确要求边设计边实现时，应将未经确认部分列为边界并在高风险处暂停。

## 5. 修改闭环

- 设计 Review：`PASS` 才能推进；`REVISE` 返回设计阶段；人工门禁触发则等待。
- 代码 Review：有 Blocker 或 Major 时不得标记通过；按发现修复后重新审查受影响文件及调用链。
- Minor/Info 可以作为遗留建议，但需明确是否接受、延期或不处理及原因。
- 修改导致接口、字段、状态、权限、事务或数据模型变化时，回查相关设计与上下游调用方。

## 6. 本工作流的执行限制

- 仅进行代码修改与静态 Review。
- 不运行测试、不执行编译/构建、不打包项目产物、不执行数据库变更、不触发 CI/CD、不部署。
- 可静态检查源码、配置、SQL、文档和调用关系；可给出建议测试场景，但不得将其描述为已执行。
- 若用户后续明确要求运行某类验证，应先确认该任务是否改变本工作流的执行边界；未获明确要求时一律不执行。

## 7. 阶段交付格式

每次阶段输出首部包含：

```text
任务标识：
项目：
模块：
阶段：
状态：
requires_human：
```

最终交付至少包含：变更文件、关键逻辑、Review 结论、未执行验证、剩余风险和下一步。
