# AI 使用与素材声明（CREDITS）

本文件同时作为比赛要求的《AI 使用与素材声明》，记录本仓库第三方素材、团队素材的来源与授权，以及 AI 工具的使用范围与人工修改情况。
最后更新：2026-12-06

## 〇、制作名单与鸣谢

**制作**：Eloise、潮汐亚龙、Platelet、A蝶引梅香、GJ、Чэнь Цзяле

**感谢**：月挣零（意见指导以及组织建议）、林昊天（指导老师）


## 一、第三方素材

| 文件 | 作者 / 来源 | 许可证 | 署名与义务 | 用途 |
|---|---|---|---|---|
| `fonts/ZhiMangXing.ttf` | Zhi Mang Xing Project Authors，Google Fonts（<https://fonts.google.com/specimen/Zhi+Mang+Xing>） | SIL Open Font License 1.1，全文见 `fonts/OFL.txt` | 分发时随附 OFL 许可证与版权声明；字体本身不得单独售卖；衍生字体不得使用保留字体名 | 剧情字幕用（界面自 2026-11-23 起为宋体，字幕保留这个手写体） |
| `fonts/NotoSerifSC-VF.ttf` | Noto Serif SC（思源宋体），Adobe / Google（<https://fonts.google.com/noto/specimen/Noto+Serif+SC>） | SIL Open Font License 1.1，全文见 `fonts/NotoSerifSC-OFL.txt` | 分发时随附 OFL 许可证与版权声明；字体本身不得单独售卖；衍生字体不得使用保留字体名 | 界面、剧情字幕、关卡标题的宋体（可变字体，按 400/500 字重取实例） |
| `icon.svg` | Godot Engine logo，Copyright 2017 Andrea Calabró | CC BY 4.0（<https://github.com/godotengine/godot/blob/master/LOGO_LICENSE.md>） | 署名 "Godot Engine logo © 2017 Andrea Calabró, CC BY 4.0" | 项目图标（Godot 默认图标） |

