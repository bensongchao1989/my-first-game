# 高点 High Point（暂定名）

[![CI](https://github.com/bensongchao1989/my-first-game/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

单机单打羽毛球，背后视角的 3D 街机体育游戏，Godot 4.7 + GDScript。触球高度和按住的方向决定球路：头顶才能杀、低点只能挑，时机越准球越快越准。
设计文档在 [`docs/GDD.md`](docs/GDD.md)，当前进度是 **M1 灰盒原型**：一个人 + 一个"发球机"（机器从落点把球回到你这边），没有对手移动，没有计分。

## 本地运行

```bash
godot --path .          # 直接运行主场景
godot --path . -e       # 在编辑器中打开
```

操作：`WASD` / 方向键 跑位，`Space` / `J` 挥拍。发球按住 `W` 短发、`S` 长发、不按平快；击球时按住 `W` 向网（杀 / 吊 / 放网 / 推）、`S` 向底线（高远 / 挑）、`A` / `D` 瞄左右。`R` 重置到发球。

左上角的调试面板显示上一拍的球路、触球高度、时机质量 q、预测落点和实际落点的误差。

## 测试

Godot 的退出码只反映脚本传给 `quit()` 的值，所以测试运行器自己统计失败并 `quit(1)`。

```bash
godot --headless --path . --import                                   # 新 clone 后先导入（.godot/ 不进 Git）
godot --headless --path . --script res://tests/test_runner.gd        # 物理、求解器、球路表、落点
godot --headless --path . --script res://tests/test_athlete.gd       # 运动员行为 + 整个 M1 回路（约 40 秒）
```

退出码 `0` 为通过，`1` 为失败（失败详情在 stderr）。

## CI

`.github/workflows/ci.yml` 在 ubuntu runner 上下载 Godot 4.7.2 Linux 版，执行和本地完全相同的导入与测试命令。push 到 `main` 和所有 PR 都会触发。

## 目录结构

```
project.godot                  项目配置（Input Map: move_* / swing / restart / pause）
scenes/main.tscn               主场景：相机、灯光、HUD（球场 / 球 / 运动员由脚本构建）
scripts/shuttle_physics.gd     羽毛球飞行数学：积分器、网和地面、落点预测、球路求解
scripts/shots.gd               球路表与击球：高度 × 方向 → 球路，目标落点反解初速
scripts/shuttle.gd             羽毛球节点：逐帧积分、落点圈、球影
scripts/athlete.gd             运动员：跑动限位、挥拍状态机、可达球体、时机质量
scripts/court.gd               灰盒球场与界内判定
scripts/main.gd                M1 回路：发球 → 机器回球 → 重置，调试 HUD
tests/test_runner.gd           逻辑测试
tests/test_athlete.gd          行为与回路测试（驱动真实输入）
docs/                          设计文档：GDD + 各功能 design / implementation / testing
```

## 许可

代码以 MIT 许可发布；可自由用于自己的项目。
