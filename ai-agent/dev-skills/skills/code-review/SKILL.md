---
name: code-review
description: Perform evidence-based independent production code review of changed files and affected call chains. Reads .agents/handoff-packs/LATEST_CODE-REVIEW.md, writes findings and fix instructions to .agents/handoff-packs/LATEST_FIX.md, and outputs a relay prompt for Gemini to fix and verify.
---

# 独立代码盲审（Engine C 异构盲审 + 写入修复文件与提示词接力）

必须读取 `../../QUALITY_REVIEW.md`、`../../ENGINEERING_CONTEXT.md`、`../../DUAL_ENGINE.md`、通用硬约束及目标项目适配器；优先读取 `.agents/handoff-packs/LATEST_CODE-REVIEW.md`（及 `.agents/handoff-packs/LATEST_DESIGN.md`、`LATEST_IMPLEMENT.md`）。

以本次 `git diff` 为主线，按需追踪调用方/被调用方、契约、数据结构、配置和相邻实现。按生产级检查清单独立静态审查；**严禁替实现者辩护，严禁由审查者直接动手修改业务源码**。重点问题必须有准确路径与行号/符号、代码证据、触发场景、影响和最小修复建议。缺少证据的疑问列为待确认，不作为确定 Finding。

**门禁：** Blocker (P0) 或质量规范中的高风险事项→`WAITING_HUMAN`；Blocker (P0) / Major (P1)→`REVISE`；无 Blocker/Major→`PASS`。人工确认不能代替缺陷修复。

## 双引擎文件落盘与接力要求（强制）

1. **写入修复与验证文件**：完成审查后，必须将完整审查结论、分级 Findings、待确认风险、建议测试点及三仓文档同步检查项写入 `.agents/handoff-packs/LATEST_FIX.md`（若在本地环境也可通过 `./.agents/gen-handoff-pack.sh fix` 辅助生成）。
2. **输出给 Gemini 的收口提示词**：在对话回复末尾，输出独立的 ` ```markdown ` 代码块，指示 **Engine G (Gemini)** 直接读取 `.agents/handoff-packs/LATEST_FIX.md` 执行问题修复、回归验证与文档同步收口。

**输出（同时完整写入 `.agents/handoff-packs/LATEST_FIX.md`）：**
```text
## 任务 / 项目 / 模块
## 审查范围与依据
（列出已读取的 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 及关联调用链文件）
## 结论
PASS|REVISE|WAITING_HUMAN|NEED_INPUT
## requires_human
true|false
## Findings（按 Blocker/P0 → Major/P1 → Minor/P2 → Info/P3 排序）
[等级] 标题
位置：path:line 或类/方法
证据：
场景：
影响：
建议：
置信度：高|中|低
## 已检查维度
## 待确认风险
## 建议验证点与三仓文档同步检查项
## 已落盘修复文件
.agents/handoff-packs/LATEST_FIX.md
## 复制给 Gemini (Engine G) 的接力提示词
```markdown
【双引擎:收口】
任务标识：<task_id>
请你作为 Engine G（Gemini 唯一代码写者与交付收口官），直接读取以下文件：
1. 独立代码盲审报告与修复单：`.agents/handoff-packs/LATEST_FIX.md`

执行要求：
1. 若审查结论为 REVISE：请逐条定位并修复 `LATEST_FIX.md` 中的所有 Blocker (P0)、Major (P1) 及应修 Minor (P2) 问题（若认为某条 Finding 与本地源码事实不符，必须贴出精确路径与行号证据说明原因）。
2. 按目标子仓库 `AGENTS.md` 执行相关测试/类型检查/构建（如实记录命令、退出码与结果；未执行的必须明确标注“未执行”）。
3. 按三仓库影响矩阵检查并同步受影响仓库文档（`mcp-server-finance-data` / `ai-finance-backend` / `ai-finance-frontend` / `specs`）。
4. 将逐条修复对照表、验证证据与最终交付总结写入 `.agents/handoff-packs/LATEST_DELIVERY.md`。若本次修复涉及核心逻辑较大改动，请重新运行 `./.agents/gen-handoff-pack.sh code-review --task "<task_id>" --copy` 更新 `.agents/handoff-packs/LATEST_CODE-REVIEW.md` 并输出提示词让我（ChatGPT）复审。
```
```
