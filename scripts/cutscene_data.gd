## 剧情插画片段：开局介绍 + 每关开始 / 结束各一段。
##
## 每段：image（插画）、title（小标题）、pages（[{speaker, text}]）

const SEGMENTS := {
	"intro": {
		"image": "res://art/cutscenes/intro.png",
		"title": "永昌堡 · 嘉靖三十九年",
		"pages": [
			{"speaker": "旁白", "text": "嘉靖三十九年，倭患炽烈。浙南沿海，永昌堡以石为骨、以河为脉，是这一带最后一块硬骨头。"},
			{"speaker": "王叔杲", "text": "堡里三千户人家，能拿刀的都上城。撑过今夜，后头才有明天。"},
			{"speaker": "旁白", "text": "这一役守的是水寨，是城门，也是城里的灶火。"},
		],
	},
	"l1_start": {
		"image": "res://art/cutscenes/l1_start.png",
		"title": "第一关 · 水寨夜战",
		"pages": [
			{"speaker": "旁白", "text": "夜海。倭船三十余条，顺着潮水摸到海口。"},
			{"speaker": "王叔杲", "text": "船不够，就拿船当墙。挡住一条水路，他们就得多绕一段。"},
		],
	},
	"l1_end": {
		"image": "res://art/cutscenes/l1_end.png",
		"title": "天亮之前",
		"pages": [
			{"speaker": "旁白", "text": "潮退了，海面上只剩断桅与木板。"},
			{"speaker": "老周", "text": "水路守住了。可他们退到河那边，明年还来。"},
		],
	},
	"l2_start": {
		"image": "res://art/cutscenes/l2_start.png",
		"title": "第二关 · 三桥渡河",
		"pages": [
			{"speaker": "旁白", "text": "雾里传来脚步声。这一次，他们从陆上三面压过来。"},
			{"speaker": "老周", "text": "刀枪不长眼，城里人还没走完。先把桥头堵住。"},
		],
	},
	"l2_end": {
		"image": "res://art/cutscenes/l2_end.png",
		"title": "城墙还在",
		"pages": [
			{"speaker": "旁白", "text": "天快亮时，城下终于静了。垛口上换下的箭，一把一把码好。"},
			{"speaker": "王叔杲", "text": "墙没塌，人就还在。"},
		],
	},
	"l3_start": {
		"image": "res://art/cutscenes/l3_start.png",
		"title": "第三关 · 反推滩头",
		"pages": [
			{"speaker": "旁白", "text": "南门开了。守住的第二天，队伍往河湾那边推。"},
			{"speaker": "陈九", "text": "这回不是守，是把他们的人打光。"},
		],
	},
	"l3_end": {
		"image": "res://art/cutscenes/l3_end.png",
		"title": "日头出来",
		"pages": [
			{"speaker": "旁白", "text": "日头出来了。河湾里的人，一个也没回去。"},
			{"speaker": "旁白", "text": "永昌堡的墙还在。潮水会把滩上的痕迹一点点抹平。"},
		],
	},
}
