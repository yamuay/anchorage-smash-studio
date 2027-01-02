#!/usr/bin/env python3
"""画面の文言の漢字チェック（NFR-3.1）。

プレイヤーに見える文言（src の Luau の文字列）に、小学 5 年生までに習う漢字（学年別漢字配当表 2020 年度版の
1〜5 年・835 字）以外の漢字が入っていないかを調べる。小 6 以上の漢字はひらがなで書く。

調べないもの:
  - コメント、warn( / print( / error( の行（開発者向けの記録）
  - EXEMPT_FILES のファイル（運営・開発者向けの文だけ）
  - EXEMPT_PREFIXES で始まる文字列（保護者向けの看板）と staff = "..."（運営の Slack 向け）

使い方: python scripts/check-kids-kanji.py   （問題があれば 1 で終わる）
"""
import pathlib
import re
import sys

GRADE_1_TO_5 = set(
    "一七三上下中九二五人休先入八六円出力十千口右名四土夕大天女子字学小山川左年手文日早月木本村林校森正気水火犬玉王生田男町白"
    "百目石空立竹糸耳花草虫見貝赤足車金雨青音万丸交京今会体何作元兄光公内冬刀分切前北午半南原友古台合同回図国園地場声売夏外多"
    "夜太妹姉室家寺少岩工市帰広店弓引弟弱強当形後心思戸才教数新方明星春昼時晴曜書朝来東楽歌止歩母毎毛池汽活海点父牛理用画番直"
    "矢知社秋科答算米紙細組絵線羽考聞肉自船色茶行西親角言計記話語読谷買走近通週道遠里野長門間雪雲電頭顔風食首馬高魚鳥鳴麦黄黒"
    "丁世両主乗予事仕他代住使係倍全具写列助勉動勝化区医去反取受号向君味命和品員商問坂央始委守安定実客宮宿寒対局屋岸島州帳平幸"
    "度庫庭式役待急息悪悲想意感所打投拾持指放整旅族昔昭暑暗曲有服期板柱根植業様横橋次歯死氷決油波注泳洋流消深温港湖湯漢炭物球"
    "由申界畑病発登皮皿相県真着短研礼神祭福秒究章童笛第筆等箱級終緑練羊美習者育苦荷落葉薬血表詩調談豆負起路身転軽農返追送速進"
    "遊運部都配酒重鉄銀開院陽階集面題飲館駅鼻不争付令以仲伝位低例便信倉候借停健側働億兆児共兵典冷初別利刷副功加努労勇包卒協単"
    "博印参史司各告周唱喜器囲固型堂塩士変夫失好季孫完官害察巣差希席帯底府康建径徒得必念愛成戦折挙改救敗散料旗昨景最望未末札材"
    "束松果栄案梅械極標機欠歴残殺毒氏民求治法泣浅浴清満漁灯無然焼照熱牧特産的省祝票種積競笑管節粉紀約結給続置老脈臣航良芸芽英"
    "菜街衣要覚観訓試説課議象貨貯費賞軍輪辞辺連達選郡量録鏡関陸隊静順願類飛飯養験久仏仮件任似余価保修個備像再刊判制則効務勢厚"
    "句可営因団圧在均基報境墓増夢妻婦容寄富導居属布師常幹序弁張往復徳志応快性情態慣技招授採接提損支政故断旧易暴条枝査格桜検構"
    "武比永河液混減測準演潔災燃版犯状独率現留略益眼破確示祖禁移程税築精素経統絶綿総編績織罪群義耕職肥能興舎術衛製複規解設許証"
    "評講謝識護豊財貧責貸貿賀資賛質輸述迷逆造過適酸鉱銅防限険際雑非領額飼茨媛岡潟岐熊香佐埼崎滋鹿縄井沖栃奈梨阪阜城"
)