剧情中的 27 段音效（`audio/vn/*.mp3`）由团队从 Pixabay 素材库选用。录音沿用各条目的原许可，独立分发原始录音须遵守相应限制。仓库未登记各条目的链接与作者。[Pixabay 许可条款](https://pixabay.com/service/terms/)

## 二、引擎与第三方代码

- Godot Engine 4.7，MIT License（<https://godotengine.org/license>）：项目运行依赖，未修改引擎源码。
- Dora 评审包在 Dora SSR 1.10.2 中通过 GodotNode 加载游戏。运行时由玩家另行安装（<https://github.com/IppClub/Dora-SSR>）。`shaders/vignette.gdshader` 与全部 GDScript 为本项目自写。

## 三、团队素材

| 文件 | 来源 | 说明 |
|---|---|---|
| `assets/The_Lands/land1.jpg`、`land2.jpg`、`land1_NoEdge.png`、`land2_NoEdge.png` | 团队成员**自绘**（2026-11-22 确认） | 地图底图；已不再逐格铺设（背景改用 `fog_land.png`），文件保留备用 |
| `assets/The_Lands/fog_land.png` | 团队成员**自绘**（2026-11-22 确认） | 当前场景背景图，铺满屏幕；格子判定保留但不再显示地块/网格 |
| `assets/The_Lands/图层 1.png` ～ `图层 9.png` | 团队成员**自绘**（2026-11-22 确认） | 分层地图素材，当前未在场景中引用 |
| `assets/The_Lands/sea_map.png` | 团队成员**自绘**（2026-11-22 确认） | 海面预览图，仅用于 `scenes/preview_sea.tscn`，未接入正式关卡 |
| `assets/opening/*.png`、`opening/*.png` | 当前为 **DSH 生成**的临时版本（2026-11-22 确认） | 开场插画；计划替换为团队自绘版本，替换后更新本表 |
| `assets/opening/scroll.png` | 团队成员提供（2026-11-23，源文件 `卷轴.psd`） | 开场动画的卷轴底图，白底已扣成透明；2026-11-26 起改为网格/基地淡出，文件保留未引用 |
| `assets/opening/scroll_frame.png` | 同上，由 `scroll.png` 加工 | 纸窗版卷轴：内部半透明；2026-11-26 起保留未引用 |
| `assets/opening/scroll_frame_wide.png` | 同上，由 `scroll_frame.png` 旋转 90° | 旧的横向卷轴纸窗素材，文件保留备用 |
| `assets/opening/scroll_frame_ink.png` | 按团队提供的卷轴动画参考片（2026-11-25，1.4 秒）重制：AI 生成静态水墨卷轴图，再由脚本加工：卷轴外压纯黑、轴体与边条染宣纸色、纸窗做成半透明薄纱 | 2026-11-25 使用的横版关卡卷轴；2026-11-26 起关卡开场改为网格/基地淡出，文件保留未引用 |
| `assets/ui/cell_marker.png` | 团队成员提供（2026-11-23） | 放置单位时的青色六边形描边 |
| `assets/ui/ink_button.png` | 团队成员提供（2026-11-23，源文件 `水墨按键.psd`） | 左侧放船按钮的墨迹底图 |
| `assets/ships/*.png` | 团队成员提供（2026-11-24，源文件 `哨船.psd` / `火箭船.psd` / `火炮船.psd`） | 三种我方船的船图（PSD 合成后抠白底） |
| `assets/fx/*.png` | 团队成员提供（2026-11-24，从特效图集裁切） | 炮弹、爆炸、沉船的水墨特效 |
| `assets/base/dock_*.png` | 团队成员提供（2026-11-24，源文件 `简单船坞.psd` / `轻度破损船坞.psd` / `中度破损船坞.psd` / `废墟船坞.psd`） | 基地船坞的四个血量档位 |
| `assets/占位素材/*.png` | 本项目自产（AI 编写脚本 + 程序化绘制） | 由 `tools/make_placeholder_art.py`（Pillow）绘制的占位图；`tower_base.png`、`tower_turret.png` 已随旧塔删除而不再使用 |
| `audio/sfx/*.wav` | 本项目自产：由 `tools/make_sfx.py` 用 numpy 程序化合成（不使用任何采样素材，无第三方授权问题） | 战斗音效：`cannon_*` 炮船/火炮兵开炮，`rocket_*` 火箭船/火箭兵放火矢，`bow_*` 敌方弓手放箭，`enemy_cannon_*` 敌方炸弹船抛弹；每个音效 2~3 个随机变体 |
| `docs/images/*.png` | 本项目自产 | 游戏运行截图 |
| `vn/first_level.json` | 本项目自产 | 战斗剧情接口的兼容样例 |

正式章节图像、音效与配乐的来源见 README 及 LICENSES/README.md。

## 四、AI 使用记录

- 使用的 AI 工具：DeepSeek Harness（deepseek-flash 模型）等 AI 编程助手。
- AI 生成的内容：
  - GDScript 玩法代码、场景与节点结构、导出配置；
  - 占位美术的生成脚本（`tools/make_placeholder_art.py`，用 Pillow 程序化绘制）及其输出的占位图；
  - 战斗音效的合成脚本（`tools/make_sfx.py`，用 numpy 合成炮声/火矢/弓弦）及其输出的 `audio/sfx/*.wav`；
  - 开场插画的临时版本（后续替换为自绘）；
  - 关卡开场的水墨卷轴贴图（2026-11-25，按团队参考片重制，白纸透明化脚本处理；2026-11-26 起开场改为网格/基地淡出，贴图保留未引用）；
  - 《桥洞里有明天》五章的剧情文字和 20 张章节图片（`art/vn/*.jpg`）；
  - 剧情字幕的数据结构与文案初稿（`scripts/story_lines.gd`）；
  - 开发文档与运行截图；
  - 数值平衡的初版草案。
- 人工完成的部分：需求定义、玩法取舍与验收、地图/海面等美术素材自绘、数值与手感的实机调整、代码审阅与合并。
- 未使用 AI 的内容：`fonts/ZhiMangXing.ttf`、`fonts/NotoSerifSC-VF.ttf`、`icon.svg`（第三方素材）、团队自绘素材（见第三节）。

## 五、赛前已有内容申报

- 代码与素材：据团队在 README 中的申报，赛前已有六边形海战原型（三船、字幕、寻路）。赛题公布后重做了关卡结构、数值、寻路预览、剧情与 UI。
- 开发工具（赛前已有，非作品内容）：Godot Engine 4.7（开源引擎）、DeepSeek Harness 等 AI 辅助工具。
- 第三方素材（赛前已有）：Zhi Mang Xing 字体、Noto Serif SC（思源宋体）字体、Godot 默认图标，授权见第一节。

## 六、比赛要求对照

- 原创与素材授权：见第一、三节；剧情图片见第四节，剧情音效见第一节，团队原创素材的范围见第三节。
- AI 辅助声明：见第四节，包含工具、用途、生成内容与人工修改情况。
- 可运行发行版与启动说明、演示视频、开发者日志：运行说明和开发者日志见 README；运行包在 Releases 提供。
- 本声明随仓库版本更新；开场插画替换为自绘后需同步更新第三节并移除对应 AI 生成条目。

## 剧情试玩素材

试玩立绘沿用团队提供的《农民立绘彩色.png》，对应工程内的 vn/portrait.png。背景沿用 opening/ 下的现有素材。

本次使用 Codex 整合归档关卡与视觉小说入口，并执行发布验证。
