#!/usr/bin/env python3
"""Builds a demo copy of the wedding invitation site for the promo video (tools/capture-invite.swift).

The real invitation carries the couple's names, their parents' names, the venue, the engagement address
and their photos. The demo swaps all of these for sample data, draws four stand-in photos in SVG,
and points the RSVP form at nothing, so no capture can reach the real Google Form.
The build stops if any of the real strings is still in the output.

Usage: python3 -I tools/make-invite-demo.py ~/Project/Web/wedding-invitation <out dir>
"""
import json
import re
import shutil
import sys
from pathlib import Path

SRC, OUT = Path(sys.argv[1]).expanduser(), Path(sys.argv[2])

# --- Sample data per dictionary (keys of the page's i18n table) ---
# Sample wedding day: Saturday 9 October 2027 (lunar 丁未年 九月初十). October 2027 starts on a Friday like
# January 2027, so the page's hard-coded calendar grid still fits; only the highlighted day moves.
SAMPLE = {
    "zh-TW": {
        "title": "陳林府囍宴 | 家豪 & 雅婷",
        "env_title": "陳林府囍宴",
        "env_names": "家豪 <span class='heart-beat'>♥</span> 雅婷",
        "hero_title": "陳 林 府 囍 宴",
        "hero_names": "家豪<br><span class='heart-beat'>♥</span><br>雅婷",
        "hero_date_solar": "國曆 116 年 10 月 9 日 (六)",
        "hero_date_lunar": "農曆 丁未年 九月初十",
        "cal_month": "2027 年 10 月",
        "info_couple": "新郎：陳家豪<br>新娘：林雅婷",
        "info_host": "男方：陳志明、李淑芬<br>女方：林建國、張美玲",
        "info_banquet_date": "國曆：2027 年 10 月 9 日 (六)<br>農曆：丁未年 九月初十<br>11:30 迎賓入席 / 12:30 準時開席<br><br>"
                             "<strong>曉光花園酒店<br>Aurora Garden Hotel</strong><br>台北市信義區範例路 88 號",
        "info_traffic": "🚇 捷運市政府站 2 號出口步行 5 分鐘<br>🚗 飯店備有地下停車場，賓客享免費停車 4 小時",
        "opt_kinmen_title": "【文定儀式】116 年 8 月 21 日（星期六）於新娘家舉行",
        "opt_kinmen_hint": "🎉 誠摯歡迎親友一同觀禮！",
        "gcal_title": "陳林府囍宴 - 家豪與雅婷婚禮",
        "gcal_location": "曉光花園酒店",
        "ics_summary": "陳林府囍宴 | 家豪 & 雅婷 婚禮",
        "ics_location": "曉光花園酒店 (台北市信義區範例路 88 號)",
        "ics_filename": "Chen_Lin_Wedding.ics",
        "traffic_url": "#",
    },
    "ja": {
        "title": "佐藤・高橋 結婚披露宴 | 健太 & 美咲",
        "env_title": "佐藤・高橋 披露宴",
        "env_names": "健太 <span class='heart-beat'>♥</span> 美咲",
        "hero_title": "佐藤・高橋 披 露 宴",
        "hero_names": "健太<br><span class='heart-beat'>♥</span><br>美咲",
        "hero_date_solar": "令和9年 10月 9日 (土)",
        "hero_date_lunar": "旧暦 丁未年 9月10日",
        "cal_month": "令和9 年 10 月",
        "info_couple": "新郎：佐藤 健太<br>新婦：高橋 美咲",
        "info_host": "新郎側：佐藤 誠、佐藤 洋子<br>新婦側：高橋 浩、高橋 恵子",
        "info_banquet_date": "令和9年 10月 9日 (土)<br>旧暦：丁未年 9月10日<br>11:30 受付開始 / 12:30 開宴<br><br>"
                             "<strong>オーロラガーデンホテル</strong><br>台北市信義区範例路88号",
        "info_traffic": "🚇 MRT市政府駅 2番出口より徒歩5分<br>🚗 ホテル地下駐車場あり（ゲスト4時間無料）",
        "opt_kinmen_title": "【結納式】2027年8月21日（土）新婦宅にて",
        "opt_kinmen_hint": "🎉 ご都合が合えばぜひご参列ください！",
        "gcal_title": "佐藤・高橋 披露宴 - 健太 & 美咲 結婚式",
        "gcal_location": "オーロラガーデンホテル",
        "ics_summary": "佐藤・高橋 披露宴 | 健太 & 美咲 結婚式",
        "ics_location": "オーロラガーデンホテル (台北市信義区範例路88号)",
        "ics_filename": "Sato_Takahashi_Wedding_JP.ics",
        "traffic_url": "#",
    },
    "en": {
        "title": "Miller & Clarke Wedding | Daniel & Emily",
        "env_names": "Daniel<span class='heart-beat'>♥</span>Emily",
        "hero_names": "Daniel<br><span class='heart-beat'>♥</span><br>Emily",
        "hero_date_solar": "Saturday, October 9, 2027",
        "hero_date_lunar": "Lunar: Sep 10, Year of the Goat",
        "cal_month": "October 2027",
        "info_couple": "Groom: Daniel Miller<br>Bride: Emily Clarke",
        "info_host": "Groom's Parents: Robert & Susan Miller<br>Bride's Parents: James & Linda Clarke",
        "info_banquet_date": "Date: Saturday, October 9, 2027<br>Lunar: Sep 10, Year of the Goat<br>11:30 Reception / 12:30 Banquet Starts<br><br>"
                             "<strong>Aurora Garden Hotel</strong><br>No. 88, Sample Rd., Xinyi Dist., Taipei City",
        "info_traffic": "🚇 5-minute walk from MRT Taipei City Hall Station Exit 2<br>🚗 Complimentary underground parking for 4 hours",
        "opt_kinmen_title": "【Engagement Ceremony】Aug 21, 2027 (Sat) at the bride's home",
        "opt_kinmen_hint": "🎉 Family and friends are warmly welcome to join!",
        "gcal_title": "Miller & Clarke Wedding - Daniel & Emily",
        "gcal_location": "Aurora Garden Hotel",
        "ics_summary": "Miller & Clarke Wedding Banquet | Daniel & Emily",
        "ics_location": "Aurora Garden Hotel (No. 88, Sample Rd., Xinyi Dist., Taipei City)",
        "ics_filename": "Miller_Clarke_Wedding_EN.ics",
        "traffic_url": "#",
    },
}

