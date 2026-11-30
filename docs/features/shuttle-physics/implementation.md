# 羽毛球物理：implementation

**Updated:** 2026-11-29 · [Design](design.md) · [Testing](testing.md)

## Approach

`ShuttlePhysics` 是一个无节点的 `RefCounted` 静态类（D-006）：`step()` 给活的球每物理帧走一步，`simulate()` 是同一条积分的内联循环版本（无逐帧分配，求解器要调几百次），`predict_landing()` 直接复用 `simulate()`。网和地面用解析几何判断：穿越 Z = 0 那一步线性插值求过网高度，落地那一步插值求落点，所以步长不影响落点精度。球节点 `Shuttle` 只负责调用、落点圈、球影和信号。被否决的做法：`RigidBody3D` + 阻尼（不可确定、无法和落点预测共用代码）。

## Code map

| File / module | Role in this feature |
|---|---|
| `scripts/shuttle_physics.gd` | `step()`、`simulate()`、`predict_landing()`、`solve_shot()`、`solve_smash()`；常量 GRAVITY / DRAG / NET_* / GROUND_Y |
| `scripts/shuttle.gd` | `Shuttle` 节点：`_physics_process` 调 `step()`；`launch()` / `launch_at()` / `hold_at()` / `reset()`；落点圈 `Ring` + 立柱 `Pin`、球影 `Shadow`、引导线 `Guide`（都 `top_level`，世界坐标）；信号 `landed(landing, net_hit)`、`hit_net` |
| `scripts/court.gd` | `Court.in_bounds()` 决定落点圈颜色；场地尺寸常量 |

## Data and config

- **Config constants** (`scripts/shuttle_physics.gd`): GRAVITY = 9.81, DRAG = 0.10, NET_HEIGHT = 1.55, NET_HALF_WIDTH = 3.05, NET_RESTITUTION = 0.15, NET_TANGENT_DAMP = 0.3, GROUND_Y = 0.03, MAX_STEPS = 600, APEX_MIN_RISE = 0.1（求解器用，归 shot-selection）, SMASH_MAX_ELEV = 0°（同上）。
- **Config constants** (`scripts/shuttle.gd`): VISUAL_SCALE = 4, RING_IN / RING_OUT 颜色, PIN_HEIGHT = 0.8, GUIDE_COLOR, SHADOW_MAX_ALPHA = 0.75 / SHADOW_MIN_ALPHA = 0.4 / SHADOW_FULL_HEIGHT = 5.0；圈的 TorusMesh 内 0.3 / 外 0.38；柱的 CylinderMesh 半径 0.03；影的 CylinderMesh 半径 0.2；引导线是单位高 CylinderMesh 半径 0.015，每帧 `scale.y` = 球高度。
- **Persistence:** none。
- **Scene:** `Shuttle` 由 `main.gd` 用 `new()` 创建，无 `.tscn`。

## Flow

- `launch(v)` → `_update_prediction()` 立即显示圈 → 每物理帧 `step()` → 若 `net_hit` 重新预测并发 `hit_net` → 落地发 `landed`，圈和影隐藏。
- 树序：`Main` 先于子节点处理，所以 `main.gd` 的计时器在同一帧早于球的 `landed`。
- 落点圈 `no_depth_test = true`，压在网和球员之上可见；`shading_mode = UNSHADED`。

## Performance

- `step()` 每帧一次，含一次 Dictionary 分配，可忽略。
- `predict_landing()` 一次击球一次：≤ 240 步（4 s 飞行），< 0.3 ms。
- 求解器（见 shot-selection）一次 clear 约 10 ms，发生在击球那一帧。

## Deviations from design

- 网带未建模：过网只有"干净过"和"触网反弹"两种结果（design.md Open questions 已记录）。
- 落点圈没有"随飞行时间淡入"，击球后立刻全亮；M1 可读性优先。

## History

- 2026-11-29: implemented (M1 greybox, 未提交)。
- 2026-11-29: 试玩后加引导线 `Guide` 和落点立柱 `Pin`，球影加大加深（design 规则 6–8）。
