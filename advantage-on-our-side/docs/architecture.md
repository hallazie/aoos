# AOOS · 项目架构

[游戏设计](game_design.md) · [阶段与验收](roadmap.md)

## 从 PJ90T 到 AOOS

沿用 PJ90T 的游戏根节点、运行时管理器、独立输入和 UI 场景。AOOS 的地图可以独立启动，所以将 Runtime、InputHandler、UI 和相机放进[行动基场景](../prefabs/system/operation.tscn)。每张地图继承同一棵节点树，关卡脚本无需查找 `/root/Game`。

```text
game.tscn · Game
└─ Scene
   └─ Operation · 工业园区或五区行动
      ├─ Runtime       组装战场、编制、命令、任务与敌方决策
      ├─ InputHandler  接收暂停、倍率和门控快捷键
      ├─ UI            展示行动状态，保存选中小队和命令草稿
      ├─ BattleCamera  管理视角与相机输入
      └─ Arena         地面、障碍、导航、单位和弹道
```

- [GameManager](../scripts/system/game_manager.gd) 从 `initial_operation` 加载首张地图。F5 重新部署时通过 `redeploy_requested` 延迟替换 Scene 中的行动，先释放旧局、恢复引擎参数，再创建新局。F6 直接重载当前地图。见[主入口测试](../tests/game_test.gd)。
- [Operation](../battle/operation.gd) 持有 GameClock，并向输入和 UI 提供 `primary`、`select_mission`、`issue`、`cancel`、`set_speed` 和 `toggle_gate`。UI 订阅本局的 `state_changed` 和 `gate_blocked`，无需全局 EventBus。选中小队与未提交的草稿留在 UI 内。
- [RuntimeManager](../scripts/system/runtime_manager.gd) 在部署时实例化布局，绑定地形、区域和小队，再初始化命令。只有行动运行时才由 Operation 调用 `step`。管理器之间显式传递依赖，纯逻辑沿用 RefCounted。每局使用独立的单位列表、情报、物资、命令历史和导航数据。
- [OperationConfig](../scripts/resources/operation_config.gd) 和 [SquadProfile](../scripts/resources/squad_profile.gd) 是检查器可编辑的静态配置。运行时仅读取。药包、伤亡、冷却和命令状态随实例销毁。
- `scripts/characters` 放单位继承树及感知、路径组件，`scripts/weapons` 放武器行为，`scripts/combat` 与 `scripts/environment` 供行动及演示共用。可实例化对象与配套网格位于 `prefabs`，界面场景位于 `ui`。策略规则位于 `strategy`，时钟位于 `core/time`，地图专属内容位于 `maps`。

公司、合同、存档与 MissionResult 写回仍属于后续规划。将来可由 Game 持有跨局数据，只保存数据和引用 ID。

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
| [CommandPanel](../scripts/ui/command_panel.gd) | 展示时钟、命令和结果，通过 Operation 提交意图。暂停时继续响应 |

部署和暂停可编辑命令，恢复时只执行发生变化的队伍。已结束的命令保留最终状态，非法输入不撤销原命令。取消需要释放旧路径和掩体占用。战术暂停冻结物理、弹道、动画、AI 和任务时钟，不能借暂停重新部署、刷新情报或领取物资。倍率只在一个位置换算，保持物理步长，场景退出恢复引擎参数。

## Phase 2 小队决策契约

同一个 SquadBrain 服务双方，按行动的约 0.25 模拟秒脉冲更新。先刷新区域、支援覆盖和治疗，再处理阵亡、决策与到达判定。暂停期间不推进战术计时。命令状态和战术状态独立，等待期间原单仍在执行。决策不向 OrderManager 反向提交命令。

