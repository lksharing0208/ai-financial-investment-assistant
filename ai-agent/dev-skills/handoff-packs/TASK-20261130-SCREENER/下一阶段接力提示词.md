# 下一阶段接力提示词

【HYBRID / 独立设计审查】
任务：TASK-20261130-SCREENER
终端：Codex；建议选择当前终端可用的高思考强度模型（实际选项以终端为准）。
读取项目 docs/screener/README.md 及全部链接、ai-agent/dev-skills/handoff-packs/TASK-20261130-SCREENER/需求澄清与界面设计.md、ai-agent/dev-skills/handoff-packs/TASK-20261130-SCREENER/人工门禁.md，核对四仓最新 main、Finance Domain 与工作台流程。重点审查：核心主题空池阻断、五组10分与平台独立参考、按事件冻结证据、活动集完整性、基本面边界、现有主键可行性、阶段参数缺失安全阻断、服务端分页和五页签。只审查设计，不修改业务代码，不确认待决阈值，不创建表或分支，不执行CI/CD。
输出中文命名的《独立设计审查.md》，列出事实依据文件、问题级别、修订建议、待人工决定、结论（PASS/REVISE/BLOCKED）。提交审查产物后交人工冻结；通过并获授权才进入P3。保留必要英文任务/类名/接口标识和技术证据，不给文档、文件夹或界面附加发布编号。
