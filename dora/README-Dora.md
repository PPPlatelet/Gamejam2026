# Dora SSR 运行说明

本目录是《水寨夜战》的 Dora 兼容评审版本。

## 内容

- `init.lua` —— Dora 项目入口，用 `GodotNode` 加载 `ShuiZhaiYeZhan.pck`
- `ShuiZhaiYeZhan.pck` —— Godot 4.7.2 导出的游戏包（GDScript 工程）

## 运行

### 方式一：Dora 工作区

1. 安装 **Dora SSR 1.10.2**（内置 Godot 4.7.2 运行时）；
2. 把整个 `ShuiZhaiYeZhan-Dora` 文件夹放进 Dora 工作区（与内置资源同级）；
3. 在 Dora Web IDE 里打开该文件夹，点「运行」。

### 方式二：CLI

```bash
Dora cli run -p /path/to/ShuiZhaiYeZhan-Dora
```

## 已验证

- GodotNode 在 Dora SSR 1.10.2（D3D12 后端，RTX 5060）上成功创建并渲染：
  `[GodotNode] started, running=false err=`，随后画面显示序章《倒影》第一页；
- **输入转发**：用 `node:sendPointer(640,360,0,true/false)` 与 `node:sendKey("Space",true/false)` 注入一次点击+空格后，剧情从 `1/13` 翻到 `2/13`（台词变为「四百年后，同一条河从一座老屋里望出去……」），说明鼠标与键盘事件都能进入 Godot 运行时；
- 游戏分辨率 1280×720，游戏内 UI、字体、剧情均正常。

## 说明

- 若设备 GPU 不支持 GodotNode（`getUnsupportedReason` 非空），请改用 Windows 发行版；
- 为减小仓库体积，`.pck` 放在 GitHub Releases 附件里，不进 Git。
