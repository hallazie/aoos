# Advantage on Our Side

Godot 4.6。按 F5 从 [game.tscn](game.tscn) 进入 [工业园区](maps/industrial_park/industrial_park.tscn)，开局停在部署阶段。五区综合测试仍可打开 [operation.tscn](battle/operation.tscn) 按 F6。原交战演示保留在 `demos/frontline.tscn`，可用 F6 单独运行。

开发依据见 [游戏设计](docs/game_design.md)、[架构边界](docs/architecture.md) 和 [分阶段计划与验收](docs/roadmap.md)。当前实现到 Phase 3。

## 文件命名

工程内的文件和目录统一使用小写 `snake_case`，例如 `scripts/system/game_manager.gd` 和 `maps/industrial_park/`。资源路径的大小写必须与磁盘一致。保留 `README.md`、`AGENTS.md` 和工具要求的特殊文件名。场景节点与 GDScript 类型继续使用 `PascalCase`。

## 仓储区清剿测试

打开 [demos/sweep.tscn](demos/sweep.tscn) 按 F6。场景只有一个 Sweep 根节点，运行时组装 54 × 46 米的仓储区。建筑和帐篷作为障碍，战斗在街巷和空地进行。按空格或点击“开始行动”，我方 5 名 SWAT 和 1 名医疗兵（每人 200 HP）从西南角自动搜索，敌方 24 名 SWAT（每人 50 HP）中，12 人分散驻守，4 人各自巡逻，另 8 人分成四支双人巡逻队。巡逻队接敌时协同交战，脱离接触后先搜索最后发现的位置，再恢复巡逻。小队按视线发现敌人，接敌后追击，失去接触后检查最后发现位置并恢复搜索。敌方全灭后显示“清剿完成”，幸存队员继续搜索。我方全灭时停止模拟并结算。

医疗兵穿绿色制服，背有白十字急救包，开局携带 5 包。脱离接触后，或交战时伤员已在掩体后隐蔽，医疗兵会优先救治生命比例最低的队员，也能自救。双方最近 1.5 秒内都未受伤才能救护。救护期间小队原地警戒，医疗兵靠近后包扎 3 秒，消耗 1 包并回满生命。受击或失去安全条件时中断，不扣包。任一队员可发现 8 米内可直达的急救包，进入 2.5 米内自动拾取，每个补充 1 包。左上角显示库存与救护进度。

清剿时，全队共享最近 30 秒模拟时间内的搜索记录。队员沿途 8 米内可直达的搜索点计入本轮覆盖范围，隔墙的点仍需搜索。选择下一站时，小队优先走重复路段少的路线，旧记录的影响逐渐减弱。追击敌人、检查最后发现位置或通过必经通道时仍可折返。

黄色折角标记我方队长，血条左边的黄色短条标记掩护组。剩余血量比例最高的存活成员领队，比例相同按部署顺序决定。受伤或治疗后自动调整站位，血量比例较低的队员靠后跟随，交替推进时留在后方掩护。穿过狭窄通道时队形收拢，落后超过 6 米时队长会等候。

编队 SWAT 的基础观察距离为射程的两倍（默认 20 米，射程 10 米），再叠加编制和侦察倍率。[小队控制器](strategy/squads/squad_captain.gd) 从成员已发现、且位于队长观察范围内的敌人中选择主要威胁。换组时以当前队长为中心，在 8 米内规划落点。队员按原有左右顺序展开，尽量拉开 2.1 米并错开前后排枪线。同一小队每件掩体只预订一个掩位。通过狭窄转角时允许暂时缩短间距。

进入射程前，掩护组优先在 4 米内找掩体，推进组优先选择 7 米内更靠近敌人的空闲掩位。缺少合适掩位时沿可走路线最多推进 4 米。推进组和掩护组的每名成员每次接到新落点时，都会随机获得 2–3 秒的落位时间。提前到位就转为掩护，超时则取消本次移动、释放预订掩位并原地掩护。所有人到位或超时后立即换组。交替推进期间，已到位的掩护组会朝已知威胁预瞄，高掩体旁向外侧探身，矮掩体后保持右膝着地并抬起上身。只有个人射程和射界允许时才会开火。清剿过程中失去接触后前往最后发现位置，再恢复搜索。