# Plain replacements outside the dictionaries (date constants, links, decoration, the RSVP endpoint)
PLAIN = [
    ('new Date("Jan 1, 2027 12:30:00")', 'new Date("Oct 9, 2027 12:30:00")'),
    ("20270101", "20271009"),
    ("HKG ✈ KNH", "TPE ♥ HND"),
    ("NGO ✈ TPE", "HND ✈ TPE"),
    ('<div class="cal-date cal-highlight">1</div>', '<div class="cal-date">1</div>'),
    ('<div class="cal-date">9</div>', '<div class="cal-date cal-highlight">9</div>'),
    ("Wong_Wang_Wedding.ics", "Chen_Lin_Wedding.ics"),
    # The engagement box is greyed out on the live page because that day has passed; the demo shows it active
    ('<div class="kinmen-box greyed-out-section">', '<div class="kinmen-box">'),
    ('id="kinmenCheck" value="1" disabled', 'id="kinmenCheck" value="1"'),
]

# Strings from the real invitation that must not survive in the demo
FORBIDDEN = ["凱銘", "詠萱", "Hoi Ming", "Yung Hsuan", "黃王", "黄・王", "黃 王", "Wong", "Wang", "偉強", "莉梅", "金山", "惠寶", "惠宝",
             "維多麗亞", "Victoria", "ヴィクトリア", "敬業", "Jingye", "劍南", "剣南", "Jiannan", "泗湖", "Sihu", "金門", "Kinmen",
             "grandvictoria", "docs.google.com", "KNH", "20270101", "wedding-photo-"]


def js_str(s):
    return json.dumps(s, ensure_ascii=False)


html = (SRC / "index.html").read_text(encoding="utf-8")
head, sep, script = html.partition("<script>\n        const i18n")
if not sep:
    sys.exit("i18n table not found")

