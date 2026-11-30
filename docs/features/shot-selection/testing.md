# 击球规则：testing

**Updated:** 2026-11-29 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] 球路表 15 个格子（三档高度 × W / S / 无方向，含 2.0 / 1.2 / 3.0 三个阈值的两侧）返回 design 规则 3 的球路。*(tests/test_runner.gd › test_shot_table)*
- [x] 发球：W 短、S 长、无方向平快。*(tests/test_runner.gd › test_serve_table)*
- [x] 瞄准方向与屏幕一致：玩家按 A 目标 x = +1.8（屏幕左），按 D = −1.8，对手相反。*(tests/test_runner.gd › test_aim_follows_screen_left_right)*
- [x] 10 种球路 + 2 个带瞄准的变体从参考触球点求解：落点距目标 < 0.05 m、不触网、顶点在目标 ±0.08 m。*(tests/test_runner.gd › test_every_shot_lands_in_target)*
- [x] 后场 1.6 m 的杀球触网，2.8 m 的杀球过网且初速更大。*(tests/test_runner.gd › test_smash_needs_height)*
- [x] q = 1.0 不改速度不加偏差；q = 0.6 保留 90% 速度。*(tests/test_runner.gd › test_quality_scales_speed)*
- [x] 活的场景里：无方向发球打出发球平快，按住 W 发球打出短发球（方向在触球帧采样）。*(tests/test_athlete.gd › test_m1_loop)*
- [x] 机器用 side = −1 走同一张表，球落在玩家半场界内。*(tests/test_athlete.gd › test_m1_loop)*
- [x] 玩家击球后 `last_shot` 为球路名且球进入 FLYING。*(tests/test_athlete.gd › test_m1_loop)*
- [ ] 实际玩家按住 W 跑动中挥拍时，打出的"向网球"是否符合直觉。*(not proven: 需要试玩，见 BRIEF)*
- [ ] 杀球在画面上是否够快够吓人。*(not proven: 需要试玩)*

Covered in [athlete](../athlete/testing.md): 方向采样、时机质量 q 的计算。

## Playtest checks

1. 站在发球位，按住 W 发短发球，再接机器回球：按 W 击球是吊 / 放网 / 推，按 S 是高远 / 挑，不按是平抽。10 次里球路和预期一致的次数。
2. 对一个高球，早点挥（头顶）和晚点挥（肩部）各 5 次，看杀球和吊球的区别是否明显。
3. 按住 A / D 打斜线，看球是否落在边线内且角度够大。

## Metrics to watch

- 球路符合预期 ≥ 9/10。
- 杀球回球率（中难度目标 30–50%，M2 才有意义）。

## History

- 2026-11-29: criteria written.