| 模块 | 输入与输出 |
| --- | --- |
| [Formation](../strategy/squads/formation.gd) | 以接近方向为轴，每排至多三人，侧翼稍后。驻守加宽、集结收紧、航空加大间隔。检查整组落点在区内、地面路径可达且不占其他队目标，再统一派发 |
| [Firefight](../strategy/squads/firefight.gd) | 使用小队共享目视记录和个人射界比较火力，分配有效掩位、原地侧移或侧翼路点。Overwatch 负责在交替推进和交火分工之间切换 |
| [SquadBlackboard](../strategy/squads/squad_blackboard.gd) | 汇总存活者的实际目视记录、伤员、队形半径和支援状态。可见目标按距离、伤势和观察人数评分，已分配火力足够时优先其他目标。射击仍由成员验证个人视线与射程 |
| [SquadBrain](../strategy/squads/squad_brain.gd) | 根据命令、倾向和快照选择推进、等待、交战、重组、争夺、守备或撤退。输出原因、请求和成员意图 |
| [SquadCaptain](../strategy/squads/squad_captain.gd) | 由各队的 Overwatch 持有。基于共享敌情、在任队长位置和地形规划横向间距，按障碍物分配掩位。近距离接敌先展开，再按任务轮换。交替推进每次换组刷新落点 |
| [MemberIntent](../strategy/squads/member_intent.gd) | 传递职责、优先目标、掩体许可及临时汇合点。单兵继续负责绕障与开火。只在必要时清路径或释放掩体，临时目标不覆盖最终落点 |

### 行为边界

- 保留原枚举 ASSAULT 作为界面「夺取」。倾向是 SquadOrder.stance，默认标准。替换倾向视为新命令。撤退抢占，清除旧目标、挂起开火、共享接触和掩体。取消、全灭、完成时清理意图。
- 地面非转移任务中，最远成员距中心超过 5 米且没有近敌时收拢。距中心不足 2.5 米或达到 6 秒则恢复推进，5 秒内避免重复触发。接敌可中断收拢。显式集结会在新地区完成并待命。
- 接敌后谨慎最多等待 4 秒，标准在近敌占优或成员重伤时最多等待 2 秒。支援覆盖可提前解除。能射击的地面成员每 1.75 秒轮换一人掩护，同伴继续前进。激进跳过等待和轮换。重伤阈值为生命不高于一半，医疗请求持续到脱离重伤状态或原命令终止。
- 支援按玩家选定地区匹配请求，医疗优先重伤，普通支援处理火力请求。优先在发令时的请求点附近编队，无法成队则回退区域中心。未实现动态跨区追随、全阵营迷雾或压制弹道模型。
- 固定种子验证见 [小队协作测试](../tests/squad_brain_test.gd) 与 [实时指挥测试](../tests/operation_test.gd)。战术参数是原型初值，后续根据实际地图尺度和试玩调优。

## Phase 3 战场与单位契约

### 新建战场

参考 [工业园区场景](../maps/industrial_park/industrial_park.tscn) 和 [布局](../maps/industrial_park/layout.gd)。继承行动基场景，提供 Arena、地面碰撞、Arena/Battlefield、Arena/Cover 和按需加入的 Arena/Navigation。Battlefield 暴露局部 XZ 的 bounds、inside、constrain。为地图单独保存[行动配置](../data/operations/industrial_park.tres)，将其赋给根节点 config。配置的 layout 指向布局脚本。双方各自的 DEPLOYMENT 按 profiles 顺序提供集结点，每侧点数必须等于各组 groups 之和。

- 布局实现 NAMES、CENTERS、polygons、LINKS、OBJECTIVE、HOME、RECON 和 SUPPLY。连接定义为两个区域 ID、通道 X、Z 和可选门 ID。地面移动先由 RegionManager.region_path 检查连通性，具体通行点由实际几何和最短路径确定。链接元数据与物理墙体必须配套维护。区域控制按有效地面单位独占累计，初始部署直接归属，空置、争夺或换方重置。
- [通用障碍](../scripts/environment/obstacle.gd) 采用地面原点、局部尺寸和类型。墙、护栏、货柜、设备、门共用碰撞层 1 和 20。footprint 返回含 0.36 米余量的半尺寸，cover_points 提供原点、探身点、朝向和高低类型。CoverTactics 校验有效性、预订、释放和执行姿态，旧车辆由适配逻辑保留。区域轮廓仅绘制，不参与碰撞。
- [地面导航](../scripts/environment/ground_navigation.gd) 在单层轴对齐地图上按障碍外沿切分可走矩形，生成 NavigationRegion3D。独立导航地图隔离合并精度。路径需验证末端与每段通行性，拒绝孤岛部分路径。旋转障碍、未同步网格或暂停改令使用基于同一占地数据的 AStar3D 拐角可见图。建议直接编辑 size，保持节点单位缩放。
- set_gate 同步连接、门碰撞和可见性，重建掩体与导航并递增版本。[PathFollower](../scripts/characters/components/path_follower.gd) 在版本变化后重算路径。全部入口关闭时保留原单为 BLOCKED，重开后用同一命令 ID 重派。撤销和替换仍可用。动态门针对测试规模，切换会释放全图掩体预订，成员随后重新评估。
- 当前范围限于单层地面加固定高度飞行。未做任意地形烘焙、多层连接、不同机体通行宽度及复杂空中避障。

