# 运动员操控：testing

**Updated:** 2026-11-29 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] 按住前进 1 s（60 帧）从 z = −7 位移 > 4 m（加速斜坡后约 6.4 m），且 y 恒为 0。*(tests/test_athlete.gd › test_movement_and_clamp)*
- [x] 松开输入后 0.33 s 内停住（位移 < 0.01 m）。*(tests/test_athlete.gd › test_movement_and_clamp)*
- [x] 持续前进被限位在 z = −0.3，持续后退停在 z = −7.2；按 D 停在 x = −3.0（屏幕右 = 世界 −X），按 A 停在 x = +3.0（误差 < 0.001）。*(tests/test_athlete.gd › test_movement_and_clamp)*
- [x] 挥拍状态机时序：按下时 WINDUP，第 3 帧仍 WINDUP，第 5 帧 ACTIVE，第 13 帧 RECOVERY；RECOVERY 期间不能再次挥拍；挥空的恢复 0.30 s 后回 NONE，且 `whiffed` 恰好发出一次。*(tests/test_athlete.gd › test_swing_timing_and_whiff)*
- [x] 球在可达球心时被击中，q = 1.0，触球点 = 球位置，`serving` 标志为 false。*(tests/test_athlete.gd › test_contact_quality)*
- [x] 球在可达边缘（偏 1.2 m）仍被击中，q ≈ 0.63；球在 3 m 外不被击中。*(tests/test_athlete.gd › test_contact_quality)*
- [x] 发球：球 HELD 在手的位置，挥拍后 ACTIVE 首帧以发球击中（`serving = true`，触球高度 1.1 m），之后 `serving` 清零。*(tests/test_athlete.gd › test_serve_hold_and_contact)*
- [x] 活的场景里脚本控制的运动员按预测落点跑位并在球下落时挥拍，成功击中机器的回球。*(tests/test_athlete.gd › test_m1_loop)*
- [ ] 发球期间不能移动。*(not proven: 代码在 `_move()` 里归零输入，没有单独测试)*
- [ ] 挥拍期间移速降到 30% / 60%。*(not proven: 没有测试)*
- [ ] 真人能否在 1 分钟内不看说明完成发球并接起一次机器回球。*(not proven: 需要试玩，见 BRIEF)*

Covered in [shot-selection](../shot-selection/testing.md): 触球帧采样的方向如何变成球路。

## Playtest checks

1. 打开游戏，不读提示，试着发球并接一次机器回球；记录用时。
2. 跑向网前时按住 W 挥拍，打出的球路是你想要的吗？（方向采样与跑动方向耦合的手感）
3. 站着不动只按挥拍，再跑动中按挥拍，比较身体前倾和移动减速是否影响跑位。

## Metrics to watch

- 首次发球 + 首次接球用时，目标 < 60 s。
- "跑动中挥拍方向不符合预期"的次数，≥ 3/10 就要改采样规则。

## History

- 2026-11-29: criteria written.
