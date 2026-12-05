# HANDOFF · 双 Agent 交接板

> 项目：鲸海哨线（Gamejam2026）· Godot 4.7.2 · 水墨海战塔防
> 参与方：WorkBuddy（下称 **WB**）· DeepSeek Harness（下称 **DSH**）
> 用途：两个 Agent 共用这一个仓库时，知道对方在干什么、改到哪、下一步谁接。

---

## 0. 使用规则（动手前先读这 6 条）

1. 本文件**只追加**，不改别人写过的行；「当前状态」「占用」两节例外，谁持有谁改。
2. 动手前先在“占用”登记路径；完工或放弃时把该行标 ✅ 并补时间。
3. 一次交接不超过 5 行，写**事实**（文件、命令、结果），不写心路历程。
4. 细颗粒待办写 `docs/待办.md`，这里只放**跨 Agent** 的。
5. DSH 开工前先读 WB 当天的项目记忆：`.workbuddy/memory/<YYYY-MM-DD>.md`（只读，不要改）。
6. WB 有 `file-history` 自动回滚；DSH 改完关键文件先在这里记一条并留备份（`.bak` 或 `generated/` 快照），再让对方接手。

---

## 1. 当前状态

<!-- 持有者换手时整节重写；其他人不要动这一节 -->

- 时间：
- 持有者：WB / DSH（二选一）
- 在做：
- 下一步：
- 卡点：

---

## 2. 占用

| 路径 / 目录 | 持有者 | 开始 | 预计释放 | 状态 |
|---|---|---|---|---|
| 例：`scripts/game.gd` | DSH | 2026-11-30 20:45 | 21:30 | 进行中 |
| `audio/sfx/`、`scripts/sfx.gd`、`default_bus_layout.tres`、`project.godot` 的 autoload/audio 段、`unit.gd`/`enemy.gd` 开火处 | DSH | 2026-12-05 19:05 | 19:30 | ✅ 已释放 |

> 规则：同一路径同一时刻只能有一个持有者。释放时把「状态」改成 ✅，不要删行。

---

## 3. 跨 Agent 待办

- [ ] 例：WB 重画火箭图（去弓形）→ 产物放 `generated/ink_assets/` → DSH 接进场景
- [ ] 例：DSH 补 `scenes/` 新场景的 `.import`，WB 验收截图

---

## 4. 交接日志

<!-- 新的写在最上面；格式：时间 · 谁（一句话结论） -->

### 2026-12-05 19:35 · DSH

- 做了：敌方也出声。新增 `audio/sfx/enemy_cannon_1..2.wav`（炸弹船抛弹：木头闷响 + 更低更钝的炮身 + 抛射破空），`scripts/sfx.gd` 加 `enemy_cannon` 声部（-7dB、音高 0.93~1.04）；`enemy.gd` 的 `_bombard` 接上，弓手 `bow` 从 -6dB 提到 -4dB。
- 没做：近战（倭刀船 / 长枪兵）命中、敌人砸到基地仍无音效。
- 对方需知道：新整包在 `build/examin.exe`（19:35 工作区快照，含 WB 当时未提交的改动）；`project.godot` 里 `[audio]` 段被编辑器保存时去掉了，不影响——引擎默认就加载 `res://default_bus_layout.tres`，已实测总线仍是 Master + SFX。

### 2026-12-05 19:20 · DSH

- 做了：战斗音效落地。`audio/sfx/*.wav` 共 8 个（炮声 ×3 / 火矢 ×3 / 弓弦 ×2），由 `tools/make_sfx.py` 用 numpy 程序化合成（无第三方采样）；新增 `scripts/sfx.gd`（自动加载 `Sfx`）与 `default_bus_layout.tres`（Master 挂限幅器 + SFX 总线）；`unit.gd` 开火处分炮船/火箭船，`enemy.gd` 弓手接 `bow`。
- 没做：没动数值与关卡；没把新整包覆盖到根目录的 `examin.exe`/`examin.pck`（新整包只在 `build/examin.exe`，156MB pck）。
- 对方需知道：`Sfx` 音量/音高/最小间隔常量在 `scripts/sfx.gd` 顶部，嫌吵就调 `VOLUME`；要换成真实采样，直接替换 `audio/sfx/` 下同名文件即可，代码无需改。

### 2026-11-30 20:45 · DSH

- 做了：建立本交接板，未动任何代码 / 素材。
- 没做：`docs/待办.md` 里的条目照旧，未认领。
- 对方需知道：本节以下按时间倒序追加；DSH 只读 `.workbuddy/memory/`，不写。

---

## 5. 待确认

- Q（谁问 · 时间）：
  - A（谁答 · 时间）：

---

## 6. 红线

- 不碰 `.workbuddy/memory/`（WB 私有）、`~/.workbuddy/workbuddy.db`（WB 运行中，勿读写）。
- 不双方同时改同一文件；要改先到“占用”里抢。
- `examin.exe`、`examin.pck`、`.godot/`、`build/` 不纳入版本管理、不手改。
- 素材落 `generated/` 或 `assets/`，沿用现有子目录约定（`ships/`、`enemies/`、`ui/`、`fx/`）。
- `水墨素材.miora` 与 `水墨素材_assets/` 是配套的，别只动其中一个。