空格暂停或继续，数字键 1、2、4 调整速度。滚轮缩放，中键旋转，右键平移，Home 恢复全景。清剿完成后仍可暂停、调速或点击“重新部署”重开，失败后也可重新部署。此场景不改变 F5 入口。

## 工业园区测试

72 × 42 米单层地图，双方各 11 人。我方两支四人突击队和一支三人侦察队分组集结在西入口，成员随机散开并播放待机动作。敌方两支守卫队分别驻扎在装配间和装卸区，巡逻队驻扎在设备区。仓库和控制室共墙无门。控制室可经中庭正门 G 或装配间侧门 H 到达。墙、货柜和关闭的门阻挡地面通行、视线和射击，逻辑区域边界不阻断射击。

1. 选择突击队，向控制室下达「前往」。点击顶部 G 或按 G 关闭正门，此时应经装配间绕行。
2. 在小队进入前按 H 关闭侧门，两门都关闭后观察卡片「通路受阻」。重开任一门，受阻命令自动重试。门内有人时拒绝关门。门控是测试工具，暂停时也可以操作。
3. 区域开始时按出生位置初始化归属。随后有占领能力的地面单位独占满 3 个模拟秒后取得控制，地图显示进度。双方同在或全部离开时清空进度。任务胜负仍按原型整点规则判定。

使用 `godot --rendering-method gl_compatibility --script tools/preview_park.gd` 可重新生成 `.godot/industrial_park.png`。

## 小队作战

按 Esc 打开暂停菜单，战场、指挥界面和相机暂停操作。再次按 Esc 或点击“继续”返回原阶段，点击“退出”关闭游戏。

1. 部署时从左上角选择任务。园区默认三小时内夺取控制室。鼠标悬停可查看条件，行动开始后锁定任务类型。
2. 选择下方小队，金色圆环标出成员。选好命令、地区和行动倾向后点“下令”，也可选好命令直接点击地图地区名。◆ 表示当前命令目标。下拉框的草稿在切换小队时放弃。
3. 点击“开始行动”或按空格。行动中可随时改令，空格切换暂停与继续，数字 1、2、4 或顶部菜单切换倍率。滚轮缩放，中键旋转，右键平移，Home 复位。
4. 暂停时战斗冻结，仍可下令、撤销和移动相机。恢复时只提交改动小队的最后指令。原命令被替换后不会自动恢复。“撤销”停止小队移动及自主交战，可重新下令。重复提交相同的有效命令不重置成员动作。
5. 整点自动检查任务，没有强制战报。任务结束后显示总减员与物资，点击“重新部署”开始新局。

默认 1× 下每游戏小时对应 60 秒模拟时间，可在 Operation 根节点修改 `seconds_per_hour`。倍率同时影响移动、射击、冷却和任务时钟。五区综合测试每方 5 支三人突击队、侦察队、医疗队和炊事班各 2 人，以及 2 个双机编组。没有自动增援。

**胜负规则** 只有地面单位参与占领。双方同时在场为争夺，无地面单位则中立。夺取要求在任一整点控制目标地区，守住要求连续三个整点控制己方起始区。全歼要求在时限内消灭全部敌人，包括直升机。己方全灭立即失败，双方同时全灭为平局。

| 命令 | 当前效果 |
| --- | --- |
| 前往 | 直达指定区域内分配的位置，途中允许开火。全部幸存者到位后完成，原地待命 |
| 撤退 | 取消旧目标，停止主动接敌，移至指定地区的落点后待命。当前按普通路径绕障，尚无自动避敌选路 |
| 夺取 | 推进到区域内的编队位置，接敌后协调掩护，抵达后保持警戒 |
| 集结 | 在指定地区紧密集合，全部幸存者到位后原地待命。途中可自卫 |
| 驻守 | 分散到目标区域，遇敌可寻找掩体、探身射击 |
| 侦察 | 扩大视野，进入区域后更新敌人数，离开后保留最后一次报告，可能过时 |
| 采集 | 地面小队抵达并独占后每小时采一次，炊事班采两份，其他小队一份。每区初始四份，耗尽后结束采集 |
| 支援 | 抵达后提高六米内其他友队成员的射速。医疗队另有三个医疗包，每次恢复 35 生命，冷却三秒，用尽后自动消耗物资 |

