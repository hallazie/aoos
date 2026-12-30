# Advantage on Our Side 开发指南

本指南适用于整个仓库。Godot 4.6 工程位于 `advantage-on-our-side/`，下文路径均相对此目录。默认使用中文沟通和编写文档，文件使用 UTF-8。

## 开始工作

- 从仓库根目录执行 `git status --short`，保留已有改动。运行 Godot 命令前先执行 `Set-Location .\advantage-on-our-side`。
- 查运行方式和现有玩法看 `README.md`。涉及玩法设计、模块职责或阶段验收时，分别查阅 `docs/game_design.md`、`docs/architecture.md` 和 `docs/roadmap.md`。架构文档包含规划，修改前先核对实际脚本和场景。
- 在编辑器中打开 `project.godot`，按 F5 进入工业园区部署阶段。单独检查五区行动或交战演示时，打开 `battle/operation.tscn` 或 `demos/frontline.tscn` 后按 F6。

## 修改约定

- 沿用所在文件的 GDScript 缩进、命名和类型标注风格，避免整文件格式化。移动资源时同步检查 `res://` 引用、场景节点路径和 UID。不要提交 `.godot/` 缓存。
- 由 `battle/operation.gd` 管理本局生命周期，模拟计时沿用 `core/time/game_clock.gd`。战术暂停期间冻结模拟，保留下令和相机操作。
- 修改命令流程时，沿用 `strategy/orders/` 的校验和替换逻辑。改令只影响目标小队，由 SquadBrain 分配成员任务。血量、弹药和冷却等可变状态由实例持有，避免写入共享 Resource。
- 已保存的场景可直接运行。常规测试跳过 `tools/build_rifleman.gd` 和 `tools/build_hatchback.gd`。它们会覆盖士兵、步枪或汽车的场景和网格。确需重建时，先备份相关手工改动，生成后检查差异。
- 新增和修改.gd脚本时，需要在脚本extends之后的最前添加中文说明doc，说明本脚本的功能

## 验证

按改动范围选跑测试。工业园区路径、门控和占领用第一条，小队行为用第二条，行动流程和任务判定用第三条。

```powershell
godot --headless --fixed-fps 60 --quit-after 2450 --script tests/industrial_park_test.gd
godot --headless --fixed-fps 60 --quit-after 1250 --script tests/squad_brain_test.gd
godot --headless --fixed-fps 60 --quit-after 4600 --script tests/operation_test.gd
```

其他测试及各自的帧数上限见 `README.md` 的“重建和检查”。检查日志中的成功输出和断言错误，达到帧数上限自动退出不能证明测试通过。涉及画面或输入时，在对应场景手动复核。交付时说明已验证的内容及未运行的检查。
