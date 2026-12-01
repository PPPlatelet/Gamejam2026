## 出兵时间表：和字幕完全独立，到点就从剧本指定的格子里出怪。
##
## 每条：
##   "time"   开局后第几秒出这一波
##   "cell"   这一波从哪个格子出，写 "P2" 这种编号（列 A~R、行 1~10），
##            和按 H 显示的格子编号完全一致；不写就用 Game 的 spawn_cell 兜底。
##            格子被删掉/挡住时会自动就近换。
##   "spawn"  出什么：{"sword": 4, "charge": 1, "bomb": 1}
##            sword=倭刀船、charge=冲锋船、bomb=炸弹船
##
## 同一波逐个出，间隔 0.6 秒；数量再乘 Game 的 wave_scale。
##
## 节奏：前紧（0~230 秒）→ 中松（300~540 秒）→ 后紧（600~900 秒）。
## 出场格分散在右、下、左三边共 8 个点，连续几波尽量换边，逼玩家分兵。

const WAVES := [
	# ---------------------------------------------------------------- 前紧
	{"time": 10.0, "cell": "P2", "spawn": {"sword": 4}},
	{"time": 40.0, "cell": "B9", "spawn": {"sword": 4}},
	{"time": 70.0, "cell": "O6", "spawn": {"sword": 5}},
	{"time": 100.0, "cell": "I9", "spawn": {"sword": 5}},
	{"time": 130.0, "cell": "C8", "spawn": {"sword": 5, "charge": 1}},
	{"time": 160.0, "cell": "P8", "spawn": {"sword": 5}},
	{"time": 190.0, "cell": "F9", "spawn": {"sword": 6, "charge": 1}},
	{"time": 230.0, "cell": "P4", "spawn": {"sword": 6, "bomb": 1}},

	# ---------------------------------------------------------------- 中松
	{"time": 300.0, "cell": "B9", "spawn": {"sword": 5}},
	{"time": 380.0, "cell": "O6", "spawn": {"sword": 6, "charge": 1}},
	{"time": 460.0, "cell": "I9", "spawn": {"sword": 6, "bomb": 1}},
	{"time": 540.0, "cell": "P2", "spawn": {"sword": 7}},

	# ---------------------------------------------------------------- 后紧
	{"time": 600.0, "cell": "C8", "spawn": {"sword": 8, "charge": 1}},
	{"time": 650.0, "cell": "F9", "spawn": {"sword": 8, "bomb": 1}},
	{"time": 700.0, "cell": "P8", "spawn": {"sword": 9, "charge": 2, "bomb": 1}},
	{"time": 740.0, "cell": "B9", "spawn": {"sword": 9, "bomb": 2}},
	{"time": 780.0, "cell": "O6", "spawn": {"sword": 10, "charge": 2, "bomb": 2}},
	{"time": 820.0, "cell": "I9", "spawn": {"sword": 10, "bomb": 2}},
	{"time": 860.0, "cell": "P2", "spawn": {"sword": 11, "charge": 3, "bomb": 2}},
]
