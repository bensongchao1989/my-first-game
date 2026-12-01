# 高点 — 进度与交接

**更新:** 2026-12-01 · 设计见 [GDD](GDD.md) · 命令见 [CLAUDE.md](../CLAUDE.md)

## 现在在哪

**M1 灰盒原型完成，经过两次作者试玩，可玩；正式采数还没做。** 三个核心功能（[shuttle-physics](features/shuttle-physics/design.md)、[shot-selection](features/shot-selection/design.md)、[athlete](features/athlete/design.md)）代码完整、状态 `in progress`，各有一半以上的验收标准已被无头测试证明。其余功能仍是 `idea`。

**PR [#1](https://github.com/bensongchao1989/my-first-game/pull/1) 已合并到 `main`（`9055694`），本地 `main` 已同步。** 分支 `m1-playtest-counter`（从 `main` 开，已提交、**未推送、未开 PR**）：试玩采数计数器 + `.gitignore` + 文档更新。旧分支 `m1-greybox` 已完全并入 `main`，可删。

**当前在分支 `proto-side-view`（从 `m1-playtest-counter` 开，未提交）：场边视角原型，等试玩出 RESULT。** 背后视角的两个问题——上手难度（M1 BRIEF 的纵深可读性只到"大概"）和本地双人只能分屏——用只改一个变量的办法验证：**机位**。透视相机放到边线正中线外 11 m、高 5 m（裁判椅的位置，正对网），两个半场完全对称，场地是铺在地面上的二维平面（近宽远窄），网在正中是一道竖线，落点圈直接落在平面上；M1 的全部规则（八向跑动、触球高度 × 方向、左右瞄准、机器随机回球）不变，只有输入到世界的映射随机位变了，再加第二个运动员。物理 / 球路表 / 场地 / 球 / `test_runner` 与 `main` 完全一致。问题、KEEP / KILL 标准、对照试玩步骤见 [prototypes/side-view/BRIEF.md](../prototypes/side-view/BRIEF.md)。**这是 GDD D-001 的反面假设**；GDD 和 feature 文档故意没改，KEEP 后再写 D-007、改支柱 3 和 camera 条目、定最终走纯 2D 节点树还是留 3D；KILL 就删分支，`main` 不受影响。

## 2026-12-01：场边视角原型（方案 B）

1. 用户选定的方向：上手难度大 + 不适合双人对打 → 横版。四个方案（纯 2D 重写 / 3D 侧视 / 侧视留纵深 / 双模式）里选了 **B：3D 侧视**，第一版**不加跳跃**。
2. 机位迭代了四版，每版都渲帧看过：① 纯侧视（相机贴着场地中线、锁 x = 0、只剩左右跑、场地画成截面地带）——用户否决，它把横向瞄准整个砍掉了，教训是那一版必须关掉机器的横向瞄准；② 正交俯视 45°（场地平面展开、落点可见）——用户觉得不够逼真；③ 偏向一侧 13° 的角落透视机位（用户："视角能否再逼真一些，类似我在场边看球的视角"）——网能看成一个面、最像坐在场边，但用户指出 P2 的半场离镜头远、看起来小约 15%，**对蓝方不公平**；④ **正对网的透视机位**（裁判椅位置），两边完全对称。几何上是二选一：相机离开网的中线才能把网看成一个面，但必然让一边更近；2P 公平优先。M1 的全部 2D 场上规则在 ② 就恢复了，③④ 只动相机。候选里"更近更低（8 m / 3 m）"最有沉浸感但两条底线出画面，不能用。
3. 代码（`proto-side-view`）：
   - `scenes/main.tscn`：`Camera3D` → 透视，(−11, 5, 0)，俯角 −0.349（≈ −20°）、正对网（`rotation.y = −1.5708`），fov 45。两个半场完全对称，整个场地在画面里，远边线高远球顶点在顶部提示之下。提示文案改双人键位；"P1：xxx" 大字提示上移到调试块之下。
   - `scripts/main.gd` 的 `_ready()`：2P 下调试块也隐藏（它在左上角，压的是 P1 那侧的远端后场和高远球弧线，是另一个方向的不对称），两边都没有 HUD 压场；1P 下照常显示。`test_2p_loop` 断言两块都隐藏，`test_m1_loop` 断言两块都显示。
   - `scripts/athlete.gd`：`player` 导出（1 = `move_*` / `swing`，2 = `p2_*`）；八向移动恢复，映射按屏幕方向：**屏幕右 = 世界 +Z、屏幕上 = 世界 +X，两人相同，不乘 side**；击球方向随机位换算：朝网 = 球路表的 W、离网 = S（`toward = iv.x × side`），W / S 瞄左右（`aim = ±1` 按 `iv.y × side`）；P2 蓝色胶囊；身体朝网倾。
   - `scripts/main.gd`：去掉相机跟随；`two_player` 开关（测试在 `add_child` 前设）；`_add_athlete()` 建两人，`contacted` 用 `.bind()` 带上是谁；发球方轮换（得分方发球）；`score` + `_point(winner, text)`；2P 下采数块隐藏；机器回球保留随机横向瞄准。
   - `project.godot`：`move_*` 去掉方向键绑定（否则 ←/→ 同时动 P1 和 P2）；加 `p2_left / p2_right / p2_forward / p2_back`（方向键）、`p2_swing`（Enter、小键盘 0）。
   - `scripts/court.gd`：与 `main` 完全一致（平面场地 + 立着的网在这个机位下本来就能看见）。
   - `tests/test_athlete.gd`：移动 / 夹紧改按新映射（D 朝网、W 去远边线、S 回近边线，P2 段同）；新增 `test_contact_directions`（P1 / P2 各按住朝网、离网、远边、近边键触球，断言 `forward / back / aim`）；`_move_toward` 看 x 和 z；1P 回路测试设 `two_player = false`，短发球改 D；新增 `test_2p_loop`（P1 发球得分 → 得分方发球 → P2 持 ← 在 1.5 m 打出吊球 → P2 得分并发球 → 短发球 → 比分牌）。
4. 渲帧检查（临时脚本已删）：正对网的场边透视下红蓝两人一样大、镜像站位，场地是对称的梯形（近宽远窄），网是正中的一道白线，落点圈椭圆落在平面上，P2 能按方向键跑到落点接起高远，两条底线都在画面里；2P 下只剩顶部提示、居中击球提示和底部比分，不压场地。角落机位（不对称）、更近更低（裁掉底线）两个候选也渲过，见 BRIEF。
5. 踩过的坑：第一次重写 `_ready()` 漏了 `shuttle.landed` 的连接，27 个失败同一根因。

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

## 验证状态（最后一次运行，`proto-side-view`，全部通过）

| 检查 | 结果 |
|---|---|
| 编译检查（8 个脚本） | 0 坏 |
| `tests/test_runner.gd` 物理 / 求解器 / 球路表 | 75 / 75（未改） |
| `tests/test_athlete.gd` 行为 + 1P 回路 + 采数计数器 + 2P 回路 | 96 / 96（`main` 上 63；+33 来自平面移动 / P2 段、`test_contact_directions`、`test_2p_loop`） |
| 主场景 300 帧冒烟 | 0 错误 |
| 渲染一帧检查 | 场边透视（正对网）：两边对称、场地全在画面里、近宽远窄、落点圈在平面上可读；2P 下无 HUD 压场，1P 下四块都在场地之上 |
| 设计文档检查器 | 见下方（GDD / feature 文档在本分支未改） |
| CI | PR #1 通过（ubuntu，Godot 4.7.2，75 / 75 和 45 / 45）。`m1-playtest-counter` 推送后 CI 应为 75 / 75 和 63 / 63；`proto-side-view` 推送后应为 75 / 75 和 96 / 96 |

## 已知问题与待办

- **纵深可读性只到"大概"**：引导线有效，但 BRIEF 的 KEEP 标准（10 次机器回球 ≥ 7 次跑到圈里；不看说明 60 s 内发球并接起第一次回球）没有正式计数——计数器已就位，等一次 15 分钟的正式试玩（最好找没玩过的人）。下一个候选旋钮：相机再抬高（6 m / 俯角 30°），代价是更俯视。
- **方向在触球帧采样**：按住 W 跑向网时挥拍默认是"向网球"（吊 / 放 / 推），想挑高要先松 W 再按 S。手感未验证，≥ 3/10 次不符合预期就改规则（见 [athlete](features/athlete/design.md) Open questions）。
- 采数块盖住远场（自己的球落的半场）一小块，不影响玩家半场的落点圈；正式采数时建议顺手藏掉调试块（`hud_debug.visible = false`）。
- 跳杀动画未做；"发球期间不能移动"和"挥拍期间减速"没有单独测试。
- 求解器一次约 10 ms，在击球帧；M2 的 AI 若每帧评估多种球路需要缓存或降迭代。
- 3D 角色美术路线（2D 精灵 Sprite3D vs 低模）要在 M2 结束前定。
- 落点圈立即显示并标示界内 / 外——让"放过界外球"没技术含量，可考虑过网后再显示。

## 下一步（按顺序）

0. **场边视角原型出 RESULT**（在 `proto-side-view`）：按 [prototypes/side-view/BRIEF.md](../prototypes/side-view/BRIEF.md) 的"对照试玩怎么做"——同一个人 `main` 背后视角 15 分钟、本分支场边视角 15 分钟，再两人打 5 分钟；把数字和感受写进 RESULT，KEEP / KILL / RETUNE。KEEP 才写 GDD 0.4（D-007、支柱 3 改写、camera 条目、`local-2p` 提前）并定纯 2D 节点树还是留 3D；KILL 删分支回到下面的 1–4。
1. **推送 `m1-playtest-counter`，开 PR 合并**（CI 应为 75 / 75 和 63 / 63）。
2. **正式试玩采数（15 分钟）**：找一个没玩过的人；藏掉调试块；启动 `godot --path . 2>&1 | tee playtest.log`；把 HUD 第三块或 `grep PLAYTEST playtest.log` 抄进 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 的 RESULT，按 KEEP / KILL / RETUNE 决定。只有作者自己测也行，但要记下偏差。
3. 若 RETUNE 可读性：先只改相机（`scenes/main.tscn` → `Camera3D`），再试。
4. 若 KEEP：从 `main` 开 `m2-match`，进 **M2**（GDD Milestones）——先 `ai-opponent`（最低难度 FSM 起步：预测落点跑位 → 可达时按高度和玩家位置选球路 → 回基底位；三档难度 = 反应延迟 / 移速 / 瞄准误差 / 选球智慧），再 `match-rules`，再 `camera` + `hud-and-flow`。每个先按 `game-docs` 流程写 `features/<slug>/design.md`（带数值），再写代码，再补 implementation / testing。

## 怎么继续

- 读 [GDD](GDD.md) 的 Pillars、Milestones、Feature index，再读三个 `design.md` 的 Open questions。
- 跑游戏 `godot --path .`；跑测试见 [CLAUDE.md](../CLAUDE.md)。
- 调参入口表在 [BRIEF](../prototypes/m1-core-loop/BRIEF.md) 末尾。
- GitHub 操作（push / `gh`）需要走本机代理：`HTTPS_PROXY=http://127.0.0.1:7897`。