# --- Dictionaries: rewrite the values of the sample keys inside each language block ---
blocks = list(re.finditer(r'"(zh-TW|ja|en)": \{(.*?)\n            \}', script, re.S))
if len(blocks) != 3:
    sys.exit("expected three language blocks")
out, pos = [], 0
for m in blocks:
    lang, body = m.group(1), m.group(2)
    for key, value in SAMPLE[lang].items():
        body, n = re.subn(r'("%s": )"(?:[^"\\]|\\.)*"' % re.escape(key), lambda mm: mm.group(1) + js_str(value), body)
        if n != 1:
            sys.exit(f"{lang}.{key}: found {n} times")
    out.append(script[pos:m.start(2)] + body)
    pos = m.end(2)
script = "".join(out) + script[pos:]

# The RSVP form posts to the couple's Google Form; the demo posts nowhere
script, n = re.subn(r"const GFORM_URL = '[^']*';", "const GFORM_URL = 'about:blank';", script)
if n != 1:
    sys.exit("GFORM_URL not found")

# --- Static markup: fill every data-i18n element with the (sample) Traditional Chinese text ---
zh = {}
zh_block = re.search(r'"zh-TW": \{(.*?)\n            \}', script, re.S).group(1)
for k, v in re.findall(r'"(\w+)": ("(?:[^"\\]|\\.)*")', zh_block):
    zh[k] = json.loads(v)


def fill(m):
    key = m.group(3)
    return m.group(0) if key not in zh else f"<{m.group(1)}{m.group(2)}>{zh[key]}</{m.group(1)}>"


head = re.sub(r'<(\w+)([^>]*data-i18n="(\w+)"[^>]*)>(.*?)</\1>', fill, head, flags=re.S)
head = re.sub(r"<title([^>]*)>.*?</title>", lambda m: f"<title{m.group(1)}>{zh['title']}</title>", head)
head = re.sub(r'href="https://grandvictoria[^"]*"', 'href="#"', head)

demo = head + sep + script
for old, new in PLAIN:
    if old not in demo:
        sys.exit(f"not found: {old}")
    demo = demo.replace(old, new)

# --- Stand-in photos (SVG scenes, no real people) ---
PHOTOS = []


def couple(x, y, s, ink):
    """Two small silhouettes holding hands, feet at (x, y), scale s"""
    return (f'<g transform="translate({x} {y}) scale({s})" fill="{ink}">'
            '<circle cx="-22" cy="-118" r="13"/><path d="M-36-102h28l4 58h-7l-4 44h-8l-2-42-3 42h-8l-3-44h-7z"/>'
            '<circle cx="22" cy="-114" r="12"/><path d="M12-100h20l6 30 18 70h-68l18-70z"/>'
            '<path d="M-6-66q10 6 20 0" stroke="' + ink + '" stroke-width="5" fill="none" stroke-linecap="round"/>'
            '<path d="M36-128c6-8 16-2 10 6l-10 10-10-10c-6-8 4-14 10-6z" fill="#ff6f8f"/></g>')


def skyline(base, ink, seed):
    rects, x = [], 0
    while x < 600:
        w = 26 + (seed * 37 + x * 13) % 30
        h = 60 + (seed * 53 + x * 7) % 150
        rects.append(f'<rect x="{x}" y="{base - h}" width="{w}" height="{h + 2}"/>')
        x += w + 4
    return f'<g fill="{ink}">{"".join(rects)}</g>'


def petals(n, color, seed):
    out = []
    for i in range(n):
        px, py = (seed * 97 + i * 131) % 600, (seed * 61 + i * 89) % 640
        out.append(f'<ellipse cx="{px}" cy="{py}" rx="7" ry="4.5" fill="{color}" transform="rotate({(i * 47) % 180} {px} {py})"/>')
    return "".join(out)