侦察目前提供区域统计，未实现战争迷雾。直升机使用简模、固定高度和直线路径。不同地面兵种共用步枪兵模型。跨队火力支援仍用射速加成模拟。

### 如何观察小队决策

- 选中小队后，右下方依次显示命令和倾向、战术状态和原因、接触数与伤员数、幸存成员的当前职责。接触数取本队实时观察的并集，与地区侦察统计分开。
- 「谨慎」近距离接敌时最多先掩护 4 秒。「标准」在近敌多于存活成员或出现重伤时最多先掩护 2 秒。两者均可轮换掩护与推进。「激进」跳过求援等待。SWAT 在夺取、侦察途中发现射程外的敌人时会分组交替推进。「前往」只对目的地途中的威胁交替接近，进入射程后继续前往指定位置。前往、撤退、集结按各自移动规则执行。
- 卡片出现「！」时选中查看求援地区和原因。选择另一队，向该地区下达「支援」。接单时优先靠近当地请求位置。火力支援到达可解除等待，重伤需要医疗队处理。支援队不会擅自跨区跟随。
- 行进中的地面小队过度分散时会短暂收拢，随后继续原命令。手动「集结」会替换原命令。「撤退」在执行时立即释放掩体和目标，优先脱离。

## 单兵演示

SWAT 单兵演示可打开 demos/rifleman_demo.tscn 并按 F6 运行。单兵自动演示每 10 秒循环一次，先低持枪待机 2 秒，再抵肩小跑两圈。第一圈朝移动方向瞄准，第二圈独立转向射击。

按 Tab 切换手动与自动，WASD 移动，鼠标指向地面决定朝向，按住左键连续开火，空格单发，滚轮缩放。步枪默认每 0.1 秒一发，连射每发增加 0.65° 散布半角，最多额外增加 6°。停火 0.12 秒后每秒恢复 10°。

SWAT 自动交战时每轮连射 5 发，随后停火 1.5 秒。交火时按以下规则选择位置。

- 优先在 6 米内找可直达、退回时能挡弹、探身后能打到已知敌人的掩位。间歇期间进入或退回掩体。
- 无可用掩位时，比较双方有射界且在射程内的火力，按每名射手的单发伤害和射速估算。占优时以交火位置为中心，连射和间歇都不时左右侧移，每侧最多约 0.6 米。持平或劣势时间歇趴下，有移动目标时以正常速度的 35% 匍匐。趴下和起身期间禁止射击，恢复到半蹲后才能继续开火。
- 小队已有成员能开火时，无法直接射击且找不到射击掩位的队员会尝试从左右两侧包抄。只选择路径可达、射程和射界合适的位置。原命令的目的地保持不变。

## 双方交战测试

打开 demos/frontline.tscn，在 3D 编辑器中切到俯视图，直接编辑场景树。保存后按 F6 测试。默认沿 X 轴交战，所有布局按水平 XZ 平面计算，移动节点时保持原有 Y 高度、单位缩放和节点名称。

| 场景节点 | 编辑方式 |
| --- | --- |
| SpawnA、SpawnB | 在 XZ 平面分别拖动。各自的 Width 以米为单位控制出生线全长，绕 Y 轴旋转可改变出生线角度。两端短线表示实际范围。 |
| Battlefield | Field Size 的 X 和 Y 分别设置世界 X 与 Z 方向的场地尺寸。可沿 XZ 平移场地，地面高度保留 Y = -0.24，别旋转地面。 |
| Cover 下的汽车 | 直接移动、绕 Y 轴旋转、Ctrl+D 复制或删除。也可将 prefabs/vehicles/hatchback/hatchback.tscn 实例化为 Cover 的直接子节点。 |
| Frontline | 调整增援间隔、在场上限和战斗参数。步枪兵视野随自身射程变化。 |

