#!/usr/bin/env python3
"""스토어 스크린샷 제출본 만들기: 원본 캡처 + 헤드라인 → HTML → 헤드리스 Chrome.

사용법: python3 scripts/make_marketing_screenshots.py [언어 ...]   (없으면 전부. ko · en)
"""
import subprocess, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "docs" / "screenshots" / "raw"         # <언어>/ — scripts/capture_screenshots.sh 가 찍은 원본
OUT = ROOT / "docs" / "screenshots" / "marketing"   # <언어>/ — 제출본, DeployBar 가 이 폴더를 올린다
WORK = pathlib.Path(__file__).parent / ".marketing-html"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
W, H = 1242, 2688   # 이 계정의 아이폰 제출 규격

# 헤드라인은 그 장의 화면에 실제로 보이는 것만 말한다.
# 언어마다 따로 쓴다 (번역이 아니라 그 나라 스토어 문체로).
SHOTS = {
    "ko": [
        ("01-qr.png",      "top",    "문에 붙이는<br>QR 초인종", "카메라로 비추면 내 아이폰이 띵똥"),
        ("02-inbox.png",   "top",    "누가 왔는지<br>바로 알아요", "자리를 비운 사이 온 띵똥도 모두"),
        ("03-ring.png",    "accent", "한 번 누르면<br>띵똥", "이름을 비우면 익명으로 전달돼요"),
        ("04-visited.png", "bottom", "답장도<br>바로 받아요", "누른 초인종은 다음에 다시 누르기"),
        ("05-bells.png",   "top",    "연구실도 상담실도<br>초인종 하나씩", "장소마다 QR을 따로 만들어요"),
    ],
    "en": [
        ("01-qr.png",      "top",    "A QR doorbell<br>for your door", "Scan it and your iPhone rings"),
        ("02-inbox.png",   "top",    "See who stopped by<br>right away", "Even the rings you missed"),
        ("03-ring.png",    "accent", "One tap<br>rings the bell", "Leave the name blank to stay anonymous"),
        ("04-visited.png", "bottom", "Get a reply<br>in seconds", "Ring the same doorbell again later"),
        ("05-bells.png",   "top",    "One doorbell<br>for every door", "A separate QR for each place"),
    ],
}

# 바탕은 문패의 종이색, 글자는 앱의 놋쇠 갈색, 강조는 아이콘의 주황. 그림자 · 기울임은 쓰지 않는다.
BASE_CSS = f"""
* {{ margin:0; padding:0; box-sizing:border-box; }}
html,body {{ width:{W}px; height:{H}px; overflow:hidden; }}
body {{ background:#FFF4E6; font-family:-apple-system, "Apple SD Gothic Neo", sans-serif; position:relative; }}
:lang(ko) body {{ word-break:keep-all; }}
.headline {{ font-size:124px; font-weight:800; color:#3A1D0A; letter-spacing:-3px; line-height:1.2; text-align:center; padding:0 70px; }}
.sub {{ font-size:54px; font-weight:500; color:#8A6A52; letter-spacing:-1px; text-align:center; margin-top:44px; }}
.wrap {{ display:flex; justify-content:center; }}
.phone {{ width:960px; background:#17171a; border-radius:124px; border:3px solid #3a3a3e; padding:24px; }}
.phone img {{ width:100%; display:block; border-radius:100px; }}
"""

LAYOUTS = {
    # 글 위, 폰은 아래로 넘친다
    "top": """
.headline { margin-top:230px; }
.wrap { margin-top:130px; }
""",
    # 주황 바탕 한 장
    "accent": """
body { background:#FF7A1A; }
.headline { margin-top:230px; color:#fff; }
.sub { color:#FFE3CC; }
.wrap { margin-top:130px; }
""",
    # 폰 위(위로 넘친다), 글 아래
    "bottom": """
.wrap { margin-top:-140px; }
.headline { margin-top:120px; }
""",
}

BODY_TEXT_FIRST = '<div class="headline">{headline}</div><div class="sub">{sub}</div><div class="wrap"><div class="phone"><img src="{img}"></div></div>'
BODY_PHONE_FIRST = '<div class="wrap"><div class="phone"><img src="{img}"></div></div><div class="headline">{headline}</div><div class="sub">{sub}</div>'

HTML = """<!doctype html><html lang="{lang}"><head><meta charset="utf-8"><style>
{base}{layout}
</style></head><body>{body}</body></html>"""

def main(langs):
    WORK.mkdir(exist_ok=True)
    for lang in langs:
        if lang not in SHOTS:
            raise SystemExit(f"모르는 언어: {lang} (아는 것: {', '.join(SHOTS)})")
        out = OUT / lang
        out.mkdir(parents=True, exist_ok=True)
        for fname, layout, headline, sub in SHOTS[lang]:
            body_tpl = BODY_PHONE_FIRST if layout == "bottom" else BODY_TEXT_FIRST
            body = body_tpl.format(headline=headline, sub=sub, img=(SRC / lang / fname).as_uri())
            html_path = WORK / f"{lang}-{fname.replace('.png', '.html')}"
            html_path.write_text(HTML.format(lang=lang, base=BASE_CSS, layout=LAYOUTS[layout], body=body), encoding="utf-8")
            out_png = out / fname
            subprocess.run([CHROME, "--headless=new", f"--screenshot={out_png}",
                            f"--window-size={W},{H}", "--force-device-scale-factor=1",
                            "--hide-scrollbars", "--disable-gpu", html_path.as_uri()],
                           check=True, capture_output=True)
            print(f"rendered {out_png}")

if __name__ == "__main__":
    main(sys.argv[1:] or list(SHOTS))
