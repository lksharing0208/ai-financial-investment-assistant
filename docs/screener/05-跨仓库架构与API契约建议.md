# 跨仓职责与接口契约

MCP 负责核心主题、行情与质量、统一指标、评分、事件状态和研究计划；Backend 负责业务查询、账户归属、风险和交易授权；Frontend 仅通过 Backend 展示；Specs 保存当前确认规则和审查证据。

## 日终任务与持久化
发现集合=目标日十四核心主题成员去重后与基础资格交集；延续集合=全部未终结事件的上一可信状态。发现与延续分流，禁止空名单回退、固定500条截断或只靠最近回看窗口重建活动事件。重叠标的共享指标计算，事件状态逐个推进；无数据时记录暂停原因，不能静默跳过。
复用 strategy_score_daily、indicator_snapshot_daily、stock_trade_plan_daily 等现有数据结构。以 strategy_score_daily.evidence 保存候选事件标识、原突破证据引用、主题时点、阶段检查与终态原因；建议事件ID由规范化的策略、股票、突破日及规则内容指纹确定。物理主键为 (stock_code, trade_date, strategy_id, rule_version)。D01–D03 约束跨指纹的单活动事件；D02 排除同日交接。先恢复活动或当日终结事件再决定是否创建，规则切换不能按新指纹另开。D16 要求相同输入幂等、异内容不得覆盖首发证据、只暴露完整批次；原数据仍可复现。现有键本身不能保证跨规则并发唯一和整批可见，详设须给出串行化范围、重试、发布完成凭据、修订授权与恢复方案。strategy_candidate_forward 现用于历史前向验证，不强行复用为突破事件池。
日终任务和查询使用同一确认配置；参数变更、历史修订受控，不静默覆盖。查询必须只读已完成数据，不触发全市场扫描。

## 接口
复用 GET /api/v1/trend-pullback/candidates；Backend 通过现有 MCP 客户端调用 POST /api/strategy/trend-pullback/candidates。现有接口路径是代码事实，不做无故重命名。建议目标契约：
请求：as_of, theme_id, layer, industry_code, state_filter, breakout_date_from/to, evaluation_status, platform_status, fundamental_filter, keyword, metric_filters, watchlist_only, exclude_holdings, sort_by, cursor, page_size, include_archived。
返回：固定查询快照标识、交易日、截止时间、覆盖与质量、今日新增/活动/归档事件统计、items、next_cursor、has_more。单事件包含 candidate_event_id, stock_code, themes, breakout_date, breakout_score, breakout_evidence, current_state, current_day_evaluation, fundamental, plan_status, plan_id, missing, failures。字段均为目标语义，需核验源码后冻结。
完整集合先过滤排序再分页；游标绑定快照、日期、筛选和排序。未知/错误/未评估不可算作通过或拒绝；列表、详情、漏斗同源。
市场或账户资格独立于策略阶段；保留既有账户预检/人工操作接口的真实语义。当前未证实券商接入，禁止新增真实交易能力或伪装订单；另行授权后实施。价格/账户/计划改变须重验；实际交易使用真实价格尺度、Decimal和事务幂等。


正式计划依赖 D04、D12–D15；列表返回主题退出的跟踪状态与新增开仓阻断原因。游标绑定用户可访问的账户范围。服务端以同一发布快照提供筛选集合、统计和详情。
