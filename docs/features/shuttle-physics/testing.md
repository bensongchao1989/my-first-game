# 羽毛球物理：testing

**Updated:** 2026-11-29 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] 每物理帧调 `step()` N 次，落点与 `simulate()` 一次积分的结果一致（误差 < 1e-4 m），触网标志一致。*(tests/test_runner.gd › test_step_matches_simulate)*
- [x] 自由下落的球趋近终端速度 9.9 m/s（±0.15）。*(tests/test_runner.gd › test_terminal_velocity)*
- [x] 用物理步长预测的落点与实际落点误差为 0（< 1e-4 m）。*(tests/test_runner.gd › test_predict_landing_matches_actual)*
- [x] 从 1.2 m 高打出的平抽触网，且落在击球方半场。*(tests/test_runner.gd › test_net_hit_stays_on_hitter_side)*
- [x] 从 2.3 m 高打出的高球过网，落在对方半场。*(tests/test_runner.gd › test_clean_pass_over_net)*
- [x] 10 种球路从参考触球点求解后，落点距目标 < 0.05 m、不触网、顶点在目标 ±0.08 m（求解器依赖本功能的积分器）。*(tests/test_runner.gd › test_every_shot_lands_in_target)*
- [x] 一次 clear 求解 < 40 ms（实测 10.2 ms）。*(tests/test_runner.gd › test_solver_cost)*
- [x] M1 回路中发球落地的实际落点与预测落点误差 < 0.001 m（活的 `Shuttle` 节点）。*(tests/test_athlete.gd › test_m1_loop)*
- [x] 球在发球前处于 HELD、发出后 FLYING、落地后 LANDED。*(tests/test_athlete.gd › test_serve_hold_and_contact, test_m1_loop)*
- [x] 落点圈 + 立柱、球影 + 引导线在 3D 画面中可见，远端落点越过网可辨。*(manual check 2026-11-29: macOS, Movie Maker 渲染 160 帧 1152×648, 相机 (0, 5.2, −9.0)；看第 45 / 140 帧)*
- [x] 加引导线后作者本人"大概能够判断球的位置"。*(manual check 2026-11-29: 作者第二次试玩口头反馈；第一次只有球影时"很难判断")*
- [ ] 10 次机器回球 ≥ 7 次能在球落地前跑到落点圈里。*(not proven: 未做正式计数，见 BRIEF)*
- [ ] 触网后停在网顶的"死球"判定（0.5 s 内 |v| < 0.5 m/s）。*(not implemented: M1 未遇到该情况)*
- [ ] 球影不透明度随高度变化。*(not proven: 视觉上看到球影存在，未逐高度核对)*

Covered in [shot-selection](../shot-selection/testing.md): 球路求解的落点 / 顶点 / 过网约束。

## Playtest checks

1. 运行 `godot --path .`，发球后看远端绿色落点圈：能否在球过网前判断它落在对方半场的深度？记录 10 次能看清几次。
2. 机器回球时，看自己半场的圈 + 球影：能否在球到达前跑到圈里？记录 10 次成功几次（BRIEF 的 keep 信号）。
3. 杀球时（头顶高度按 W）球是否看得清；看不清则 VISUAL_SCALE 再加。

## Metrics to watch

- 落点圈可读率（跑到圈里的比例），目标 ≥ 7/10。
- 预测误差应始终 ≈ 0；若不为 0 说明有人改了积分器而没有同步预测。

## History

- 2026-11-29: criteria written.
