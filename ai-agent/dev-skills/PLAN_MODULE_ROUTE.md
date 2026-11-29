# 项目模块定位与真实工程核验

模块定位能力属于通用研发基础设施，但模块名称、包路径和规范必须由项目适配器提供。

## 通用做法

1. 用户明确指定项目/模块时先记录。
2. 通过 `PROJECT_ADAPTERS.md` 选择项目适配器。
3. 使用模块地图定位候选模块。
4. 在当前工作区核验实际目录、源文件、入口和依赖。
5. 追踪上下游调用链、DTO/Entity/Mapper/SQL/配置及相邻实现。
6. 证据不足或多模块边界不清时返回 `NEED_INPUT`，不能猜路径。

## AI金融投资助手模块索引

AI金融投资助手专属模块表已集中维护于：

`project-adapters/ai-finance-investment-assistant/module-map.md`

## 详细规则

真实工程探索：[ENGINEERING_CONTEXT.md](./ENGINEERING_CONTEXT.md)  
项目适配器约定：[PROJECT_ADAPTERS.md](./PROJECT_ADAPTERS.md)  
新项目接入模板：[references/project-adapter-template.md](./references/project-adapter-template.md)
