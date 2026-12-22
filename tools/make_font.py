"""把來源字型裁成遊戲用的子集：Big5 常用字 5401 個、ASCII、標點、介面符號，加上程式碼裡出現過的所有字。
主字型缺的字由備援字型補。
用法：python tools/make_font.py GenJyuuGothic-Heavy.ttf SourceHanSansTC-Heavy.otf
"""
import pathlib, sys
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parent.parent


def used_chars():
    s = set()
    for p in ROOT.rglob("*.gd"):
        s |= {c for c in p.read_text(encoding="utf-8") if c >= " "}
    return s


def big5_common():
    s = set()
    for hi in range(0xA4, 0xC7):
        for lo in [*range(0x40, 0x7F), *range(0xA1, 0xFF)]:
            try:
                s.add(bytes([hi, lo]).decode("big5"))
            except UnicodeDecodeError:
                pass
    return s


def build(src, chars, out, name):
    """裁出 chars 裡這個字型有的字，回傳它沒有的字。"""
    opt = subset.Options()
    opt.layout_features = ["kern", "ccmp", "locl"]
    opt.hinting = False
    opt.name_IDs = ["*"]
    opt.drop_tables += ["FFTM"]
    font = TTFont(src)
    have = set(font.getBestCmap())
    sub = subset.Subsetter(opt)
    sub.populate(unicodes=[ord(c) for c in chars if ord(c) in have])
    sub.subset(font)
    # OFL 規定改過的版本不能沿用保留名稱 Source，所以改名；版權與授權欄位保留
    for rec in font["name"].names:
        if rec.nameID in (1, 3, 4, 6, 16, 18):
            rec.string = name
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames[0] = name
        cff.topDictIndex[0].FullName = name
        cff.topDictIndex[0].FamilyName = name
    out.parent.mkdir(exist_ok=True)
    font.save(out)
    print(out.name, out.stat().st_size // 1024, "KB")
    return {c for c in chars if ord(c) not in have}


want = used_chars() | big5_common() | {chr(c) for c in range(0x20, 0x7F)}
want |= set("，。、；：？！「」『』（）《》…—～・×÷±％＋－／★☆●○◎◆◇■□▲▼◀▶△▽←→↑↓♥♪　")
missing = build(sys.argv[1], want, ROOT / "fonts" / "game_font.ttf", "IsekaiTruckRound")
missing = build(sys.argv[2], missing, ROOT / "fonts" / "game_font_extra.otf", "IsekaiTruckExtra")
print("兩個字型都沒有的字:", sorted(missing))
