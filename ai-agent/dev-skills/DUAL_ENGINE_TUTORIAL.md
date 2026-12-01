# 双引擎接力使用教程

## 1. 新任务

1. 在编排仓库生成唯一 task_id。
2. 记录需求、范围、授权动作、项目 Adapter 和各仓库 main 完整 SHA。
3. 生成 handoffs/<TASK_ID>/state.json、evidence-bundle.md、diff.patch、next-prompt.md。
4. ACTIVE_TASK.json 只指向当前任务。

## 2. 网页端交给桌面端

网页端完成需求澄清或设计后，把权威文档写入项目 Specs/artifacts，冻结用户裁定，更新 state.next_hop。桌面端读取后先核验当前 HEAD 与基线，再领取 writer_lease 并执行授权动作。

## 3. 桌面端交给网页端

桌面端完成代码后，记录所有仓库的完整 SHA、工作区状态、staged/unstaged/untracked 文件和真实 Diff。执行获授权的测试并记录命令、环境、退出码；未执行项标记 not_run。网页端只审查证据包指向的确切 Commit/Diff。

## 4. 冲突与恢复

若当前 HEAD 与 state 不一致、Diff 不完整、任务 ID 不匹配、文件范围重叠或模型身份无法核验，暂停并重新勘探。不得依赖聊天历史或 LATEST 快照猜测状态。

## 5. 生成器

在本地工作区设置 AI_SOFTWARE_WORKBENCH_ROOT，指向 ai-software-workbench 仓库根目录。然后执行：

~~~bash
bash ./.agents/gen-handoff-pack.sh --task-id TASK-YYYYMMDD-TOPIC --title "任务标题" --stage exploration
~~~

生成器只采集 Git 状态和 Diff，不执行测试、CI/CD、数据库或生产操作。完整参数见工作台 scripts/build_handoff.py --help。