PHOTOS.append(  # harbour at sunset
    '<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb37a"/><stop offset=".55" stop-color="#ff7e8a"/>'
    '<stop offset="1" stop-color="#8a4f9e"/></linearGradient>'
    '<rect width="600" height="680" fill="url(#s)"/><circle cx="300" cy="400" r="70" fill="#ffe2a8"/>'
    + skyline(430, "#5a2f63", 3) +
    '<rect y="430" width="600" height="250" fill="#6a3c78"/>'
    '<g fill="#ffe2a8" opacity=".55"><rect x="250" y="450" width="100" height="5"/><rect x="270" y="472" width="60" height="4"/><rect x="285" y="492" width="30" height="3"/></g>'
    '<rect y="560" width="600" height="120" fill="#3d2147"/>' + couple(300, 566, 1.25, "#2a1532"))
PHOTOS.append(  # city at night
    '<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#151c3d"/><stop offset="1" stop-color="#3b3f7a"/></linearGradient>'
    '<rect width="600" height="680" fill="url(#s)"/><circle cx="470" cy="120" r="42" fill="#fff2c9"/><circle cx="488" cy="108" r="38" fill="#1a2146"/>'
    + "".join(f'<circle cx="{(i * 73) % 600}" cy="{(i * 41) % 300}" r="{1 + i % 2}" fill="#fff" opacity=".8"/>' for i in range(30))
    + '<path d="M286 470V200l14-40 14 40v270z" fill="#262b57"/>' + skyline(520, "#262b57", 7)
    + "".join(f'<rect x="{(i * 53) % 590}" y="{360 + (i * 29) % 150}" width="6" height="8" fill="#ffd77a" opacity=".85"/>' for i in range(40))
    + '<rect y="520" width="600" height="160" fill="#1b1f40"/>' + couple(300, 600, 1.2, "#0d1028"))
PHOTOS.append(  # cherry blossoms
    '<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fde9ef"/><stop offset="1" stop-color="#f7c9d6"/></linearGradient>'
    '<rect width="600" height="680" fill="url(#s)"/>'
    '<path d="M0 120q160 20 260-40M600 80q-150 60-230 10" stroke="#7a4a52" stroke-width="12" fill="none" stroke-linecap="round"/>'
    + "".join(f'<circle cx="{(i * 67) % 600}" cy="{40 + (i * 37) % 170}" r="{22 + i % 3 * 8}" fill="#f59ab4" opacity=".7"/>' for i in range(26))
    + '<path d="M0 560q300-60 600 0v120H0z" fill="#efb3c4"/><path d="M250 680l40-130h20l40 130z" fill="#f9dbe3"/>'
    + petals(26, "#f37aa0", 5) + couple(300, 590, 1.2, "#6b3a4a"))
PHOTOS.append(  # beach
    '<linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fd3f4"/><stop offset="1" stop-color="#d9f2fb"/></linearGradient>'
    '<rect width="600" height="680" fill="url(#s)"/><circle cx="120" cy="130" r="48" fill="#fff6c9"/>'
    '<rect y="380" width="600" height="120" fill="#3fa7c9"/><path d="M0 480q150-24 300 0t300 0v200H0z" fill="#f4dfb8"/>'
    '<path d="M0 470q150-22 300 0t300 0" stroke="#fff" stroke-width="8" fill="none" opacity=".8"/>'
    '<path d="M150 620c-30-40 40-60 50-20 10-40 80-20 50 20l-50 46z" fill="none" stroke="#c99a5b" stroke-width="6"/>'
    + couple(390, 600, 1.2, "#2f5566"))

OUT.mkdir(parents=True, exist_ok=True)
for i, body in enumerate(PHOTOS, 1):
    (OUT / f"sample-photo-{i}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 680" width="600" height="680">{body}</svg>\n', encoding="utf-8")
    demo = demo.replace(f'src="wedding-photo-{i}.jpg"', f'src="sample-photo-{i}.svg"')

found = [s for s in FORBIDDEN if s in demo]
if found:
    sys.exit(f"real data left in the demo: {found}")
(OUT / "index.html").write_text(demo, encoding="utf-8")
# The envelope card illustration shows no one's face, so the demo keeps it
shutil.copy(SRC / "letter-illustration.png", OUT / "letter-illustration.png")
print(f"wrote {OUT}/index.html and {len(PHOTOS)} sample photos")
