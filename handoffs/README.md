# 统一协同交接目录（`handoffs/`）

本目录为 `ai-financial-investment-assistant` 唯一的活跃交接目录，遵循 `ai-software-workbench` 中的 `docs/网页端与客户端协同接力规范.md`。

## 目录约定
* `ACTIVE_TASK.json`：全局唯一活跃任务指针（只存路径与元信息，不复制正文）。
* `<TASK_ID>/state.json`：机器可读状态（含四仓 Commit SHA、研发模式、风险等级、冻结裁定与下一棒路由）。
* `<TASK_ID>/evidence-bundle.md`：客户端 → 网页端专用证据包（`git diff --stat` + 确定性校验日志 + 文档指针）。
* `<TASK_ID>/next-prompt.md`：下一棒一键粘贴接力卡（控制在 50 行以内）。
* `<TASK_ID>/reviews/`：各轮次独立评审记录留档。

## 旧目录收敛说明
* 原 `review-handoffs/` 与 `ai-agent/dev-skills/handoff-packs/` 已**进入只读冻结状态**，后续所有新任务与新轮次交接一律写入本目录，不再维护 `LATEST_*.md` 全文副本。
* 为确保历史记录零丢失，旧目录暂未直接删除；需要清理目录树时，在本地执行一次归档命令即可无损移入 `handoffs/_archive/`：
  ```bash
  python ../ai-software-workbench/scripts/build_handoff.py --project-root . --migrate-legacy
  ```