### 新增战斗单位

1. [TacticalUnit](../scripts/characters/tactical_unit.gd) 处理伤害、感知、命令和开火时序。基类创建受击 Area3D，派生类调用 super() 并绑定形状。感知、路径跟随和武器分别由 sensor、movement 和 weapon 承担。
2. 同骨架人员继承 [InfantryUnit](../scripts/characters/infantry/infantry_unit.gd)，先绑定 mounted_weapon、muzzle，再调用 super()。可覆盖 muzzle_pose。步枪兵仅负责场景绑定，共用骨骼命中、动作、[掩体姿态](../scripts/characters/infantry/cover_pose.gd) 和布娃娃。当前骨骼命名、动画和丢枪碰撞仍按现有步枪兵比例。
3. 无骨骼单位继承 [MachineUnit](../scripts/characters/machines/machine_unit.gd)。在 super() 前配置 body_size、aim_height、eye_height、barrel_length、elevation 和 can_capture。地面机械走地面路径，飞行单位设置正高度，机体网格与命中区上移，根节点保持地面投影。医疗只处理 organic 单位，机械默认不会使用步兵掩体。直升机为已接入示例。
4. 在 SquadProfile 指定 unit_scene，需要区分阵营外观时再填 enemy_scene，飞行编队同步设置 air。当前以同类编组为主。[基类测试](../tests/unit_bases_test.gd) 使用无模型的机械狗与无人机参数验证移动、射击、受击及占领限制。

## 演进边界

1. **小队与命令**。将命令生命周期和小队战术状态分开。命令支持待执行、执行中、受阻、完成、失败、取消，后续增加目标类型、交战规则、倾向、约束、优先级及队列。SquadBrain 使用有限状态机，处理移动、接近、交战、受压、重组、控制、防守和撤退。Blackboard 记录接触、队形、伤员和支援请求。小队动作不覆盖玩家授权。
2. **地图与导航**。RegionManager 管几何、拓扑及控制，Navigation 先选区域入口再求局部路径。工业园区已验证 NavigationRegion3D，后续再细化车辆适配和不同通行半径。门、楼梯等连接需可动态失效。
3. **成员与战斗**。TacticalUnit 逐步组合生命、移动、感知、战斗、能力与表现。地面和航空替换移动策略。复用 ContactSensor、ProjectileWeapon、Tracer、步枪兵骨骼和布娃娃。当前动画触发实际发射，需在倍率和帧率测试后逐步分离开火时刻与姿态采样。无需先引入 ECS。
4. **情报与阵营**。IntelManager 按观察方保存接触记录，HUD 与敌方规划只读各自视图。FactionManager 将阵营关系和交战授权从物理层、双色模型与 0/1 索引中分离。BattleEventLog 合并重复接敌提示，记录原因和支援请求。
5. **行动与持久层**。MissionObjective 组合条件，MissionEvent 驱动增援和交接。Company、Roster、Contracts、Save 通过部署快照和结算结果与战场交换数据。定义资源放 data，地图及专属资源放 maps，角色与专属模型和动作就近存放。保留 demos、tests、tools 作为独立验证入口。

## 模拟与测试原则

原型采用全场连续物理，镜头位置不改变判定。建议模拟秒内物理与移动 60 Hz，感知和成员决策 5～10 Hz，小队 2～5 Hz，指挥 AI 0.5～2 Hz，区域 2～4 Hz。重大事件及时处理，HUD 可降频。以上是测量起点。先做空间索引、分帧感知和表现优化，有性能数据后再考虑抽象模拟。

回归关注局部改令、暂停快照、倍率恢复、终态锁定、演示兼容。新功能优先提供可复现的固定种子场景和无界面测试。不要通过提高倍率重复乘 delta，或在 UI 刷新时隐式写入命令。
