# Godot CI

固定使用 **Godot 4.7.2 stable** 与 Python 3.11+。
推送 / PR 到 `master`、`dev`、`feature/**`、`archive/**` 时，GitHub Actions 会跑 `Godot validation`（配置见 `.github/workflows/godot-ci.yml`）。

## 检查内容

1. **仓库清洁度**：拒绝已跟踪的 `.godot/`、`build/`、`备份/`、`.ci-logs/` 以及 `*.exe`、`*.pck`、`*.zip`。
2. **LFS**：只有当 `.gitattributes` 里声明了 `filter=lfs` 时才校验指针完整性；本项目未使用 LFS，自动跳过。
3. **Godot 版本**：从官方发行页下载固定版本，并用 SHA-512 清单核对；运行前再确认 `--version` 是 `4.7.2.stable.*`。
4. **导入**：`--headless --editor --import --quit-after 600`。注意必须用 `--quit-after`，`--quit` 会在导入途中退出。
5. **场景启动**：`loading / opening / main_menu / tutorial / game / game_level2 / game_level3 / game_over` 逐个 `--quit-after 180` 启动；日志里出现 `SCRIPT ERROR` 或 `Parse Error` 即失败。
6. **日志**：无论成功失败都写到 `.ci-logs/`，并作为 artifact 保留 7 天。

## 本机复现

```powershell
python tools/ci/validate.py --godot "D:/normal/Godot_v4.7.2-stable_win64.exe"
```

也可以显式跳过 LFS 检查：`--skip-lfs`。

## 边界

这套检查只覆盖**仓库清洁度、资源导入、脚本解析、场景能否启动**；
不覆盖玩法逻辑、交互正确性、导出的 exe 能否运行。Windows 导出与打包检查留待后续接入。
