# 高点 High Point（暂定名）— 游戏设计文档

**Version:** 0.3 · **Updated:** 2026-11-29 · [Features](#feature-index) · [Decisions](#decisions) · [Change log](#change-log)

## Summary

单机单打羽毛球，背后视角的 3D 街机体育游戏。玩家用方向键跑位、一个挥拍键击球；触球高度和按住的方向决定球路：头顶才能杀、低点只能挑，时机越准球越快越准。对手是三档难度的 AI，21 分每球得分，一局定胜负。好玩在于每一拍都在赌：抢高点杀下去是赢家，但被接回就露出空档；稳稳挑高争取回位时间，却把主动权让了出去。

| | |
|---|---|
| 类型和镜头 | 3D 体育街机（单打羽毛球）；固定背后视角，相机横向跟随玩家 30% |
| 受众 | 休闲到核心的体育游戏玩家；懂羽毛球更好，不必需；8+ |
| 平台和输入 | macOS 桌面单机（导出 .app）；键盘 WASD / 方向键移动，Space 或 J 挥拍，Esc 暂停；手柄后加 |
| 单局时长 | 一分 10–15 s [ASSUMPTION]，一局 21 分约 3–6 分钟；MVP 一局定胜负，三难度共 15–30 分钟 |
| 引擎 | Godot 4.7 · GDScript 静态类型 · GL Compatibility · 3D 场景（Node3D + Camera3D），M1 用基础几何体占位 |
| 范围 | 个人项目，小型发行，无截止日期 [ASSUMPTION]；先用 M1 原型验证纵深可读性和手感 |
| 参考 | 《超级羽毛球》（手游）：背后视角与四角跑动 · 《马里奥网球》：方向 + 单键的球路选择与时机 · 《皮卡丘排球》：极简击球时机带来的博弈 |

## Pillars

1. **高度即主动权。** 触球高度决定能打的球路：头顶才能杀，低点只能挑。它排除了"任意高度任意球路"，让抢高点成为每一拍的核心决策。
2. **时机决定质量。** 甜区正中才有力且准，早了软、晚了歪。它排除了"按了就完美"的自动击球。
3. **一眼看懂落点。** 背后视角的纵深靠落点圈和球影补足，击球后 0.1 s 内就能读到落点。它排除了"凭感觉猜球在哪"的设计。
4. **羽毛球的轨迹感。** 二次空气阻力：杀球初速极快但骤减，吊球陡落，高远球顶点悬停。它排除了抛物线球路和网球手感。
5. **易学难精。** 一个方向 + 一个挥拍键打完整场，深度来自线路选择和时机。它排除了多键位球路和连招。

## Core loop

```
读落点 → 跑位 → 挥拍时机 + 选方向 → 球路 → 对手回球（更高 / 更低的触球点）→ 回位 → 下一拍
```
- **秒级：** [shuttle-physics](features/shuttle-physics/design.md)、[athlete](features/athlete/design.md)、[shot-selection](features/shot-selection/design.md)：看圈、跑、按。
- **分钟级：** 一分（平均 3–8 拍 [ASSUMPTION]）；发球类型选择；关键分（局点 / 赛点）的处理。
- **整场与场间：** 21 分一局；MVP 没有局间进度，后期由锦标赛提供。

## 球场与坐标系

单打场地按真实尺寸，所有功能共用这一张表。

| 项 | 值 |
|---|---|
| 场地 | 13.4 m × 5.18 m，线宽 40 mm，压线算界内 |
| 坐标系 | 原点在场地中心地面；X 横向（±2.59），Y 向上，Z 纵深；网在 Z = 0；玩家半场 Z ∈ [−6.7, 0]，对手 [0, 6.7] |
| 球网 | 高 1.55 m，厚 0.04 m，宽 ±3.05 m |
| 前发球线 | 距网 1.98 m（MVP 不判发球区） |
| 基底位 | (0, 0, ∓3.0)：玩家 −3.0，对手 +3.0 |

## Feature index

| Feature | Status | Scope | Summary | Docs |
|---|---|---|---|---|
| shuttle-physics | in progress | MVP | 自写积分器：重力 + 二次阻力，网 / 地碰撞，落点预测，落点圈与球影 | [design](features/shuttle-physics/design.md) · [impl](features/shuttle-physics/implementation.md) · [testing](features/shuttle-physics/testing.md) |
| shot-selection | in progress | MVP | 触球高度 × 按住方向 → 7 种球路 + 3 种发球；按目标落点反解初速 | [design](features/shot-selection/design.md) · [impl](features/shot-selection/implementation.md) · [testing](features/shot-selection/testing.md) |
| athlete | in progress | MVP | 场地平面八向跑动、不可过网、挥拍三段状态机、可达球体与时机质量 | [design](features/athlete/design.md) · [impl](features/athlete/implementation.md) · [testing](features/athlete/testing.md) |
| ai-opponent | idea | MVP | 预测落点跑位；按触球高度和玩家位置选球路；三档难度 = 反应延迟 / 移速 / 瞄准误差 / 选球智慧 | — |
| match-rules | idea | MVP | 21 分每球得分，净胜 2 分，30 分封顶；得分方发球；界内 / 界外 / 触网判分；一局定胜负 | — |
| camera | idea | MVP | 固定背后机位 (0, 5.2, −9.0)，俯角 25°，FOV 50°，横向跟随玩家 30%（M1 试渲染调出来的值） | — |
| hud-and-flow | idea | MVP | 比分、发球方指示、得分提示；标题（难度选择）→ 比赛 ⇄ 暂停 → 结果 | — |
| game-feel | idea | MVP | 击球 hit-stop、杀球镜头微震、球拖尾、得分文字、局点慢动作、音效 | — |
| tournament | idea | later | 8 人晋级锦标赛，对手逐轮变强，进度存档 | — |
| local-2p | idea | later | 同一键盘本地双人对打 | — |
| training | idea | later | 落点靶、连击挑战等练习模式 | — |
| characters | idea | later | 角色属性差异（速度型 / 力量型），可选角色 | — |
| gamepad | idea | later | 手柄支持，摇杆瞄准 | — |
| doubles | idea | later | 双打：每方两人，轮转站位；范围风险大 | — |

## Milestones

1. **M1，灰盒核心循环：** shuttle-physics、athlete、shot-selection。场上只有一个运动员和一个发球机，没有对手。完成标准：从参考触球点打出的 10 种球路（含 3 种发球）落点都在目标区内（无头测试）；键盘能跑动、挥拍、发球；落点圈与实际落点误差 < 0.1 m；60 fps；现有 CI 通过。
2. **M2，能打完一场：** + ai-opponent、match-rules、camera、hud-and-flow。完成标准：对三档难度各能赢一场、输一场；计分与发球轮换正确（无头测试）；比赛结束 → 结果画面 → 可再来一局。
3. **M3，手感与发布：** + game-feel、标题 / 暂停 / 结果打磨、音效。完成标准：导出的 macOS .app 独立运行；3 人试玩无 SCRIPT ERROR；杀球回球率在中难度落在 30–50%。

## Screens and flow

Boot → Title（开始 / 难度 / 退出）→ Match ⇄ Pause（继续 / 重开 / 退出）→ Result（比分 / 再来一局 / 回标题）→ Title

## Direction

- **美术：** M1 全部几何占位：球场绿 + 白线、半透明网、胶囊角色、白色羽毛球。M2 之前决定角色走 2D 精灵（Sprite3D 招牌）还是低模 3D。落点圈是屏幕上对比度最高的元素：界内绿、界外红。
- **手感：** 击球 hit-stop 0–50 ms（杀球 50，普通 15）；杀球镜头微震；羽毛球拖尾；得分弹出文字；局点 / 赛点 0.5 s 慢动作。
- **音频：** M3 加入：击球三种（杀 / 普通 / 网前）、球鞋摩擦、得分提示、观众环境音。

## Decisions

| ID | Date | Decision | Alternatives considered | Why | Affects |
|---|---|---|---|---|---|
| D-001 | 2026-11-29 | 2.5D 背后视角：3D 物理 + 固定背后相机 | 2D 横版侧视；全 3D 转播视角 | 更接近真实羽毛球的四角跑动与线路选择；玩家选定 | 全部功能 |
| D-002 | 2026-11-29 | 方向 + 单键挥拍 | 多键位分球路；单键全自动 | 易学且有表达力，键盘友好；玩家选定 | [shot-selection](features/shot-selection/design.md), [athlete](features/athlete/design.md) |
| D-003 | 2026-11-29 | MVP = 单场 vs AI，三档难度 | + 本地双人；+ 锦标赛 | 先把核心循环做对；玩家选定 | ai-opponent, match-rules |
| D-004 | 2026-11-29 | 杀球与吊球不设独立按键，由触球高度区分（≥ 2.0 m 杀，肩部吊） | 第二个杀球键；长按蓄力 | 守住"单键"承诺；抢高点 = 能杀，直接服务支柱 1 | [shot-selection](features/shot-selection/design.md) |
| D-005 | 2026-11-29 | 球路由"目标落点 + 顶点高度"在击球瞬间反解，不用固定初速 / 仰角 | 固定 (v0, θ) 参数表；固定方位角瞄准 | 离线模拟：固定参数下触球点一变落点就跑，方位角 15° 就出界 | [shot-selection](features/shot-selection/design.md), [shuttle-physics](features/shuttle-physics/design.md) |
| D-006 | 2026-11-29 | 羽毛球用自写积分器（半隐式欧拉，60 Hz），不用 RigidBody3D | RigidBody3D + 阻尼 | 可确定、可无头测试；落点预测和物理用同一套代码 | [shuttle-physics](features/shuttle-physics/design.md) |

## Open questions

- **Assumptions to confirm:** 单打；键盘操作（手柄后加）；无手动跳跃；21 分一局定胜负；不判发球区；落点圈立即显示并标示界内 / 外；相机机位 (0, 5.2, −9.0)、俯角 25°、横向跟随 30%；手感数值（hit-stop 杀 50 / 普通 15 ms，慢动作 0.5 s）；暂定名《高点》；无截止日期；每分 10–15 s、平均 3–8 拍。
- **Risks:**
  - 纵深可读性：背后视角下判断球落在哪里可能仍很难。M1 原型只测这一点：10 次吊球 / 放网，不熟悉的人能跑到几次？目标 ≥ 7。**2026-11-29 两次作者试玩：**只有球影时"很难判断"；加引导线 + 落点立柱 + 加大球影后"大概能判断"。正式计数未做；下一个旋钮是相机抬高。
  - 杀球太强：后场杀球 0.58 s 到达，基底位到边角 3.2 m 需 0.46 s + 反应。M2 看"杀球回球率"，中难度目标 30–50%；调移速、杀球初速、落点圈延迟。
  - W/S 同时是移动和球路方向：跑动中挥拍可能总打出"向网"的球。M1 专门测试按住 W 跑动中挥拍的手感；不行就改为按键瞬间采样方向。
  - 3D 角色与动画资产：M2 之前决定美术路线，否则 M3 手感无从谈起。
  - 范围：2.5D 比 2D 多出相机、可读性、3D 资产三块工作。守住 M1 只做"一个人 + 一个球"。

## Game-level acceptance

- 首次玩家不看说明，1 分钟内能发球并完成一次往返。
- M1 设备（Intel Mac）稳定 60 fps。

## Change log

**0.1 (2026-11-29):** first draft. 从 my-first-game 的 2D 平台跳跃起步项目转向羽毛球；shuttle-physics、shot-selection、athlete 三个核心功能设计完成；D-001 到 D-006。
**0.2 (2026-11-29):** M1 灰盒代码落地：三个核心功能 in progress，各有 implementation / testing；相机按试渲染改为 (0, 5.2, −9.0) 俯角 25°；预测步长改为物理步长、杀球仰角上限 0°、顶点最小上升 0.1 m（各 design.md History）。
**0.3 (2026-11-29):** 首次试玩：修正 A/D 左右镜像（相机朝 +Z，屏幕左 = +X；移动与瞄准同改）；针对"靠阴影难判断球位置"加引导线、落点立柱、加大球影（shuttle-physics 规则 6–8）。
