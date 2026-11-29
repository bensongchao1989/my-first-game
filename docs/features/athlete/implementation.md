# 运动员操控：implementation

**Updated:** 2026-11-29 · [Design](design.md) · [Testing](testing.md)

## Approach

`Athlete` 是 `CharacterBody3D`（`MOTION_MODE_FLOATING`，无重力），但场上没有任何碰撞体：限位靠 `clampf` 实现（design 规则 2），所以 `move_and_slide()` 实际上只是位移。碰撞胶囊保留给以后的角色间碰撞。挥拍是一个三段枚举状态机，在 `_tick_swing()` 里推进；击中判定是 ACTIVE 期间每物理帧把球位置和可达球心做距离比较。运动员不知道球路：它只发出 `contacted(触球点, q, W, S, aim, 是否发球)`，由 `main.gd` 决定打什么球。挥拍的视觉反馈只是身体前倾（`Pivot` 节点俯仰）。被否决的做法：用 `Area3D` 做可达判定（球不是物理体，而且 Area 的重叠列表每物理步才更新，和帧级判定不一致）。

## Code map

| File / module | Role in this feature |
|---|---|
| `scripts/athlete.gd` | `Athlete` 全部：`_move()`、`_tick_swing()`、`start_swing()`、`_try_contact()`、`_quality_for()`、`_hit()`、`place_at()`、`hand_position()`；`_build` 的胶囊 + Pivot 网格 |
| `scripts/main.gd` | 创建运动员、接 `contacted` / `whiffed`、发球时置 `serving = true` |
| `project.godot` | Input Map：`move_left` A/←、`move_right` D/→、`move_forward` W/↑、`move_back` S/↓、`swing` Space/J |

## Data and config

- **Config constants** (`scripts/athlete.gd`): SPEED = 7.0, ACCEL = 40, DECEL = 50, WINDUP = 0.06, ACTIVE = 0.12, RECOVERY = 0.20, RECOVERY_WHIFF = 0.30, SWING_MOVE_FACTOR = 0.3, RECOVERY_MOVE_FACTOR = 0.6, REACH_CENTER = (0, 1.5, 0.4), REACH_RADIUS = 1.25, QUALITY_RADIUS_FULL = 0.5, QUALITY_MIN = 0.6, HAND = (0.3, 1.1, 0.4), X_LIMIT = 3.0, Z_NEAR_NET = 0.3, Z_BEHIND_BASE = 7.2, LEAN_ANGLE = −0.35。
- **State:** `swing`、`swing_timer`、`serving`、`input_enabled`、`shuttle`（引用）、`side`（+1 玩家 / −1 对手）。
- **Persistence:** none。
- **Scene:** `main.gd` 用 `Athlete.new()` 创建，无 `.tscn`；`side` 在 add_child 之后设置。

## Flow

- `_physics_process`: `_move()` → `_tick_swing()` → 身体前倾插值。
- `start_swing()`（输入按下或 AI 调用）→ WINDUP；每个物理帧 `swing_timer -= delta`，WINDUP ≤ 0 → ACTIVE；ACTIVE 每帧 `_try_contact()`，首次进入可达球体即 `_hit()`；ACTIVE 结束仍未击中 → RECOVERY 0.30 s + `whiffed`。
- `_hit()` 在触球那帧采样 `move_forward` / `move_back` / `move_left` / `move_right` 的按住状态。
- 发球：`serving = true` 且球 HELD → ACTIVE 首帧在持球点击中，q = 1.0；发球期间 `_move()` 把输入归零。
- 对手（`side = −1`）：`REACH_CENTER` 和 `HAND` 的 z 分量乘以 `side`；输入的 x / y 也乘以 `side`，这样"前"永远是朝网。
- 左右：`wish.x = -iv.x × side`。相机和运动员朝同一方向（+Z），所以屏幕左 = 运动员的左 = +X；`Input.get_vector` 的 +x 是"右"，因此取负。2026-11-29 首次试玩发现镜像后修正。

## Deviations from design

- 规则 10 的跳杀动画未实现（没有动画系统）；触球高度仍完整传给 shot-selection。
- 规则 11 的"不自动回位"成立：没有任何自动回位逻辑。

## History

- 2026-11-29: implemented (M1 greybox, 未提交)。
- 2026-11-29: 试玩发现 A/D 左右镜像，`_move()` 的 x 输入取负（tests › test_movement_and_clamp 改为 D → −X、A → +X）。
