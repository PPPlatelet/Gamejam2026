# -*- coding: utf-8 -*-
"""生成《雾海哨线》剧情字幕模板（明代海战守卫者）DOCX。"""

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

OUT = r"D:\work_on_use\先前版本\比赛\docs\剧情字幕模板_明代海战.docx"
EA_FONT = "Microsoft YaHei"


def set_cjk(style_or_run, name=EA_FONT):
    style_or_run.font.name = name
    rpr = style_or_run.element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.append(rfonts)
    rfonts.set(qn("w:eastAsia"), name)


def shade(paragraph, color="F2F2F2"):
    ppr = paragraph._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:fill"), color)
    ppr.append(shd)


def fix_table(table, widths_cm, repeat_header=True):
    """固定列宽，避免 Word 自动均分；表头跨页重复。"""
    table.autofit = False
    for index, width in enumerate(widths_cm):
        table.columns[index].width = Cm(width)
    for row in table.rows:
        for index, width in enumerate(widths_cm):
            row.cells[index].width = Cm(width)
        tr_pr = row._tr.get_or_add_trPr()
        cant_split = OxmlElement("w:cantSplit")
        tr_pr.append(cant_split)
    if repeat_header and len(table.rows) > 1:
        tr_pr = table.rows[0]._tr.get_or_add_trPr()
        header = OxmlElement("w:tblHeader")
        header.set(qn("w:val"), "true")
        tr_pr.append(header)


doc = Document()

for section in doc.sections:
    section.top_margin = Cm(2)
    section.bottom_margin = Cm(2)
    section.left_margin = Cm(2)
    section.right_margin = Cm(2)

normal = doc.styles["Normal"]
set_cjk(normal)
normal.font.size = Pt(10.5)
normal.paragraph_format.line_spacing = 1.3

for name in ("Title", "Heading 1", "Heading 2", "Heading 3"):
    try:
        set_cjk(doc.styles[name])
    except KeyError:
        pass

# 标题
title = doc.add_heading("《雾海哨线》剧情字幕模板", level=0)
title.alignment = WD_ALIGN_PARAGRAPH.CENTER
sub = doc.add_paragraph("明代海战守卫者 · 对话式小故事（5–10 句一组）")
sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
sub.runs[0].font.size = Pt(13)
sub.runs[0].font.color.rgb = RGBColor(0x44, 0x44, 0x44)

meta = doc.add_paragraph("版本 v1.0 ｜ 2026-11-22 ｜ 配合 scripts/story_lines.gd 使用")
meta.alignment = WD_ALIGN_PARAGRAPH.CENTER
meta.runs[0].font.size = Pt(9)
meta.runs[0].font.color.rgb = RGBColor(0x88, 0x88, 0x88)

# 一、使用说明
doc.add_heading("一、使用说明", level=1)
notes = [
    "一组 = 一个小故事：5–10 句对话，整组共用同一个 when（触发条件），字幕层会按数组顺序一句一句排队播放。",
    "每条台词 3.5–4.5 秒，一组大约 20–35 秒；seconds 按句子长短微调。",
    "字幕没有头像，说话人写在台词最前面，用全角冒号：『旗官沈七：雾里有黑影。』",
    "建议的位置：对话用 bottom（底部），气氛或收尾旁白用 center / top；也可以用 at: [x, y]（屏幕比例 0~1）精确摆放。",
    "id 命名建议 ming_组号_句号（如 ming_01_3），保证全表唯一；改 id 等于让这条重新播一次。",
    "台词控制在 30 字以内，超过时在 text 里用 \\n 手动换行；不要用长段落，字幕一行一读。",
    "出兵不写在台词里：在 scripts/spawn_waves.gd 按时间和格子配置（每波可指定 cell）；台词只负责字幕。",
]
for note in notes:
    p = doc.add_paragraph(note, style="List Bullet")

# 角色表
doc.add_heading("二、角色与语气", level=1)
roles = [
    ("旗官沈七", "水寨旗官，负责号令与取舍", "短句、命令口气，少解释"),
    ("哨船老周", "哨船船头，盯雾、报情况", "稳，先报事实再下判断"),
    ("火箭船阿满", "火箭船铳手，管鸟铳与火油", "急，带火气，句子短"),
    ("炮船陈九", "炮船炮长，管佛郎机与火药", "慢、稳，先算弹药再说话"),
    ("旁白", "无人物，只写气氛", "短，画面感，收尾用"),
]
table = doc.add_table(rows=1, cols=3)
table.style = "Table Grid"
table.alignment = WD_TABLE_ALIGNMENT.CENTER
hdr = table.rows[0].cells
for i, text in enumerate(("角色", "身份", "语气")):
    hdr[i].text = ""
    run = hdr[i].paragraphs[0].add_run(text)
    run.bold = True
