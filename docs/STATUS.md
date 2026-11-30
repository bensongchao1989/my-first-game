# 高点 — 进度与交接

**更新:** 2026-11-30 · 设计见 [GDD](GDD.md) · 命令见 [CLAUDE.md](../CLAUDE.md)

## 现在在哪

**M1 灰盒原型完成，经过两次作者试玩，可玩；正式采数还没做。** 三个核心功能（[shuttle-physics](features/shuttle-physics/design.md)、[shot-selection](features/shot-selection/design.md)、[athlete](features/athlete/design.md)）代码完整、状态 `in progress`，各有一半以上的验收标准已被无头测试证明。其余功能仍是 `idea`。

**PR [#1](https://github.com/bensongchao1989/my-first-game/pull/1) 已合并到 `main`（`9055694`），本地 `main` 已同步。** 当前在分支 `m1-playtest-counter`（从 `main` 开，已提交、**未推送、未开 PR**）：试玩采数计数器 + `.gitignore` + 文档更新。旧分支 `m1-greybox` 已完全并入 `main`，可删。

## 2026-11-30：收尾 + 采数工具

1. 确认 PR #1 已合并（之前 STATUS 写的"尚未合并"已过期），本地 `main` 快进到 `origin/main`。
2. `.gitignore` 加 `.claude/settings.local.json`。
3. **试玩采数计数器**（`scripts/main.gd`，HUD 第三块 `HUD/Playtest`）：按 BRIEF 的 KEEP 标准自动计数——首发接起用时（时钟从玩家第一次按键起）、每次机器回球 命中 / 挥空 / 没挥、界外球不计、每 10 次一组给 KEEP / RETUNE / KILL 判定；同样的行打到终端。**R 不清零**（玩家按 R 不会毁掉一次采数），重开游戏才清零。用法见 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 的"正式采数怎么做"。
4. `tests/test_athlete.gd` 在整回路测试里加了 18 个计数器断言（三种结局、首发计时、R 保留计数、三档判定）。

## 2026-11-29（一次会话）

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
| `tests/test_athlete.gd` 行为 + 整个 M1 回路 + 采数计数器 | 63 / 63 |
| 主场景 300 帧冒烟 | 0 错误 |
| 设计文档检查器 | 0 错误 0 警告 |
| 渲染一帧检查 HUD | 采数块三行在"发球"提示下、底部标题上，不与其他 HUD 重叠 |
| CI | PR #1 通过（ubuntu，Godot 4.7.2，75 / 75 和 45 / 45）。`m1-playtest-counter` 推送后 CI 应为 75 / 75 和 63 / 63 |

## 已知问题与待办

- **纵深可读性只到"大概"**：引导线有效，但 BRIEF 的 KEEP 标准（10 次机器回球 ≥ 7 次跑到圈里；不看说明 60 s 内发球并接起第一次回球）没有正式计数——计数器已就位，等一次 15 分钟的正式试玩（最好找没玩过的人）。下一个候选旋钮：相机再抬高（6 m / 俯角 30°），代价是更俯视。
- **方向在触球帧采样**：按住 W 跑向网时挥拍默认是"向网球"（吊 / 放 / 推），想挑高要先松 W 再按 S。手感未验证，≥ 3/10 次不符合预期就改规则（见 [athlete](features/athlete/design.md) Open questions）。
- 采数块盖住远场（自己的球落的半场）一小块，不影响玩家半场的落点圈；正式采数时建议顺手藏掉调试块（`hud_debug.visible = false`）。
- 跳杀动画未做；"发球期间不能移动"和"挥拍期间减速"没有单独测试。
- 求解器一次约 10 ms，在击球帧；M2 的 AI 若每帧评估多种球路需要缓存或降迭代。
- 3D 角色美术路线（2D 精灵 Sprite3D vs 低模）要在 M2 结束前定。
- 落点圈立即显示并标示界内 / 外——让"放过界外球"没技术含量，可考虑过网后再显示。

## 下一步（按顺序）

1. **推送 `m1-playtest-counter`，开 PR 合并**（CI 应为 75 / 75 和 63 / 63）。
2. **正式试玩采数（15 分钟）**：找一个没玩过的人；藏掉调试块；启动 `godot --path . 2>&1 | tee playtest.log`；把 HUD 第三块或 `grep PLAYTEST playtest.log` 抄进 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 的 RESULT，按 KEEP / KILL / RETUNE 决定。只有作者自己测也行，但要记下偏差。
3. 若 RETUNE 可读性：先只改相机（`scenes/main.tscn` → `Camera3D`），再试。
4. 若 KEEP：从 `main` 开 `m2-match`，进 **M2**（GDD Milestones）——先 `ai-opponent`（最低难度 FSM 起步：预测落点跑位 → 可达时按高度和玩家位置选球路 → 回基底位；三档难度 = 反应延迟 / 移速 / 瞄准误差 / 选球智慧），再 `match-rules`，再 `camera` + `hud-and-flow`。每个先按 `game-docs` 流程写 `features/<slug>/design.md`（带数值），再写代码，再补 implementation / testing。

## 怎么继续

- 读 [GDD](GDD.md) 的 Pillars、Milestones、Feature index，再读三个 `design.md` 的 Open questions。
- 跑游戏 `godot --path .`；跑测试见 [CLAUDE.md](../CLAUDE.md)。
- 调参入口表在 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 末尾。
- GitHub 操作（push / `gh`）需要走本机代理：`HTTPS_PROXY=http://127.0.0.1:7897`。
