# TASK-20261128-SCREENER-MAIN
GPT 开发，Gemini 独立审查。worktree 根为 /private/tmp/screener-release.YbHAep。
三仓最新远端 main 分别为 Front ee5c3d8、Backend 7b84c68、MCP 4e33b41。本地各领先三个选股提交。将相关提交与后续选股修订在独立 worktree 整合。按源码依赖剔除行情供应商切换、同步可靠性任务、独立审计迁移及部署改动。
## 契约与实施任务
1. 候选页和仪表盘经 backendApi，生产 /app-api 由业务后端处理。修正前端指定日期 as_of 与候选 GET 路由 date 不一致；核对成功、空池、超时、日期切换与详情自选及预检，防止较早请求覆盖当前日期。
2. 后端保持已发布 date 查询参数，校验账户所有权。内部客户端向 POST /api/strategy/trend-pullback/candidates 提交 date、candidate_limit、服务端账户规则；失败返回错误，禁止伪装空池。
3. MCP 使用历史时点有效数据、已确认 V2 参数与配置、证据与质量字段，贯通缓存/动态扫描；以 20261126-baseline/参数基线.md 为依据。
4. 自选与预检继续调用后端，操作使用选中候选的信号日；不对真实账户执行交易。核查浏览器网络与编译产物。
5. 执行三仓相关测试、构建及本地联调；记录阻碍与未验证项。以远端 main 对最终工作树的差异供 Gemini 复审；仅推送已通过复审的内容，并回读远端 SHA。