两条出生线的中心决定进攻轴，两点的垂直平分线是双方中线。编辑器实时显示网格、出生范围和中线。出生线应完整放在己方场内，避免与车重叠。运行时无效出生位置会重新采样，找不到可用位置就跳过这次增援。战场使用透视相机，启动时自动框选全场。滚轮向上拉近、向下拉远，俯角随距离在 7.5° 和 64° 之间平滑变化。按住鼠标中键左右拖拽，围绕当前观察点水平旋转。按住鼠标右键拖拽，沿当前画面方向平移。按 Home 恢复初始方向和全景。可在 BattleCamera 节点调整机位距离、俯角、滚轮步长、拖拽速度和旋转灵敏度（Orbit Sensitivity）。顶部显示双方目标生命值、各方存活人数、累计阵亡和对战时间。

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| spawn_interval | 0.2 | 双方各自每次补充一人的间隔秒数 |
| team_limit | 10 | 每方最多 10 名存活士兵，阵亡后才补充，尸体不计入 |
| move_speed | 2.15 | 米每秒 |
| shot_interval | 0.1 | 步枪基础射击间隔（秒） |
| bullet_speed | 38 | 弹速，米每秒 |

### 攻击目标

SpawnA/Cube 和 SpawnB/Cube 随出生线移动，默认各有 510 点生命值，在检查器中修改 Max Health。双方均可越过中线。先摧毁敌方目标的一方获胜，停止增援和射击，按 R 重新开始。

步枪兵使用 `attack_target(target)` 下达指令，`attack_target(null)` 撤销。目标需提供 team、dead、get_aim_point()（返回世界坐标）和 take_damage，按阵营使用物理层 17 或 18 的 Area3D 子节点接收子弹。士兵和方块实现相同接口。未下达指令时仍可使用 set_motion 手动控制。

Frontline 通过 configure_battle 提供单位列表和地形。步枪兵在目标进入射程（attack_range 默认 10 米）且射界畅通时停步射击。步枪兵的视野半径 `sight_range` 自动等于 `attack_range × 1.5`，默认 15 米。发现敌方士兵时，在 6 米内寻找可到达、能遮挡来弹的空闲位置，优先选择探出后能开火的位置。敌人尚在射程外时也可先进入掩体。未找到合适掩体时继续推进，可边走边射。

到位后每次随机确定 8–10 秒的最低驻守时间，移动到掩体的时间不计入。探身、开火和缩回均计入驻守时间。超过最低时长后，只有掩体位置和探出位置都未发现视野内的敌方士兵，才释放位置并恢复原进攻命令。敌方基地不计为驻守威胁。在长距离战场上，每三人有一名尝试侧翼路线。

## 汽车与掩体

- prefabs/vehicles/hatchback/hatchback.tscn 为独立的红色两厢车，车头朝本地 +Z。Body 为车身，FrontLeft、FrontRight、RearLeft、RearRight 可独立旋转。Engine 与 Cabin 分别是 0.93 和 1.544 米高的静态碰撞体，使用物理层 1 和 20。命中后车身绕悬挂支点晃动，车轮与判定体保持固定。
- scripts/combat/cover_tactics.gd 按汽车位置和朝向在两侧计算可预订位置。车头后方右膝跪地、左脚前撑、上身平视，再起身射击，车厢后方横移至车尾并侧倾开火。每轮探身前等待 0.53 至 1.05 秒，射击窗口持续 0.87 至 1.28 秒。阵亡后释放位置。采用汽车拐角可见图寻路，多辆汽车之间应预留通道。普通装饰模型不会自动提供掩体。
- Rifleman 的 spread_degrees 默认为 2.2 度，代表弹道散布半角，设为 0 可关闭。fired 仍输出枪口姿态，实际弹道在此基础上随机偏转。

