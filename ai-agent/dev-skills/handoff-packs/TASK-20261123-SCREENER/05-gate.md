# [人工门禁与收口前置校验] HUMAN_GATE_PACK (`LATEST_GATE.md`)

## 任务标识 / 项目 / 模块
- **任务标识 (`task_id`)**：`TASK-20261123-SCREENER`
- **目标项目 (`project`)**：`ai-finance-investment-assistant`
- **目标模块 (`module`)**：`ai-finance-frontend,ai-finance-backend`

## 状态
`WAITING_HUMAN`

## requires_human
`true`

## 暂停阶段与原因
- **暂停阶段**：`Stage 5/6 双引擎:收口 (fix -> delivery)`
- **触发原因**：
  1. 已按指令补齐同任务的详细设计文档 `.agents/handoff-packs/LATEST_DESIGN.md` 与五段式实现任务卡 `.agents/handoff-packs/LATEST_IMPLEMENT.md`（及任务归档目录 `.agents/handoff-packs/TASK-20261123-SCREENER/` 下的 `02-design.md`、`03-implement.md`）。
  2. 检查工作区 `.agents/handoff-packs/` 目录，当前尚未检测到 Engine C 产出的 `.agents/handoff-packs/LATEST_FIX.md` 文件（你在提示词中提到的「同名附件 `LATEST_FIX.md` / `LATEST_GATE.md`」尚未写入本地磁盘或粘贴到对话中）。
  3. 按你的指令要求：「当前状态为 `WAITING_HUMAN`。收到人工【确认】后，按修复单逐项修复和验证，同步 Front、Backend、MCP 与 specs 契约，写入 `LATEST_DELIVERY.md`，更新含完整修复 diff 的 `LATEST_CODE-REVIEW.md` 并交 Engine C 复审。」

## 已确认事实
1. **同任务设计与任务卡已补齐落盘**：
   - `.agents/handoff-packs/LATEST_DESIGN.md`（归档：`.agents/handoff-packs/TASK-20261123-SCREENER/02-design.md`）
   - `.agents/handoff-packs/LATEST_IMPLEMENT.md`（归档：`.agents/handoff-packs/TASK-20261123-SCREENER/03-implement.md`）
2. **当前代码与盲审包基线**：
   - `.agents/handoff-packs/LATEST_CODE-REVIEW.md`（归档：`.agents/handoff-packs/TASK-20261123-SCREENER/04-code-review.md`）已包含多仓真实 `git diff`。
   - 前端 `npm run build`（`vue-tsc --noEmit` + `vite build`）已通过（退出码 `0`）。

## 待确认问题
1. **请提供或落盘 `LATEST_FIX.md` 并发送【确认】指令**：
   - 方式 A：请你将 Engine C (ChatGPT) 生成的 `LATEST_FIX.md` 附件放到 `/Users/xiaozhe/lksharing/ai-assistant/.agents/handoff-packs/LATEST_FIX.md`（或直接把 `LATEST_FIX.md` 的内容粘贴到聊天窗口），并回复 `【确认】`。
   - 方式 B：如果 Engine C 审查结论为无需额外代码修改（或你希望直接基于当前已补齐的设计/任务卡与实现执行四仓测试验证、契约文档同步并产出 `LATEST_DELIVERY.md` 与更新版 `LATEST_CODE-REVIEW.md`），请在 `【确认】` 中选择方案 B。

## 选项与影响
- **选项 A（按外部 `LATEST_FIX.md` 修复单逐项修复并收口）**：你将 `LATEST_FIX.md` 放入 `.agents/handoff-packs/` 或粘贴至对话后回复 `【确认】`，Engine G 立即读取 `LATEST_FIX.md` 逐项修复 P0-P2 问题、执行验证、同步四仓契约文档、写入 `LATEST_DELIVERY.md` 并刷新 `LATEST_CODE-REVIEW.md`。
- **选项 B（直接按当前已补齐的设计与实现执行验证、四仓文档同步并收口）**：若无外部待修 P0/P1 Finding，Engine G 立即执行 Backend/MCP/Front 验证与四仓文档契约同步，写入 `LATEST_DELIVERY.md` 并刷新 `LATEST_CODE-REVIEW.md` 交 Engine C 复审。

## 推荐方案
- 若已有 Engine C 的盲审附件，推荐**选项 A**（放入 `.agents/handoff-packs/LATEST_FIX.md` 或直接粘贴内容并回复 `【确认】`）；若希望直接完成收口与四仓契约同步，推荐**选项 B**。

## 已落盘门禁文件
- `.agents/handoff-packs/LATEST_GATE.md`
- `.agents/handoff-packs/LATEST_DESIGN.md`
- `.agents/handoff-packs/LATEST_IMPLEMENT.md`

## 人工决策后复制给模型的恢复提示词
```markdown
【确认】
任务标识：TASK-20261123-SCREENER
请直接读取 `.agents/handoff-packs/LATEST_GATE.md`、`.agents/handoff-packs/LATEST_FIX.md`（如已放入）及 `.agents/handoff-packs/LATEST_DESIGN.md`、`.agents/handoff-packs/LATEST_IMPLEMENT.md`：
- 问题编号：1
- 人工决策：<请填写：选项 A（已放入/粘贴 LATEST_FIX.md，按修复单逐项修复收口） 或 选项 B（直接按当前实现执行验证、同步四仓契约并产出 LATEST_DELIVERY.md 与 LATEST_CODE-REVIEW.md）>
请将该决策更新至任务状态，从暂停阶段继续执行【双引擎:收口】，完成后写入 `.agents/handoff-packs/LATEST_DELIVERY.md`、更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出给 Engine C 的复审提示词。
```
