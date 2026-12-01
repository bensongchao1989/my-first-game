# M1 核心循环原型 — BRIEF

```text
QUESTION:   背后视角下，只靠落点圈 + 球影，玩家能在球落地前跑到位置并击中吗？
CORE VERB:  看圈 → 跑位 → 挥拍
THROWAWAY:  no — GDD 已把 shuttle-physics / shot-selection / athlete 设计成正式代码，
            有 114 个无头断言守着；但所有数值（k、速度、阈值、相机）都是待调假设
TIMEBOX:    M1 代码一个工作日；试玩 15 分钟后做决定
KEEP IF:    一个没玩过的人，不看说明，60 s 内发球并接起机器的第一次回球；
            之后 10 次机器回球（吊 / 高远 / 平抽随机）至少 7 次能跑到圈里挥拍；
            玩家主动想再来一次。
KILL IF:    10 次里跑到少于 4 次，且看了落点圈也判断不出深浅；
            或者只有解释过"圈是落点、影是球的位置"之后才做得到；
            或者觉得"这只是跑步模拟"，挥拍时机没有任何紧张感。
RETUNE IF:  能跑到但总是挥早 / 挥晚（ACTIVE 0.12 s / 可达 1.25 m）；
            机器回球太快追不上（MACHINE_QUALITY、机器回球类型）；
            远端圈太小看不清（已从 3× 调到 4× 球、0.76 m 圈、相机抬高）。
RESULT:     retune 待定 — 试玩 1（2026-11-29，作者本人）：A/D 左右镜像（已修）；
            "靠阴影很难判断球的位置" → 加引导线 + 落点立柱 + 加大球影。
            试玩 2（同日）："大概能够判断球的位置"。KILL 标准未触发；KEEP 的两个
            数字（60 s 内首发球 + 接起、10 次 ≥ 7 次跑到圈里）尚未正式计数。
```

## 正式采数怎么做（2026-11-30 起有工具）

HUD 第三块"试玩采数"按上面的 KEEP 标准自动计数，同样的行也打到终端
（`godot --path . 2>&1 | tee playtest.log`，事后 `grep PLAYTEST playtest.log`）。

| 数 | 怎么读 |
|---|---|
| 首发：X.X s 接起，达标 / 超时 | 60 s 时钟从玩家**第一次按键**起（交接键盘的时间不算），第一次接起机器回球时停表；对应 KEEP 第 1 条 |
| 机器回球 N 次   命中 · 挥空 · 没挥 | 每次机器回球三种结局：命中 = 碰到球；挥空 = 挥了没碰到（跑到了、时机错，即下面的 RETUNE 情形）；没挥 = 没挥拍 |
| 不计 | 机器打出界外球或触网：不是该追的球，不进分母 |
| 本组 k/10 | 每 10 次计入的回球为一组，满 10 次给判定：命中 ≥ 7 → KEEP；到达（命中 + 挥空）< 4 → KILL；其余 → RETUNE |

- **R 不清零**：玩家按 R 只重置发球，计数保留；重开游戏才清零。要丢弃一次失败的会话就重开。
- KILL 的第二个条件（"看了落点圈也判断不出深浅"）计数器看不见，仍由观察者判断。
- 正式采数时建议把调试块藏起来（它直接显示预测落点数值）：`main.gd` `_ready()` 加一行 `hud_debug.visible = false`。
- 试玩结束把 HUD 第三块或 `PLAYTEST` 行抄进上面的 RESULT。

## 顺便观察（不是本原型要回答的）

- 按住 W 跑向网时挥拍，打出的"向网球"（吊 / 放网 / 推）是不是你想要的？如果想挑高，要记得松开 W 再按 S。
- 早点挥（球在头顶）= 杀球，晚点挥（球到肩）= 吊球——这个区别能感觉到吗？
- 杀球看起来够快吗？

## 调参入口

| 想调什么 | 改哪里 |
|---|---|
| 球飞得像不像羽毛球（悬停、骤减） | `scripts/shuttle_physics.gd` → `DRAG` |
| 挥拍窗口、可达范围 | `scripts/athlete.gd` → `ACTIVE`、`REACH_RADIUS`、`SPEED` |
| 球路落点 / 顶点 | `scripts/shots.gd` → `TARGET_Z`、`APEX` |
| 机器回球类型、延迟 | `scripts/main.gd` → `MACHINE_SHOTS`、`MACHINE_DELAY`、`MACHINE_QUALITY` |
| 相机 | `scenes/main.tscn` → `Camera3D` 的 `position` / `rotation` / `fov` |
| 采数：一组几次、首发时限、KEEP / KILL 阈值 | `scripts/main.gd` → `PLAYTEST_BLOCK`、`FIRST_RETURN_LIMIT`、`PLAYTEST_KEEP`、`PLAYTEST_KILL_BELOW` |
