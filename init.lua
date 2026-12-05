-- 水寨夜战 · Dora SSR 兼容入口
--
-- 本工程是 Godot 4.7.2 项目（见 project.godot），在 Dora SSR 1.10.2 中
-- 通过 GodotNode 加载导出的游戏包运行。评审请使用 Releases 里的
-- ShuiZhaiYeZhan-Dora.zip，把它解压后放进 Dora 工作区再运行本文件；
-- 或按 README「在 Dora SSR 中运行」一节用 CLI 启动。

local Dora = require("Dora")

local reasons = {
	"ShuiZhaiYeZhan.pck",
	"DoraGame/ShuiZhaiYeZhan.pck",
}

local reason = Dora.GodotNode.getUnsupportedReason()
if reason ~= "" then
	print("[GodotNode] 当前 GPU/后端不支持 GodotNode: " .. reason)
	return
end

local node = nil
local used = ""
for _, path in ipairs(reasons) do
	node = Dora.GodotNode(path, "", 1280, 720, 3)
	if node then
		used = path
		break
	end
end

if not node then
	print("[GodotNode] 没有找到 ShuiZhaiYeZhan.pck，请使用 Releases 里的 Dora 评审包。")
	return
end

node:addTo(Dora.Director.ui)
print("[GodotNode] 已启动 " .. used .. " running=" .. tostring(node.running) .. " err=" .. tostring(node.lastError))
