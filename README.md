# My First Game

[![CI](https://github.com/bensongchao1989/my-first-game/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

Godot 4.7 起步项目：一个最小可运行的平台跳跃场景，带无头测试和 GitHub Actions，用来打通
「本地开发 → 推送 → CI」的流水线。游戏内容从 `scenes/main.tscn` 开始。

## 本地运行

```bash
godot --path .          # 直接运行主场景
godot --path . -e       # 在编辑器中打开
```

操作：`A / D` 或 `← / →` 移动，`Space` 跳跃。

## 测试

Godot 的退出码只反映脚本传给 `quit()` 的值，所以测试运行器自己统计失败并 `quit(1)`。

```bash
godot --headless --path . --import                                   # 新 clone 后先导入（.godot/ 不进 Git）
godot --headless --path . --script res://tests/test_runner.gd        # 场景 / 脚本级测试
godot --headless --path . --script res://tests/test_character_controller.gd -- res://scenes/player.tscn
                                                                     # 控制器行为测试：落地、跳跃、跑动、停步
```

退出码 `0` 为通过，`1` 为失败（失败详情在 stderr）。新增测试写在 `tests/test_runner.gd`，格式是
`func test_<name>() -> bool` 并加入 `TESTS` 列表。

## CI

`.github/workflows/ci.yml` 在 ubuntu runner 上下载 Godot 4.7.2 Linux 版，执行和本地完全相同的导入与测试命令。
push 到 `main` 和所有 PR 都会触发。

## 目录结构

```
project.godot                  项目配置（含 Input Map: jump / move_left / move_right）
scenes/main.tscn               主场景：地面 + 玩家 + 提示文字
scenes/player.tscn             玩家场景（CharacterBody2D）
scripts/player.gd              平台跳跃控制器
tests/test_runner.gd           项目测试运行器
tests/test_character_controller.gd   控制器无头行为测试（来自 awesome-gamedev-agent-skills）
```

## 许可

代码以 MIT 许可发布；可自由用于自己的项目。
