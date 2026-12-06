<a href="https://2026gamejam.osgame.org/"><img src="https://atompie.osgame.org/api/v1/promotions/9/revisions/14/image?file_id=2963" alt="2026 开源游戏开发大赛" width="100%" /></a>
# 水寨夜战 · Ming Naval Tower Defense

**引擎版本：Godot v4.7**（实际使用 Godot v4.7.2 stable，GDScript / GL Compatibility）
**兼容平台：Dora SSR v1.10.2**（通过 `GodotNode` 在 Dora 中运行，入口见根目录 `init.lua`）

[![Engine](https://img.shields.io/badge/Engine-Godot%204.7.2%20%2B%20Dora%20SSR%201.10.2-478cbf)](https://godotengine.org/)
[![Code License](https://img.shields.io/badge/License-AGPL--3.0--only-663399)](LICENSE)
[![Assets License](https://img.shields.io/badge/Assets-CC%20BY%204.0-d97706)](LICENSES/CC-BY-4.0.txt)

> 2026 开源游戏开发大赛参赛作品。三关一条线：**海战迎敌 → 守城堵路 → 出城反推**。
> 引擎：Godot 4.7.2（GDScript，GL Compatibility），并通过 **Dora SSR 1.10.2 的 GodotNode** 在 Dora 平台内运行。

---

## 一、游戏介绍

**《水寨夜战》** 是一款六边形格子上的明代水寨攻防游戏。核心规则一句话：**兵不只是火力，兵本身就是墙**——摆在哪里，敌人就从别处绕；把路彻底堵死，敌人会转去砸墙。

三关共用一套操作与寻路规则，关卡之间连续推进：

| 关卡 | 主题 | 时长 | 玩法核心 | 敌人 |
|---|---|---|---|---|
| 第一关 · 水寨夜战 | 海战：倭船来袭 | 15 分钟 | 放船挡水路，守住寨门；13:00 后援军接防 | 倭刀船 / 冲锋船 / 炸弹船 |
| 第二关 · 三桥渡河 | 守城：敌人进犯 | 12 分钟 | 造路迷宫：摆兵改路线，敌人从上、右、下三路来 | 浪人 / 长枪兵 / 弓箭手 |
| 第三关 · 反推滩头 | 反推：打掉有生力量 | 12 分钟 | **士气通关**：开局 60，杀敌 +2，漏怪 −12，低于 55 判负 | 同上（更弱） |

三关之间穿插《桥洞里有明天》的视觉小说章节（素材站图片 + 音效），通关后播放终章。

![水寨夜战实机画面](.dora/banner.png)

**与赛题「守 · 望」的关联**：守的是永昌堡的水门与城门，望的是四百年后仍在的河与桥；玩法上「守住路」与叙事上「守住家」是同一件事。

## 二、操作说明

### 启动与退出

1. 从 [Releases](../../releases) 下载 `ShuiZhaiYeZhan-Windows-x64.zip`，解压到任意目录；
2. 双击 `ShuiZhaiYeZhan.exe` 启动（首次启动会先出现加载页）；
3. 退出：主菜单选「退出游戏」，或直接关闭窗口。游戏中按 `Esc` 返回菜单。

源码运行：安装 Godot **4.7.2**，用编辑器导入根目录 `project.godot`，按 `F5`。

### 在 Dora SSR 中运行（Dora 兼容版）

本工程同时是一个 **Dora 兼容工程**：根目录的 `init.lua` 会用 Dora SSR 的 `GodotNode` 加载导出的游戏包。

1. 安装 **Dora SSR 1.10.2**（内置 Godot 4.7.2 运行时）；
2. 取得 Dora 评审包 `ShuiZhaiYeZhan-Dora.zip`（[Releases](../../releases)），解压后目录里是 `init.lua` + `ShuiZhaiYeZhan.pck`；
3. 把该目录放进 Dora 工作区，或用 CLI 运行：

```bash
Dora cli run -p /path/to/ShuiZhaiYeZhan-Dora
```

`init.lua` 的核心就三行：

```lua
local Dora = require("Dora")
local node = Dora.GodotNode("ShuiZhaiYeZhan.pck", "", 1280, 720, 3)
node:addTo(Dora.Director.ui)
```

> 已在 Dora SSR 1.10.2 实测：`sendPointer` + `sendKey("Space")` 注入后，剧情从 1/13 翻到 2/13，鼠标与键盘事件都能进入 Godot 运行时。

### 按键与鼠标

| 操作 | 鼠标 / 键盘 | 说明 |
|---|---|---|
| 放置单位 | 按住左侧兵种按钮 → 拖到空格 → 松手 | 粮草或指挥点不足时按钮变暗 |
| 取消放置 | 右键 / `Esc` | 回到普通状态 |
| 选择单位 | 左键点击己方单位 | 高亮显示可移动范围 |
| 移动单位 | 选中后左键点目标格 | 每格消耗指挥点；移动途中仍可开火 |
| 查看敌人路线 | `P` | 显示 / 隐藏路线 |
| 格子编号 | `H` | 显示 / 隐藏 A1 式坐标，便于反馈问题 |
| 重开本局 | `R` | 重新开始当前关卡 |
| 全屏切换 | `F11` | 窗口 / 全屏 |
| 剧情翻页 | 左键 / 空格 / 回车 | 最后一页自动结束 |
| 跳过剧情 | `Esc` | 跳过整段 |
| 开发者面板 | `G` + `J` 同时按 | 跳关、加资源、时间倍率等（正式版可用） |

## 三、开源协议

| 范围 | 许可 | 说明 |
|---|---|---|
| 项目原创代码（`scripts/`、`scenes/`、`shaders/`、`tools/`、`init.lua`） | **AGPL-3.0-only**，全文见 [LICENSE](LICENSE) | 强 copyleft：分发修改版需同样以 AGPL-3.0 开源，并提供完整源码 |
| 团队原创非代码资产（`art/`、`assets/ships/`、`assets/ui/`、`opening/`、`ui/` 等本组制作或 AI 生成后人工修改的图片与音频） | **CC BY 4.0**，全文见 [LICENSES/CC-BY-4.0.txt](LICENSES/CC-BY-4.0.txt) | 署名「水寨夜战制作组」，可再分发与改编 |
| 第三方字体、第三方素材 | 各自原许可（OFL 1.1 等），见下文与 [LICENSES/](LICENSES/) | 不适用上面的 AGPL / CC BY |

署名方式：`水寨夜战制作组（月挣零、潮汐亚龙、Platelet、A蝶引梅香、GJ、Чэнь Цзяле）`。

## 四、第三方素材与组件

| 名称 | 来源 | 许可 | 用途 |
|---|---|---|---|
| Godot Engine 4.7.2 | <https://godotengine.org/> | MIT | 游戏引擎（Dora 内置运行时同版本） |
| Dora SSR 1.10.2 | <https://github.com/IppClub/Dora-SSR> | MIT | 兼容运行平台（`GodotNode` 加载本工程） |
| Noto Serif SC（思源宋体，可变字重） | Google Fonts / Adobe | SIL OFL 1.1，全文见 [LICENSES/NotoSerifSC-OFL.txt](LICENSES/NotoSerifSC-OFL.txt) | 界面、剧情、标题字体 |
| Zhi Mang Xing（志莽行书） | Google Fonts | SIL OFL 1.1，全文见 [LICENSES/ZhiMangXing-OFL.txt](LICENSES/ZhiMangXing-OFL.txt) | 游戏内剧情字幕手写体 |
| 剧情图片与音效（`art/vn/`、`audio/vn/`） | 赛事素材站提供（WorkBuddy 素材展示） | 按素材站授权用于本参赛作品 | 序章与三关章节剧情、剧情音效 |
| 背景音乐（`audio/bgm/`） | 本项目用 YuE2 Studio 生成 | 与代码同项目分发，CC BY 4.0 | 主菜单 / 三关 / 过场 |
| 战斗音效（`audio/sfx/`） | 本项目生成 | CC BY 4.0 | 开炮、火矢、弓弦 |
| 水墨插画、陆战单位、徽章图标（`art/`、`assets/ui/emblem_*`） | 本项目用 Qwen-Image 生成后人工处理 | CC BY 4.0 | 序章插画、单位立绘、选兵按钮 |

**赛前已有内容说明**：本仓库起源于团队早期的六边形海战原型（三船、字幕、寻路），赛题公布后重做了关卡结构、数值、寻路预览、剧情与 UI；`HANDOFF.md` 与 `docs/` 保留了早期记录。

**第三方素材占比**：图片与音效中约 40% 来自素材站，其余为项目内生成；代码 100% 自写（AI 辅助）。未达 50% 的第三方占比门槛，正常参评最佳视听奖。

## 五、AIGC 声明

| 工具 / 模型 | 使用范围 | 人工修改与核对 |
|---|---|---|
| Qwen-Image（千问生图，本地 ComfyUI） | 序章七张水墨插画、陆战单位立绘、选兵徽章、主菜单背景 | 逐张筛选、去底、统一纸色、裁进六边形、缩放；不合用的重画 |
| YuE2 Studio（纯音乐生成） | 五首国风背景音乐 | 按叙事弧选曲、裁剪、统一响度，接入交叉淡入淡出 |
| DeepSeek / Codex 类代码模型 | GDScript、工具脚本、文档与 README 草稿 | 逐行审阅，全部经无头自动测试与实机试玩验证 |
| 视觉小说脚本《桥洞里有明天》 | 剧情文案底稿 | 按三关节奏压缩改写，台词人工校核 |

未使用 AI 生成真人肖像、未使用未经授权的第三方素材。所有 AI 生成内容均在人工调整后才进入游戏。

## 六、开发日志

- [01｜从「6:06 破城」到「剩 40 血」：我们怎么用自动试玩调三关数值](docs/devlog/01_数值与自动试玩.md)
- [02｜界面说「多走 8 格」，实际只有 1 格：一个预览 bug 的复盘](docs/devlog/02_寻路预览一致性.md)
- [03｜把四百年前的桥洞搬进塔防：剧本、素材和配乐是怎么接进去的](docs/devlog/03_叙事与视听.md)

## 七、目录结构

```
art/          本项目制作的美术（序章插画、陆战单位、徽章）
assets/       原工程素材（地图底图、船图、UI、特效）
audio/        背景音乐（bgm/）、剧情音效（vn/）、战斗音效（sfx/）
docs/         设计文档、开发日志、CI 说明、赛事横幅
fonts/        思源宋体、志莽行书及其 OFL 许可
scenes/       场景（三关、菜单、加载、教程、剧情、结算）
scripts/      玩法脚本（棋盘、单位、敌人、关卡流程、剧情播放器、存档）
tools/        自动试玩、CI 校验、素材工具
ui/           主题资源
```

## 八、制作名单与鸣谢

**制作**：月挣零、潮汐亚龙、Platelet、A蝶引梅香、GJ、Чэнь Цзяле

**感谢**：林昊天（指导老师）、Eloise（意见指导以及组织建议）