for row in roles:
    cells = table.add_row().cells
    for i, text in enumerate(row):
        cells[i].text = ""
        cells[i].paragraphs[0].add_run(text)
for row in table.rows:
    row.cells[0].width = Cm(3.2)
    row.cells[1].width = Cm(7.0)
    row.cells[2].width = Cm(6.8)
fix_table(table, [3.2, 7.0, 6.8])

# 各组
groups = [
    {
        "title": "第一组｜雾起——第一次接敌",
        "when": '{"type": "spawn", "count": 1}',
        "where": "bottom",
        "lines": [
            ("旗官沈七", "雾里有黑影，不是渔船。"),
            ("哨船老周", "哨船落了帆，灯压到最低。"),
            ("火箭船阿满", "鸟铳上火，铳口擦干了。"),
            ("炮船陈九", "佛郎机装药完毕，等旗令。"),
            ("旗官沈七", "再近三十步。"),
            ("哨船老周", "缆绳绷住了，船身稳。"),
            ("旗官沈七", "放！"),
        ],
    },
    {
        "title": "第二组｜首沉——第一次击沉敌船",
        "when": '{"type": "kills", "count": 1}',
        "where": "bottom",
        "lines": [
            ("火箭船阿满", "中了！火油烧起来了！"),
            ("哨船老周", "那船在打横，要沉。"),
            ("炮船陈九", "别追，守住水道。"),
            ("旗官沈七", "一船而已，雾里还有。"),
            ("哨船老周", "是。都把耳朵竖起来。"),
            ("火箭船阿满", "铳管还热，我换药。"),
        ],
    },
    {
        "title": "第三组｜折损——第一艘船被击毁",
        "when": '{"type": "unit_died", "count": 1}',
        "where": "center",
        "lines": [
            ("哨船老周", "哨船……断了缆。"),
            ("火箭船阿满", "船上还有人！"),
            ("旗官沈七", "救不了。把炮口转过去。"),
            ("炮船陈九", "炮口已转，给她们送行。"),
            ("哨船老周", "……记下她们的名字。"),
            ("旗官沈七", "打完这一仗再记。"),
        ],
    },
    {
        "title": "第四组｜变阵——敌船开始绕后",
        "when": '{"type": "kills", "count": 15}',
        "where": "bottom",
        "lines": [
            ("哨船老周", "敌船不直冲了，往两翼散。"),
            ("旗官沈七", "她们学乖了，想绕后。"),
            ("火箭船阿满", "火箭够不着两翼。"),
            ("炮船陈九", "炮船移过去，堵住西口。"),
            ("哨船老周", "哨船跟炮船走，替它挡一阵。"),
            ("旗官沈七", "去吧，别让她们摸到寨门。"),
        ],
    },
    {
        "title": "第五组｜死守——水寨将破",
        "when": '{"type": "base_hp", "below": 10}',
        "where": "top",
        "lines": [
            ("旗官沈七", "水寨大门裂了，狼烟升起来。"),
            ("炮船陈九", "火药只剩三桶。"),
            ("火箭船阿满", "铳管烫手，还能打。"),
            ("哨船老周", "潮水在退，敌船会搁浅。"),
            ("旗官沈七", "那就把她们拖到浅滩上打。"),
            ("哨船老周", "哨船去引，炮船压阵！"),
            ("炮船陈九", "炮位就位，等她们进来。"),
        ],
    },
    {
        "title": "第六组｜潮退——守住了",
        "when": '{"type": "kills", "count": 25}',
        "where": "center",
        "lines": [
            ("哨船老周", "雾薄了，看见日头了。"),
            ("火箭船阿满", "最后一艘在往南逃。"),
            ("炮船陈九", "炮位还能再打一轮。"),
            ("旗官沈七", "不必了，让她们回去报信。"),
            ("哨船老周", "寨门守住了。"),
            ("旗官沈七", "把名字刻上木牌，一个都别漏。"),
            ("哨船老周", "是。刻深一点。"),
            ("旁白", "潮水退去，海面只剩碎木和浮油。"),
        ],
    },
]

