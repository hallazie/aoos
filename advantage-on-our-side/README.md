# Advantage on Our Side

Godot 4.6。当前 F5 入口为 demos/frontline.tscn。原单兵演示可打开 demos/rifleman_demo.tscn 并按 F6 运行。单兵自动演示每 10 秒循环一次，先持枪待机，再绕圈移动并独立转向射击。

按 Tab 切换手动与自动，WASD 移动，鼠标指向地面决定朝向，按住左键连续开火，空格单发，滚轮缩放。

## 双方交战测试

打开 demos/frontline.tscn，在 3D 编辑器中切到俯视图，直接编辑场景树。保存后按 F6 测试。默认沿 X 轴交战，所有布局按水平 XZ 平面计算，移动节点时保持原有 Y 高度、单位缩放和节点名称。

| 场景节点 | 编辑方式 |
| --- | --- |
| SpawnA、SpawnB | 在 XZ 平面分别拖动。各自的 Width 以米为单位控制出生线全长，绕 Y 轴旋转可改变出生线角度。两端短线表示实际范围。 |
| Battlefield | Field Size 的 X 和 Y 分别设置世界 X 与 Z 方向的场地尺寸。可沿 XZ 平移场地，地面高度保留 Y = -0.24，别旋转地面。 |
| Cover 下的汽车 | 直接移动、绕 Y 轴旋转、Ctrl+D 复制或删除。也可将 vehicles/hatchback/hatchback.tscn 实例化为 Cover 的直接子节点。 |
| Frontline | 调整增援间隔、在场上限和战斗参数。步枪兵视野随自身射程变化。 |

两条出生线的中心决定进攻轴，两点的垂直平分线是双方中线。编辑器实时显示网格、出生范围和中线。出生线应完整放在己方场内，避免与车重叠。运行时无效出生位置会重新采样，找不到可用位置就跳过这次增援。战场使用透视相机，启动时自动框选全场。滚轮向上拉近、向下拉远，俯角随距离在 7.5° 和 64° 之间平滑变化。按住鼠标中键左右拖拽，围绕当前观察点水平旋转。按住鼠标右键拖拽，沿当前画面方向平移。按 Home 恢复初始方向和全景。可在 BattleCamera 节点调整机位距离、俯角、滚轮步长、拖拽速度和旋转灵敏度（Orbit Sensitivity）。顶部显示双方目标生命值、各方存活人数、累计阵亡和对战时间。

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| spawn_interval | 1.3 | 双方各自每次补充一人的间隔秒数 |
| team_limit | 5 | 每方最多 5 名存活士兵，阵亡后才补充，尸体不计入 |
| move_speed | 2.15 | 米每秒 |
| shot_interval | 0.53 | 基础射击间隔秒数，有小幅随机变化 |
| bullet_speed | 38 | 弹速，米每秒 |

### 攻击目标

SpawnA/Cube 和 SpawnB/Cube 随出生线移动，默认各有 510 点生命值，在检查器中修改 Max Health。双方均可越过中线。先摧毁敌方目标的一方获胜，停止增援和射击，按 R 重新开始。

步枪兵使用 `attack_target(target)` 下达指令，`attack_target(null)` 撤销。目标需提供 team、dead、get_aim_point()（返回世界坐标）和 take_damage，按阵营使用物理层 17 或 18 的 Area3D 子节点接收子弹。士兵和方块实现相同接口。未下达指令时仍可使用 set_motion 手动控制。

Frontline 通过 configure_battle 提供单位列表和地形。步枪兵在目标进入射程（attack_range 默认 10 米）且射界畅通时停步射击。步枪兵的视野半径 `sight_range` 自动等于 `attack_range × 1.5`，默认 15 米。发现敌方士兵时，在 6 米内寻找可到达、能遮挡来弹的空闲位置，优先选择探出后能开火的位置。敌人尚在射程外时也可先进入掩体。未找到合适掩体时继续推进，可边走边射。

到位后每次随机确定 8–10 秒的最低驻守时间，移动到掩体的时间不计入。探身、开火和缩回均计入驻守时间。超过最低时长后，只有掩体位置和探出位置都未发现视野内的敌方士兵，才释放位置并恢复原进攻命令。敌方基地不计为驻守威胁。在长距离战场上，每三人有一名尝试侧翼路线。

## 汽车与掩体

- vehicles/hatchback/hatchback.tscn 为独立的红色两厢车，车头朝本地 +Z。Body 为车身，FrontLeft、FrontRight、RearLeft、RearRight 可独立旋转。Engine 与 Cabin 分别是 0.93 和 1.544 米高的静态碰撞体，使用物理层 1 和 20。命中后车身绕悬挂支点晃动，车轮与判定体保持固定。
- battle/simulation/cover_tactics.gd 按汽车位置和朝向在两侧计算可预订位置。车头后方右膝跪地、左脚前撑、上身平视，再起身射击，车厢后方横移至车尾并侧倾开火。每轮探身前等待 0.53 至 1.05 秒，射击窗口持续 0.87 至 1.28 秒。阵亡后释放位置。采用汽车拐角可见图寻路，多辆汽车之间应预留通道。普通装饰模型不会自动提供掩体。
- Rifleman 的 spread_degrees 默认为 2.2 度，代表弹道散布半角，设为 0 可关闭。fired 仍输出枪口姿态，实际弹道在此基础上随机偏转。