步枪兵默认 100 生命，单发 34 伤害。take_damage(amount) 触发 damaged，归零后切换为物理布娃娃并触发 died。尸体和掉落的枪在场景内持续保留。物理层 17、18 分别用于 A、B 受击区域，子弹检测敌方和车辆。曳光段显示过去 0.055 秒内的飞行路径，弹头每物理帧扫过整段路径，命中或到达射程后（自主攻击按 attack_range，手动演示为 60 米）尾迹收缩。若外部接管弹道，可关闭 spawn_projectiles 并监听 fired。

## 受击与物理死亡

在交战场景中按住 Shift 并用鼠标左键点击地面，可在点击位置测试半径 4 米的爆炸。测试会伤及双方，也能掀起已经倒地的士兵。此操作仅用于调试。

- `take_damage(amount, point, impulse, part)` 接受世界坐标、世界冲量和骨骼名称。子弹从射线命中的形状读取部位。致命一击从当前动画姿势切换为 11 个刚体和 10 个关节，带入移动速度，手部跟随前臂，枪械独立落地。
- `apply_explosion(center, radius, impulse, power)` 使用世界坐标、半径、中心冲量与半径内伤害。冲量按距离衰减。存活者仅受伤，致死或已死亡时由物理系统接管。死亡单位根节点留在死亡点，查询实际位置请读取 `ragdoll.bodies.Spine.global_position`。
- 新地图请在物理层 1 提供地面碰撞。物理层 19 为布娃娃和枪械。休眠时暂停骨骼同步，唤醒后恢复。单位不会在死亡后自动销毁，长时间持续增援会增加内存和渲染开销。

## 小队模式的扩展入口

打开 [game.tscn](game.tscn)，修改 Game 的 `initial_operation` 即可切换默认行动。两张行动地图均继承 [行动基场景](prefabs/system/operation.tscn)，可直接按 F6。选中地图根节点，展开 `config → profiles` 调整编制，修改队数时同步调整布局的 `DEPLOYMENT`。

`battle/operation.gd` 管理阶段、玩家命令、暂停和结算。`scripts/system/runtime_manager.gd` 组装本局依赖，推进战场模拟。相机和界面在暂停时继续响应。成员每个物理帧推进，地区和任务效果每 0.25 秒更新一次，整点再刷新一次。