section_three = doc.add_heading("三、台词模板（六组）", level=1)
section_three.paragraph_format.page_break_before = True
doc.add_paragraph(
    "每组开头写明触发条件与出现位置；组内台词按顺序播。可直接把表格里的台词抄进 "
    "scripts/story_lines.gd 的 LINES 数组，同一个 when 的条目会依次排队。"
)

for group in groups:
    heading = doc.add_heading(group["title"], level=2)
    heading.paragraph_format.keep_with_next = True
    p = doc.add_paragraph()
    p.paragraph_format.keep_with_next = True
    p.add_run("触发 when：").bold = True
    p.add_run(group["when"])
    p.add_run("　　位置 where：").bold = True
    p.add_run(group["where"])
    p.add_run("　　整组约 %d 秒" % (4 * len(group["lines"])))

    table = doc.add_table(rows=1, cols=4)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    header = table.rows[0].cells
    for i, text in enumerate(("序号", "说话人", "台词", "秒")):
        header[i].text = ""
        run = header[i].paragraphs[0].add_run(text)
        run.bold = True
    for index, (speaker, line) in enumerate(group["lines"], start=1):
        cells = table.add_row().cells
        values = (str(index), speaker, line, "4.0")
        for i, text in enumerate(values):
            cells[i].text = ""
            cells[i].paragraphs[0].add_run(text)
    for row in table.rows:
        row.cells[0].width = Cm(1.2)
        row.cells[1].width = Cm(3.4)
        row.cells[2].width = Cm(10.4)
        row.cells[3].width = Cm(1.6)
    fix_table(table, [1.2, 3.4, 10.8, 1.6])

# 四、GDScript 片段
doc.add_heading("四、交付前检查", level=1)
checks = [
    "每组的 when 完全一致，组内台词数量在 5–10 句之间。",
    "id 全表唯一，且同组内按顺序递增（ming_01_1、ming_01_2……）。",
    "台词不超过 30 字；需要断句时用 \\n，不要整段塞一行。",
    "说话人前缀统一用『名字：』，全角冒号；旁白不加前缀。",
    "同一组的 where 一致；对话 bottom，气氛/收尾 center 或 top。",
    "整组时长 20–35 秒；如果玩家可能连续触发下一组，前后留 5 秒以上间隔。",
    "替换或新增台词后，检查 scripts/story_lines.gd 能否正常解析、游戏内按顺序播放。",
]
for item in checks:
    doc.add_paragraph(item, style="List Bullet")

heading_five = doc.add_heading("五、GDScript 填写示例（第一组）", level=1)
heading_five.paragraph_format.keep_with_next = True
intro_five = doc.add_paragraph(
    "在 scripts/story_lines.gd 的 LINES 数组里，一组就是连续的几条；when 相同，id 唯一，"
    "字幕层会自动排队。下面只列前三条，其余照此补全。"
)
intro_five.paragraph_format.keep_with_next = True
code = '''const LINES := [
    {
        "id": "ming_01_1",
        "when": {"type": "time", "seconds": 3.0},
        "where": "bottom",
        "seconds": 4.0,
        "text": "旗官沈七：雾里有黑影，不是渔船。",
    },
    {
        "id": "ming_01_2",
        "when": {"type": "spawn", "count": 1},
        "where": "bottom",
        "seconds": 4.0,
        "text": "哨船老周：哨船落了帆，灯压到最低。",
    },
    {
        "id": "ming_01_3",
        "when": {"type": "spawn", "count": 1},
        "where": "bottom",
        "seconds": 4.0,
        "text": "火箭船阿满：鸟铳上火，铳口擦干了。",
    },
    # ……本组其余 4 条同上，只改 id 和 text
]'''
code_lines = code.split("\n")
for index, line in enumerate(code_lines):
    p = doc.add_paragraph()
    p.paragraph_format.line_spacing = 1.0
    p.paragraph_format.space_after = Pt(0)
    if index < len(code_lines) - 1:
        p.paragraph_format.keep_with_next = True
    run = p.add_run(line if line else " ")
    run.font.name = "Consolas"
    run.font.size = Pt(9)
    shade(p)

doc.add_paragraph()
tail = doc.add_paragraph("— 模板完 —")
tail.alignment = WD_ALIGN_PARAGRAPH.CENTER
tail.runs[0].font.color.rgb = RGBColor(0x99, 0x99, 0x99)

doc.save(OUT)
print("saved", OUT)