步枪兵默认 100 生命，单发 34 伤害。take_damage(amount) 触发 damaged，归零后切换为物理布娃娃并触发 died。尸体和掉落的枪在场景内持续保留。物理层 17、18 分别用于 A、B 受击区域，子弹检测敌方和车辆。曳光段显示过去 0.055 秒内的飞行路径，弹头每物理帧扫过整段路径，命中或到达射程后（自主攻击按 attack_range，手动演示为 60 米）尾迹收缩。若外部接管弹道，可关闭 spawn_projectiles 并监听 fired。

## 受击与物理死亡

在交战场景中按住 Shift 并用鼠标左键点击地面，可在点击位置测试半径 4 米的爆炸。测试会伤及双方，也能掀起已经倒地的士兵。此操作仅用于调试。

- `take_damage(amount, point, impulse, part)` 接受世界坐标、世界冲量和骨骼名称。子弹从射线命中的形状读取部位。致命一击从当前动画姿势切换为 11 个刚体和 10 个关节，带入移动速度，手部跟随前臂，枪械独立落地。
- `apply_explosion(center, radius, impulse, power)` 使用世界坐标、半径、中心冲量与半径内伤害。冲量按距离衰减。存活者仅受伤，致死或已死亡时由物理系统接管。死亡单位根节点留在死亡点，查询实际位置请读取 `ragdoll.bodies.Spine.global_position`。
- 新地图请在物理层 1 提供地面碰撞。物理层 19 为布娃娃和枪械。休眠时暂停骨骼同步，唤醒后恢复。单位不会在死亡后自动销毁，长时间持续增援会增加内存和渲染开销。

## 项目分区

| 路径 | 职责 |
| --- | --- |
| strategy/turns、deployment、tactics | 回合推进、部署和战术选择 |
| battle/tactical_points、simulation | 战术点与实时战斗结算 |
| maps | 战场场景 |
| data/units、data/tactics | 单位与战术的配置资源 |
| units/infantry/rifleman | 步枪兵场景、蒙皮网格、动作控制 |
| weapons/rifles | 独立步枪，原点为主握把，Muzzle 为枪口，SupportGrip 为前握点 |
| ui/planning、ui/battle | 部署界面与即时战斗界面 |
| demos、tests、tools | 演示、回归测试、模型生成与预览 |

目前部署、战术点、战斗结算、配置和正式界面只预留目录。建议部署阶段按战术点保存单位命令，战斗阶段由模拟层统一推进单位位置、目标和伤害，展示层读取模拟结果。

## 接入

实例化 units/infantry/rifleman/rifleman.tscn，脚底为原点，Y 向上，本地 -Z 向前。每帧由外部更新位置并传入世界速度和瞄准向量。角色不会自行移动。

```gdscript
soldier.global_position = world_position
soldier.set_motion(world_velocity, target_position - soldier.muzzle.global_position, true)
if fire_requested:
    soldier.shoot()
```

第三参数为是否举枪，传 false 进入低持枪。方向为零时保持朝向。水平可转 360°，俯仰限制在 ±0.8 弧度。枪口偏离角色中心，近距离目标可逐帧刷新方向。shoot() 在举枪过渡后触发 fired(muzzle: Transform3D)，局部 -Z 为射线方向。后坐持续 0.18 秒，期间最多缓存一次开火请求。单兵演示额外提供枪口闪光。

Skeleton3D 使用分段刚性蒙皮。Locomotion 播放 Stand、Run 或 Backpedal，Stance 独立播放 Idle 或 Aim，Action 用 Shoot 驱动 Recoil。控制脚本抵消髋部转向对脊柱的影响，AimPivot 控制俯仰。侧移由腿部朝移动方向踏步实现。更换枪械时保留 Grip/Rifle/Muzzle 层级，若握距不同需调整生成脚本中的手部位置和手臂解算。

## 重建和检查

已保存的场景可直接使用。在项目根目录使用 Godot 4.6 可执行文件运行以下命令。汽车生成器会覆盖 hatchback.tscn 和车身、轮胎网格。士兵生成器会覆盖基础士兵与步枪 tscn 和两色士兵、步枪的 res 文件，手改这些文件前请备份。

```sh
godot --headless --script tools/build_rifleman.gd
godot --headless --script tools/build_hatchback.gd
godot --headless --fixed-fps 60 --quit-after 165 --script tests/battle_camera_test.gd
godot --headless --fixed-fps 60 --quit-after 650 --script tests/layout_test.gd
godot --headless --fixed-fps 60 --quit-after 2000 --script tests/cover_hold_test.gd
godot --headless --fixed-fps 60 --quit-after 1300 --script tests/cover_test.gd
godot --headless --quit-after 180 --script tests/rifleman_test.gd
godot --headless --fixed-fps 60 --quit-after 3700 --script tests/attack_target_test.gd
godot --headless --fixed-fps 60 --quit-after 1210 --script tests/frontline_test.gd
godot --headless --fixed-fps 60 --quit-after 550 --script tests/ragdoll_test.gd
godot --rendering-method gl_compatibility --resolution 760x720 --script tools/preview.gd
```

单兵测试成功时输出 Passed 64，交战测试成功时输出 PASS 20s。预览图生成于 .godot/preview.png 和 .godot/aim.png。
