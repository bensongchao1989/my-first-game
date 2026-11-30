# 击球规则：implementation

**Updated:** 2026-11-29 · [Design](design.md) · [Testing](testing.md)

## Approach

`Shots` 是无节点的 `RefCounted` 静态类：`select()` / `select_serve()` 是球路表，`launch()` 把触球点、球路、瞄准、击球方和时机质量变成一记初速度。求解（D-005）委托给 `ShuttlePhysics.solve_shot()`（顶点 + 落点两层二分，内层 14 次、外层 16 次）和 `solve_smash()`（固定初速，仰角 20 次二分到目标深度，上限 0°）。时机质量不重新求解，而是在解出的速度向量上旋转方位 / 仰角并缩放（design 规则 9）。被否决的做法：固定 (v0, θ) 参数表（触球点一变落点就跑）；固定方位角瞄准（15° 就出界）。

## Code map

| File / module | Role in this feature |
|---|---|
| `scripts/shots.gd` | `Shot` 枚举、`NAMES` / `TARGET_Z` / `APEX` 表、`select()`、`select_serve()`、`target_for()`、`apply_quality()`、`launch()` |
| `scripts/shuttle_physics.gd` | `solve_shot()`、`solve_smash()`、`_speed_for_distance()`、`_launch_vel()`；`APEX_MIN_RISE`、`SMASH_MAX_ELEV` |
| `scripts/main.gd` | `_on_contacted()` 调 `select` / `select_serve` + `launch`；`_machine_return()` 用 `side = -1` 走同一张表 |
| `scripts/athlete.gd` | `_hit()` 采样 W / S / A / D（触球帧）并发出 `contacted(contact, quality, forward, back, aim, serving)` |

## Data and config

- **Config constants** (`scripts/shots.gd`): HEAD_HEIGHT = 2.0, LOW_HEIGHT = 1.2, NEAR_NET_DIST = 3.0, AIM_X = 1.8, SMASH_V0_BASE = 36, SMASH_V0_PER_M = 30, SMASH_V0_MAX = 65, APEX_RELAX = 0.3, POWER_MIN = 0.75, AZIMUTH_MISS_DEG = 10, ELEVATION_MISS_DEG = 4；TARGET_Z / APEX 按 `Shot` 枚举顺序排列。
- **Config constants** (`scripts/shuttle_physics.gd`): APEX_MIN_RISE = 0.1, SMASH_MAX_ELEV = 0。
- **Persistence:** none。随机偏差用调用方的 `RandomNumberGenerator`（main 固定种子 20261129，可重放）。
- **瞄准约定**：`aim` 是击球方自己的左右（−1 左，也等于屏幕左），`target_for()` 用 `x = -aim × AIM_X × side` 转成世界坐标（面向 ±Z 的人左侧是 +X × side；相机朝 +Z 所以屏幕左 = +X）；`side` +1 = 玩家在 −Z 朝 +z 打。

## Flow

1. 运动员 ACTIVE 帧里球进入可达球体 → `_hit()` → `contacted` 信号。
2. `main._on_contacted()`：发球走 `select_serve`，否则 `select(h, |z|, W, S)`；`Shots.launch(contact, shot, aim, side, q, rng)`。
3. `launch()`：杀球 → `solve_smash`；其他 → `solve_shot`，若触网则以顶点 +0.3 m 重解一次；再 `apply_quality`。
4. `Shuttle.launch(v)` 立刻预测落点（同一积分器）→ 落点圈。

## Performance

- 一次非杀球求解 ≈ 10 ms（16 × 14 次模拟，各 ≤ 600 步）；杀球 ≈ 1 ms。发生在击球帧，M1 可接受；AI 若每帧评估多种球路需要缓存或降迭代。

## Deviations from design

- 无。design 规则 7 / 8 已按实现更新（见 design.md History）。

## History

- 2026-11-29: implemented (M1 greybox, 未提交)。
- 2026-11-29: 试玩发现左右镜像：`target_for()` 的 x 符号取反，A 现在真的打向屏幕左（tests › test_aim_follows_screen_left_right）。
