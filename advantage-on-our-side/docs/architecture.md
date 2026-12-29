# AOOS · 项目架构

[游戏设计](game-design.md) · [阶段与验收](roadmap.md)

## 依赖与生命周期

按功能组织 Godot 4.6 场景、脚本、资源和测试。以下为目标架构，路径以已落地模块为先。优先延用现有场景引用，避免仅为调整目录而迁移资源。

```text
GameSession  ── CompanyState / Contracts / Save
  └─ Operation  ── GameClock / Mission / BattleEvents
       ├─ Battlefield ── Regions / Navigation / Cover / Intel / Factions
       ├─ Deployment ── SquadManager / UnitRegistry
       ├─ 玩家或敌方指挥 → OrderManager → SquadOrder
       │                              ↓
       │                SquadBrain + Blackboard → 成员意图
       │                              ↓
       └─ 战场实体 ← 移动 / 感知 / 武器 / 伤害 / 技能 → 观察与事件
```

公司跨场景存续。行动场景组装本局依赖，管理器随场景销毁，不把战场状态注册为全局单例。成员持久 ID 对应公司档案，部署时生成 Node3D，结束时通过 MissionResult 写回一次。存档保存数据和引用 ID，不保存场景节点。静态定义逐步采用自定义 Resource，运行状态逐实例持有，避免共享资源串改血量、弹药或冷却。

| 名称 | 生命周期与含义 |
| --- | --- |
| Contract | 合同，描述雇主、简报、风险、约束和报酬 |
| Mission | 一次行动，组合目标、计时、事件和结果 |
| Objective | 单个目标，独立激活、进度、成功和失败条件 |
| SquadOrder | 玩家或 AI 交给一支小队的意图 |
| Task | 小队为完成意图安排的子任务 |
| Action | 成员执行的移动、射击、救治等动作 |

## Phase 1 模块契约

| 入口 | 责任 |
| --- | --- |
| [Operation](../battle/operation.gd) | 管理部署、运行、战术暂停和结束，校验玩家入口，驱动任务判定并清理全局时间设置 |
| [GameClock](../core/time/game_clock.gd) | 累计模拟秒，提供倍率与整点事件。暂停不推进，恢复不重置累计时间 |
| [SquadOrder](../strategy/orders/squad_order.gd) | 每单独立 ID、发令阵营、队伍索引、命令、区域、状态及原因。队伍索引仅在本场固定编制内有效 |
| [OrderManager](../strategy/orders/order_manager.gd) | 先校验再替换。跟踪当前命令，按队执行、撤销和收尾。禁止因改令全军重派 |
| [SquadManager](../strategy/deployment/squad_manager.gd) | 生成编制，维护存活列表，为指定小队分配局部落点 |
| [TaskManager](../strategy/tactics/task_manager.gd) | 暂时处理侦察、支援、采集和医疗。消耗记录归小队或区域，不能用换单重置 |
| [MissionManager](../strategy/mission_manager.gd) | 暂保留原型三种任务及整点判定，结算与暂停解耦 |
| [CommandPanel](../ui/planning/command_panel.gd) | 展示时钟、命令和结果，通过 Operation 提交意图。暂停时继续响应 |

部署和暂停可编辑命令，恢复时只执行发生变化的队伍。已结束的命令保留最终状态，非法输入不撤销原命令。取消需要释放旧路径和掩体占用。战术暂停冻结物理、弹道、动画、AI 和任务时钟，不能借暂停重新部署、刷新情报或领取物资。倍率只在一个位置换算，保持物理步长，场景退出恢复引擎参数。

## 演进边界

1. **小队与命令**。将命令生命周期和小队战术状态分开。命令支持待执行、执行中、受阻、完成、失败、取消，后续增加目标类型、交战规则、倾向、约束、优先级及队列。SquadBrain 使用有限状态机，处理移动、接近、交战、受压、重组、控制、防守和撤退。Blackboard 记录接触、队形、伤员和支援请求。小队动作不覆盖玩家授权。
2. **地图与导航**。RegionManager 管几何、拓扑及控制，Navigation 先选区域入口再求局部路径。用工业园区验证 NavigationRegion3D，逐步分离现有 CoverTactics 的车辆几何、可见图、位置预订和探身行为。门、楼梯等连接需可动态失效。
3. **成员与战斗**。TacticalUnit 逐步组合生命、移动、感知、战斗、能力与表现。地面和航空替换移动策略。复用 ContactSensor、ProjectileWeapon、Tracer、步枪兵骨骼和布娃娃。当前动画触发实际发射，需在倍率和帧率测试后逐步分离开火时刻与姿态采样。无需先引入 ECS。
4. **情报与阵营**。IntelManager 按观察方保存接触记录，HUD 与敌方规划只读各自视图。FactionManager 将阵营关系和交战授权从物理层、双色模型与 0/1 索引中分离。BattleEventLog 合并重复接敌提示，记录原因和支援请求。
5. **行动与持久层**。MissionObjective 组合条件，MissionEvent 驱动增援和交接。Company、Roster、Contracts、Save 通过部署快照和结算结果与战场交换数据。定义资源放 data，地图及专属资源放 maps，角色与专属模型和动作就近存放。保留 demos、tests、tools 作为独立验证入口。

## 模拟与测试原则

原型采用全场连续物理，镜头位置不改变判定。建议模拟秒内物理与移动 60 Hz，感知和成员决策 5～10 Hz，小队 2～5 Hz，指挥 AI 0.5～2 Hz，区域 2～4 Hz。重大事件及时处理，HUD 可降频。以上是测量起点。先做空间索引、分帧感知和表现优化，有性能数据后再考虑抽象模拟。

回归关注局部改令、暂停快照、倍率恢复、终态锁定、演示兼容。新功能优先提供可复现的固定种子场景和无界面测试。不要通过提高倍率重复乘 delta，或在 UI 刷新时隐式写入命令。