| 文件 | 扩展方法 |
| --- | --- |
| core/time/game_clock.gd | 模拟时间、倍率、整点和引擎设置恢复 |
| strategy/orders | SquadOrder 定义意图与状态，OrderManager 校验、替换、取消和提交命令 |
| strategy/mission_manager.gd | 在 Goal、select、check 中添加任务及整点或即时判定，同步更新界面提示 |
| maps/industrial_park/layout.gd、maps/crossroads.gd、strategy/region_manager.gd | 替换地区名、多边形和集结点。顶点使用 Arena 局部 XZ 坐标，需与场景尺寸、出生位置和目标编号对应 |
| data/operations/*.tres | 选择布局、编制、双方单位预制体、速度、射击间隔、视距和技能 |
| scripts/resources | OperationConfig 校验编制，SquadProfile 为每名成员实例化单位 |
| scripts/system/input_handler.gd | 行动快捷键。相机操作在同目录的 battle_camera.gd 中处理 |
| strategy/squads | SquadBrain 判断战术状态，SquadBlackboard 汇总观察与求援，Formation 分配队形，MemberIntent 表达具体职责 |
| strategy/deployment | Squad 保存成员、当前命令和消耗品。SquadManager.dispatch 只给指定队伍分配落点 |
| strategy/tactics | EnemyPlanner.plan 在开局和整点调整敌方部署。新增命令时检查 SquadOrder.Task、TASKS 和 Squad.allows，并实现执行与收尾逻辑 |
| scripts/characters/tactical_unit.gd | 共用生命、移动、掩体、瞄准和开火时序。派生类创建受击区域并实现动作、开火和死亡表现，人形继承 infantry/infantry_unit.gd，机械继承 machines/machine_unit.gd |
| scripts/characters/components/contact_sensor.gd、scripts/weapons/projectile_weapon.gd | 可给实例替换 sensor.choose 和 weapon.launch，独立改变目标选择与武器行为 |
| ui/command_panel.tscn、scripts/ui/command_panel.gd | 卡片、命令输入、地区标注、时钟与战报 |
| scripts/environment、scripts/characters/components/path_follower.gd | 通用障碍、导航网格、路径缓存与局部避让 |
| scripts/combat | 掩体预订、弹道和原演示基地 |

## 步枪兵接入

工业园区、五区行动、前线交战和单兵演示使用 [SWAT](prefabs/characters/infantry/swat/swat.tscn)，敌方使用同目录的 swat_red.tscn。原步枪兵资源仍可独立运行。SWAT 的 [Blender 源文件](../art/swat/swat.blend) 包含 18 根骨骼和 6 个动作，swat.glb 是无武器的静态 T 姿参考。Godot 场景使用独立的网格和动画资源，修改 Blender 文件不会自动覆盖游戏资源。

实例化 prefabs/characters/infantry/swat/swat.tscn，脚底为原点，Y 向上，本地 -Z 向前。每帧由外部更新位置并传入世界速度和瞄准向量。未下达命令时角色不会自行移动。调用 configure_battle 后可用 move_to 或 attack_target 启用自主行动。

```gdscript
soldier.global_position = world_position
soldier.set_motion(world_velocity, target_position - soldier.muzzle.global_position, true)
if fire_requested:
    soldier.shoot()
```

第三参数控制主动举枪。SWAT 开启了 shoulder_on_move，即使传 false，移动时也会抵肩瞄准，停步后恢复低持枪。举枪本身不会触发开火。方向为零时保持朝向。水平可转 360°，俯仰限制在 ±0.8 弧度。枪口偏离角色中心，近距离目标可逐帧刷新方向。shoot() 在举枪过渡后触发 fired(muzzle: Transform3D)，局部 -Z 为射线方向。后坐持续 0.18 秒，期间最多缓存一次开火请求。单兵演示额外提供枪口闪光。

红蓝 SWAT 的水平视野为 140°，随躯干实际转向变化。战术移动时按当前路径方向和队员位置分工，队首看正前方，队尾看正后方，中间队员按纵深从斜前方过渡到斜后方，每隔约 2.2 至 3.8 秒错开扫视。三人队由中间一人轮看两侧，双人队分看前后，单人看前方。

进攻、清剿和警戒搜索使用战术移动。守方普通巡逻时排成单列，全员面向队伍前方，速度为战术移动的 80%。下半身播放 PatrolWalk，上半身沿用 Idle 端枪姿势。听到枪声或受击后，清剿场景的巡逻队会按战术队形前往可达的线索位置。只有来弹方向时向来弹方向搜索 6 米。到达或线索不可达时沿原路线继续警戒，连续 10 秒没有警报或目视接触后恢复列队。固定哨兵仍按原任务驻守。

每次击发向同一战场广播枪口位置。SWAT 的水平听距 `hearing_range` 默认 24 米，设为 0 可关闭听觉。受击优先转向来弹或爆炸方向，其次是敌方枪声。友军枪声不会打断瞄准。警觉持续 1.2 秒，连续枪声会刷新计时。声音不直接生成目视记录，也不会绕过障碍物触发射击。

SWAT 在矮掩体后隐蔽时单膝跪地、俯身收枪。掩体动作由 CoverPose 在基础动画上叠加，瞄准和射击沿用 Aim 和 Shoot，枪口和命中盒跟随骨骼。

SWAT 的肘和膝使用相邻骨骼混合权重。Locomotion 播放 Stand、PatrolWalk、Run 或 Backpedal，Stance 独立播放 Idle 或 Aim，Action 用 Shoot 驱动 Recoil。控制脚本抵消髋部转向对脊柱的影响，AimPivot 控制俯仰。侧移由腿部朝移动方向踏步实现。更换枪械时保留 Grip/Rifle/Muzzle 层级，若握距不同需调整生成脚本中的手部位置和手臂解算。

## 重建和检查

已保存的场景可直接使用。在项目根目录使用 Godot 4.6 可执行文件运行以下命令。汽车的 Blender 源文件在仓库根目录的 `art/hatchback/hatchback.blend`。编辑 Body 和共用的 Wheel 网格时保留物体原点及名称，使用材质的视图显示颜色。下方两条汽车导出命令会依次生成中间 JSON 并覆盖 body.res 和 wheel.res。旧版 `tools/build_hatchback.gd` 会覆盖场景和网格并恢复旧造型。士兵生成器会覆盖基础士兵与步枪 tscn 和两色士兵、步枪的 res 文件，手改这些文件前请备份。

```sh
godot --headless --script tools/build_rifleman.gd
blender -b ../art/hatchback/hatchback.blend --python-exit-code 1 -P ../art/hatchback/export_mesh.py
godot --headless --script ../art/hatchback/import_mesh.gd
godot --headless --fixed-fps 60 --quit-after 11000 --script tests/sweep_test.gd
godot --headless --fixed-fps 60 --quit-after 1400 --script tests/medic_test.gd
godot --headless --fixed-fps 60 --quit-after 600 --script tests/firefight_test.gd
godot --headless --fixed-fps 60 --quit-after 550 --script tests/rifle_burst_test.gd
godot --headless --fixed-fps 60 --quit-after 1000 --script tests/patrol_test.gd
godot --headless --fixed-fps 60 --quit-after 4300 --script tests/swat_vision_test.gd
godot --headless --fixed-fps 60 --quit-after 850 --script tests/swat_overwatch_test.gd
godot --headless --fixed-fps 60 --quit-after 120 --script tests/game_test.gd
godot --headless --fixed-fps 60 --quit-after 2450 --script tests/industrial_park_test.gd
godot --headless --fixed-fps 60 --quit-after 300 --script tests/unit_bases_test.gd
godot --headless --fixed-fps 60 --quit-after 1250 --script tests/squad_brain_test.gd
godot --headless --fixed-fps 60 --quit-after 4600 --script tests/operation_test.gd
godot --headless --fixed-fps 60 --quit-after 165 --script tests/battle_camera_test.gd
godot --headless --fixed-fps 60 --quit-after 650 --script tests/layout_test.gd
godot --headless --fixed-fps 60 --quit-after 2000 --script tests/cover_hold_test.gd
godot --headless --fixed-fps 60 --quit-after 1300 --script tests/cover_test.gd
godot --headless --fixed-fps 60 --quit-after 180 --script tests/rifleman_test.gd -- --swat
godot --headless --fixed-fps 60 --quit-after 550 --script tests/ragdoll_test.gd -- --swat
godot --headless --quit-after 180 --script tests/rifleman_test.gd
godot --headless --fixed-fps 60 --quit-after 3700 --script tests/attack_target_test.gd
godot --headless --fixed-fps 60 --quit-after 900 --script tests/shot_effect_test.gd
godot --headless --fixed-fps 60 --quit-after 1210 --script tests/frontline_test.gd
godot --headless --fixed-fps 60 --quit-after 550 --script tests/ragdoll_test.gd
godot --rendering-method gl_compatibility --resolution 760x720 --script tools/preview.gd
```

SWAT 的 PatrolWalk 每循环行进 1.32 米。执行 `godot --headless --script tools/bake_swat_jog.gd -- --patrol-only` 只更新 patrol_walk.tres。Run 和 Backpedal 每个循环分别行进 1.50 米和 1.20 米。播放速度按实际移动速度和动画的 stride 元数据计算。执行 `godot --headless --script tools/bake_swat_jog.gd` 会重写 swat.tscn 中的 Run、Backpedal、Idle 和 Shoot。脚本内置了从 Mixamo 的 Rifle Run、Rifle Idle 和 Firing Rifle 提取的节奏和位移曲线。奔跑按 SWAT 的腿长和鞋底尺寸重新计算关节角度，待机沿用场景中的握枪姿势，倒退保留原步态。重建无需 FBX，也不会修改 Blender 源文件。

单兵测试成功时输出 Passed 64，交战测试成功时输出 PASS 20s。预览图生成于 .godot/preview.png 和 .godot/aim.png。
