# 高点 — 进度与交接

**更新:** 2026-11-29 · 设计见 [GDD](GDD.md) · 命令见 [CLAUDE.md](../CLAUDE.md)

## 现在在哪

**M1 灰盒原型完成，经过两次作者试玩，可玩。** 三个核心功能（[shuttle-physics](features/shuttle-physics/design.md)、[shot-selection](features/shot-selection/design.md)、[athlete](features/athlete/design.md)）代码完整、状态 `in progress`，各有一半以上的验收标准已被无头测试证明。其余功能仍是 `idea`。

**已提交到分支 `m1-greybox`，PR [#1](https://github.com/bensongchao1989/my-first-game/pull/1) 已开、CI 通过，尚未合并到 `main`。** 两个提交：`feat(m1)` 代码 + 清理旧 2D 文件，`docs` 设计文档。合并后 `main` 才是羽毛球项目；在此之前本地工作区的分支就是 `m1-greybox`。

## 今天做了什么（2026-11-29，一次会话）

1. **设计文档 0.1 → 0.3**：讨论后定了 2.5D 背后视角、单键挥拍、MVP = 单场 vs AI 三档难度（D-001～D-006）。用离线模拟（二次阻力 k = 0.10）算出球路参考值，发现固定初速/仰角不可行 → 球路改为"目标落点 + 顶点"反解（D-005）。
2. **M1 代码**：`ShuttlePhysics`（积分 / 预测 / 求解）、`Shots`（球路表）、`Shuttle` / `Athlete` / `Court` 节点、`main.gd` 的"发球机"回路、调试 HUD、相机与灯光。旧的 2D 平台跳跃控制器删除。
3. **实现中改掉三处设计**：预测步长 1/30 → 物理步长；杀球仰角上限 0°（否则低点会解出向上挑的假杀球）；顶点目标 ≥ 触球高度 + 0.1 m。
4. **试玩 1**：A/D 左右镜像（相机朝 +Z，屏幕左 = 世界 +X）→ 移动与瞄准同改；"靠阴影很难判断球位置" → 加白色引导线（球影→球）、落点圈立柱、球影加大。
5. **试玩 2**："大概能够判断球的位置"。

## 验证状态（最后一次运行，全部通过）

| 检查 | 结果 |
|---|---|
| 编译检查（8 个脚本） | 0 坏 |
| `tests/test_runner.gd` 物理 / 求解器 / 球路表 | 75 / 75 |
| `tests/test_athlete.gd` 行为 + 整个 M1 回路 | 45 / 45 |
| 主场景 300 帧冒烟 | 0 错误 |
| 设计文档检查器 | 0 错误 0 警告 |
| CI（PR #1，ubuntu，Godot 4.7.2） | 通过，34 s：75 / 75 和 45 / 45，与本地一致 |

## 已知问题与待办

- **纵深可读性只到"大概"**：引导线有效，但 BRIEF 的 KEEP 标准（10 次机器回球 ≥ 7 次跑到圈里；不看说明 60 s 内发球并接起第一次回球）没有正式计数。下一个候选旋钮：相机再抬高（6 m / 俯角 30°），代价是更俯视。
- **方向在触球帧采样**：按住 W 跑向网时挥拍默认是"向网球"（吊 / 放 / 推），想挑高要先松 W 再按 S。手感未验证，≥ 3/10 次不符合预期就改规则（见 [athlete](features/athlete/design.md) Open questions）。
- 跳杀动画未做；"发球期间不能移动"和"挥拍期间减速"没有单独测试。
- 求解器一次约 10 ms，在击球帧；M2 的 AI 若每帧评估多种球路需要缓存或降迭代。
- 3D 角色美术路线（2D 精灵 Sprite3D vs 低模）要在 M2 结束前定。
- 落点圈立即显示并标示界内 / 外——让"放过界外球"没技术含量，可考虑过网后再显示。

## 下一步（按顺序）

1. **合并 PR #1** 到 `main`（或继续在 `m1-greybox` 上迭代，M2 开始前再合并）。
2. **正式试玩采数**（15 分钟）：不看说明发球 + 接起第一次回球的用时；10 次机器回球跑到圈里的次数。结果写进 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 的 RESULT，按 KEEP / KILL / RETUNE 决定。
3. 若 RETUNE 可读性：先只改相机（`scenes/main.tscn` → `Camera3D`），再试。
4. 若 KEEP：进 **M2**（GDD Milestones）——`ai-opponent`、`match-rules`、`camera`、`hud-and-flow`。每个先按 `game-docs` 流程写 `features/<slug>/design.md`（带数值），再写代码，再补 implementation / testing。AI 从 FSM 起步：预测落点跑位 → 可达时按高度和玩家位置选球路 → 回基底位；三档难度 = 反应延迟 / 移速 / 瞄准误差 / 选球智慧。

## 怎么继续

- 读 [GDD](GDD.md) 的 Pillars、Milestones、Feature index，再读三个 `design.md` 的 Open questions。
- 跑游戏 `godot --path .`；跑测试见 [CLAUDE.md](../CLAUDE.md)。
- 调参入口表在 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 末尾。
- GitHub 操作（push / `gh`）需要走本机代理：`HTTPS_PROXY=http://127.0.0.1:7897`。