# 小 5 までではないが、オーナーの指示で使ってよいことば（ことばの中の字だけ通す。ほかのことばに使えば止まる）
#   図鑑: オーナー 2026-12-04「パシャは「図鑑へ」に変更して」
#   地名（と地名から来た名前）: オーナー 2026-12-04「大濠や百道などの地名もひらがなじゃなく漢字にしてください。これも全体的に見直して」
OWNER_WORDS = [
    "図鑑",
    "大濠", "百道浜", "太宰府", "宝満山", "櫛田", "住吉", "中洲川端", "中洲", "筥崎宮前", "筥崎宮", "長浜", "柳橋", "友泉亭",
    "竈門", "二見ヶ浦", "芥屋", "白糸の滝", "宗像", "宮地嶽", "唐人町", "筑前前原", "那珂川", "玄界灘", "志賀島",
    "博多祇園山笠", "山笠", "祇園", "菅原道真", "菅原",
    # TOWN-LM100 の名所の名前の文字（Town13LM100.luau の NAME）
    "荒江",  # STORE-GYMS-001: ジムのある町の名前
    "糟屋郡",  # EXPAND-AREAS-001: 新しいエリアの地名
    "警固", "鴻臚館", "承天寺", "聖福寺", "崇福寺", "八幡宮", "鳥飼", "十日恵比須", "元寇防塁", "吉塚", "紅葉八幡宮",
    "愛宕", "桧原", "西南杜の湖畔公園", "吉武高木", "香椎宮", "雁の巣", "長垂の浜", "今津", "曲渕", "背振山", "玄界島", "川端",
    "博多湾", "貝塚", "香椎", "長垂",  # 名所 100 のガネーシャの一言（LandmarkBook100.luau）
]

# 地図のデータの出典の正式な名前。出典の文（CREDIT_END で終わる文字列）の中だけ通す（REAL-RAIL-HWY-001）
CREDIT_WORDS = ["国土数値情報"]
CREDIT_END = "を加工して作成"

ROOT = pathlib.Path(__file__).resolve().parent.parent
EXEMPT_FILES = {
    "src/server/PlayerData.luau",
    "src/server/ReportNotifyService.luau",
    "src/shared/LangCore.luau",  # I18N-001: 言語の名前（简体中文・繁體中文）はその言語の字のまま
}
EXEMPT_PREFIXES = ("【おうちの方へ】",)
LOG_CALL = re.compile(r"\b(warn|print|error)\(")
STAFF = re.compile(r'staff\s*=\s*"[^"]*"')
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
KANJI = re.compile(r"[一-鿿]")


def check_text(text):
    """text の中の、使えない漢字を並べて返す。"""
    if text.endswith(CREDIT_END):
        for word in CREDIT_WORDS:
            text = text.replace(word, "")
    for word in sorted(OWNER_WORDS, key=len, reverse=True):
        text = text.replace(word, "")  # 決めたことばの中の字だけ通す（ほかのことばに使ったら止める）
    return sorted({c for c in KANJI.findall(text) if c not in GRADE_1_TO_5})


def strip_comment(line):
    """文字列の外にある -- から後ろを落とす。"""
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == '"':
            in_string = not in_string
        elif not in_string and line.startswith("--", i):
            return line[:i]
        i += 1
    return line


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows の CI でも日本語を出せるように
    assert len(GRADE_1_TO_5) == 835, len(GRADE_1_TO_5)
    problems = []
    for path in sorted((ROOT / "src").rglob("*.luau")):
        rel = path.relative_to(ROOT).as_posix()
        if rel in EXEMPT_FILES:
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            code = strip_comment(line)
            if LOG_CALL.search(code):
                continue
            code = STAFF.sub("", code)
            for text in STRING.findall(code):
                if text.startswith(EXEMPT_PREFIXES):
                    continue
                bad = check_text(text)
                if bad:
                    problems.append("%s:%d: %s  <- 小 5 までに習わない漢字: %s" % (rel, number, text, " ".join(bad)))
    if problems:
        print("\n".join(problems))
        print("\nNG: %d 件。小 6 以上の漢字はひらがなにしてください。" % len(problems))
        return 1
    print("OK: 画面の文言の漢字は、すべて小 5 までに習う漢字です。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
