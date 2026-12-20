"""Generates the UI redesign mockups (SVG) in this folder.

Run: python docs/ui-redesign/mockups.py
Every view is built from the same components below, so a change to a component shows in every mockup.
"""
from __future__ import annotations

import math
from pathlib import Path
from xml.sax.saxutils import escape

OUT = Path(__file__).resolve().parent

# ----------------------------------------------------------------------------------------------------------------
# Tokens

FONT = "Inter, 'Segoe UI', system-ui, sans-serif"
MONO = "'JetBrains Mono', Consolas, monospace"

C = {
    "void": "#0B0D10",      # stage surround
    "bg": "#121418",        # app background
    "panel": "#16191E",     # sidebar, inspector
    "bar": "#1A1D23",       # top bar, view bar, transport
    "field": "#0F1115",     # inputs
    "ctl": "#252A32",       # buttons
    "ctl_hi": "#2E343E",    # hovered / neutral selected
    "line": "#262A31",
    "line_hi": "#343A44",
    "text": "#E4E7EC",
    "text2": "#A0A7B2",
    "text3": "#6C737E",
    "accent": "#4C8DF0",
    "accent_bg": "#1C3355",
    "accent_line": "#2F5D9E",
    "warn": "#E3A948",
    "warn_bg": "#3A2E17",
    "ok": "#4CC38A",
    "ok_bg": "#163225",
    "bad": "#E5675F",
    "bad_bg": "#3A1C1B",
    "scrim": "#000000",
}

SIDEBAR_W = 248
TOP_H = 48
VIEWBAR_H = 40
TRANSPORT_H = 56
INSPECTOR_W = 336

# ----------------------------------------------------------------------------------------------------------------
# SVG basics


class Svg:
    def __init__(self, w: int, h: int, title: str):
        self.w, self.h, self.title = w, h, title
        self.parts: list[str] = []
        self.defs: list[str] = []

    def add(self, s: str) -> None:
        self.parts.append(s)

    def save(self, name: str) -> None:
        defs = "".join(self.defs)
        body = "\n".join(self.parts)
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" '
            f'viewBox="0 0 {self.w} {self.h}" font-family="{FONT}">\n'
            f"<title>{escape(self.title)}</title>\n<defs>{defs}</defs>\n"
            f'<rect width="{self.w}" height="{self.h}" fill="{C["bg"]}"/>\n{body}\n</svg>\n'
        )
        (OUT / name).write_text(svg, encoding="utf-8")


def rect(s: Svg, x, y, w, h, fill, rx=0, stroke=None, sw=1, opacity=None, extra=""):
    st = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
    op = f' opacity="{opacity}"' if opacity is not None else ""
    s.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"{st}{op}{extra}/>')


def line(s: Svg, x1, y1, x2, y2, color=None, sw=1, dash=None):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    s.add(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color or C["line"]}" stroke-width="{sw}"{d}/>')


def text(s: Svg, x, y, t, size=13, fill=None, weight=400, anchor="start", family=None, spacing=None, italic=False):
    fam = f' font-family="{family}"' if family else ""
    ls = f' letter-spacing="{spacing}"' if spacing else ""
    it = ' font-style="italic"' if italic else ""
    s.add(
        f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill or C["text"]}" font-weight="{weight}" '
        f'text-anchor="{anchor}"{fam}{ls}{it}>{escape(t)}</text>'
    )


def text_hl(s: Svg, x, y, full: str, query: str, size=13, fill=None, weight=400):
    """Text with the first match of `query` highlighted, laid out as one run."""
    i = full.lower().index(query.lower())
    pre, mid, post = full[:i], full[i:i + len(query)], full[i + len(query):]
    s.add(
        f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill or C["text"]}" font-weight="{weight}">'
        f'{escape(pre)}<tspan fill="{C["warn"]}" font-weight="700" text-decoration="underline">{escape(mid)}</tspan>'
        f"{escape(post)}</text>"
    )


def text_w(t: str, size=13, weight=400) -> float:
    """Rough advance width of a string, enough to place things after it."""
    k = 0.53 if weight < 600 else 0.58
    return len(t) * size * k


def wrap(t: str, width: float, size=13) -> list[str]:
    words, lines, cur = t.split(), [], ""
    for w in words:
        trial = (cur + " " + w).strip()
        if text_w(trial, size) > width and cur:
            lines.append(cur)
            cur = w
        else:
            cur = trial
    if cur:
        lines.append(cur)
    return lines


def paragraph(s: Svg, x, y, t, width, size=13, fill=None, lh=None) -> float:
    lh = lh or round(size * 1.5)
    for i, ln in enumerate(wrap(t, width, size)):
        text(s, x, y + i * lh, ln, size, fill)
    return y + len(wrap(t, width, size)) * lh


# ----------------------------------------------------------------------------------------------------------------
# Icons: 16x16, stroked

ICONS = {
    "search": '<circle cx="7" cy="7" r="4.5"/><path d="M10.5 10.5 L14 14"/>',
    "home": '<path d="M2.5 7.5 L8 3 L13.5 7.5 M4 6.5 V13 H12 V6.5"/>',
    "exit": '<path d="M13 8 H4 M7.5 4.5 L4 8 L7.5 11.5"/>',
    "chev_r": '<path d="M6.5 4 L10.5 8 L6.5 12"/>',
    "chev_d": '<path d="M4 6.5 L8 10.5 L12 6.5"/>',
    "chev_l": '<path d="M9.5 4 L5.5 8 L9.5 12"/>',
    "play": '<path d="M5 3.5 L12.5 8 L5 12.5 Z" fill="currentColor"/>',
    "pause": '<rect x="4.5" y="3.5" width="2.2" height="9" fill="currentColor" stroke="none"/>'
    '<rect x="9.3" y="3.5" width="2.2" height="9" fill="currentColor" stroke="none"/>',
    "replay": '<path d="M3.5 8 A4.5 4.5 0 1 0 5.1 4.6"/><path d="M3.2 2.6 V5.4 H6"/>',
    "loop": '<path d="M3 8.5 V6.5 A2 2 0 0 1 5 4.5 H12.5 M10.5 2.5 L12.5 4.5 L10.5 6.5'
    ' M13 7.5 V9.5 A2 2 0 0 1 11 11.5 H3.5 M5.5 13.5 L3.5 11.5 L5.5 9.5"/>',
    "sound": '<path d="M2.5 6 H5 L8.5 3 V13 L5 10 H2.5 Z"/><path d="M11 5.5 Q13 8 11 10.5"/>',
    "mute": '<path d="M2.5 6 H5 L8.5 3 V13 L5 10 H2.5 Z"/><path d="M11 6 L14 10 M14 6 L11 10"/>',
    "flag": '<path d="M4 14 V2.5 M4 3 H12 L10.3 5.5 L12 8 H4"/>',
    "panel_r": '<rect x="2" y="3" width="12" height="10" rx="1.5"/><path d="M10 3 V13"/>',
    "panel_l": '<rect x="2" y="3" width="12" height="10" rx="1.5"/><path d="M6 3 V13"/>',
    "reset": '<path d="M4.2 8 A3.8 3.8 0 1 0 5.4 5.2"/><path d="M5.6 2.6 V5.4 H2.8"/>',
    "plus": '<path d="M8 3 V13 M3 8 H13"/>',
    "copy": '<rect x="5.5" y="5.5" width="8" height="8" rx="1.5"/><path d="M3.5 10.5 V3.5 A1 1 0 0 1 4.5 2.5 H10.5"/>',
    "check": '<path d="M3.5 8.5 L6.5 11.5 L12.5 4.5"/>',
    "warn": '<path d="M8 2.5 L14 13 H2 Z"/><path d="M8 6.5 V9.3"/><circle cx="8" cy="11.2" r="0.6" fill="currentColor"/>',
    "info": '<circle cx="8" cy="8" r="6"/><path d="M8 7.5 V11"/><circle cx="8" cy="5.2" r="0.6" fill="currentColor"/>',
    "close": '<path d="M4 4 L12 12 M12 4 L4 12"/>',
    "folder": '<path d="M2 4.5 A1 1 0 0 1 3 3.5 H6.5 L8 5 H13 A1 1 0 0 1 14 6 V12 A1 1 0 0 1 13 13 H3 A1 1 0 0 1 2 12 Z"/>',
    "pixel": '<rect x="2.5" y="2.5" width="4.5" height="4.5"/><rect x="9" y="2.5" width="4.5" height="4.5"/>'
    '<rect x="2.5" y="9" width="4.5" height="4.5"/><rect x="9" y="9" width="4.5" height="4.5"/>',
    "camera": '<path d="M2.5 5.5 H5 L6.5 3.5 H9.5 L11 5.5 H13.5 V12.5 H2.5 Z"/><circle cx="8" cy="9" r="2.2"/>',
    "save": '<path d="M3 3 H11 L13 5 V13 H3 Z"/><path d="M5.5 3 V6 H10 V3"/><rect x="5" y="9" width="6" height="4"/>',
    "more": '<circle cx="4" cy="8" r="0.9" fill="currentColor"/><circle cx="8" cy="8" r="0.9" fill="currentColor"/>'
    '<circle cx="12" cy="8" r="0.9" fill="currentColor"/>',
    "editor": '<path d="M9 2.5 H13.5 V7 M13.5 2.5 L7.5 8.5 M11.5 9.5 V13.5 H2.5 V4.5 H6.5"/>',
    "expand": '<path d="M2.5 6 V2.5 H6 M10 2.5 H13.5 V6 M13.5 10 V13.5 H10 M6 13.5 H2.5 V10"/>',
    "cube": '<path d="M8 2.5 L13.5 5.5 V10.5 L8 13.5 L2.5 10.5 V5.5 Z M2.5 5.5 L8 8.5 L13.5 5.5 M8 8.5 V13.5"/>',
    "grid": '<rect x="2.5" y="2.5" width="4.5" height="4.5" rx="1"/><rect x="9" y="2.5" width="4.5" height="4.5" rx="1"/>'
    '<rect x="2.5" y="9" width="4.5" height="4.5" rx="1"/><rect x="9" y="9" width="4.5" height="4.5" rx="1"/>',
    "move": '<path d="M8 2 V14 M2 8 H14 M6 4 L8 2 L10 4 M6 12 L8 14 L10 12 M4 6 L2 8 L4 10 M12 6 L14 8 L12 10"/>',
    "orbit": '<ellipse cx="8" cy="8" rx="6" ry="2.6"/><circle cx="8" cy="8" r="1.6" fill="currentColor"/>'
    '<path d="M12.5 4.2 L14 5.8 L12.2 6.6"/>',
    "lock": '<rect x="3.5" y="7" width="9" height="6.5" rx="1.2"/><path d="M5.5 7 V5 A2.5 2.5 0 0 1 10.5 5 V7"/>',
    "keyboard": '<rect x="1.5" y="4" width="13" height="8" rx="1.5"/><path d="M4 7 H4.5 M7 7 H7.5 M10 7 H10.5 M5 9.5 H11"/>',
    "scene": '<rect x="2.5" y="2.5" width="11" height="11" rx="2"/><path d="M5 10.5 L7 8 L9 9.5 L11 6.5"/>',
    "play_scene": '<rect x="2.5" y="2.5" width="11" height="11" rx="2"/><path d="M6.5 5.5 L10.5 8 L6.5 10.5 Z" fill="currentColor"/>',
}


def icon(s: Svg, name: str, x, y, color=None, size=16, sw=1.5):
    k = size / 16
    s.add(
        f'<g transform="translate({x} {y}) scale({k})" fill="none" stroke="{color or C["text2"]}" '
        f'stroke-width="{sw / k:.2f}" stroke-linecap="round" stroke-linejoin="round" color="{color or C["text2"]}">'
        f"{ICONS[name]}</g>"
    )


# ----------------------------------------------------------------------------------------------------------------
# Controls


def button(s: Svg, x, y, label="", w=None, h=28, kind="secondary", icon_name=None, disabled=False, kbd=None):
    """kind: primary, secondary, ghost, danger, toggle_on."""
    fills = {
        "primary": (C["accent"], "#FFFFFF", None),
        "secondary": (C["ctl"], C["text"], None),
        "ghost": ("none", C["text2"], None),
        "toggle_on": (C["accent_bg"], "#CFE0FF", C["accent_line"]),
        "outline": ("none", C["text"], C["line_hi"]),
        "danger": (C["bad_bg"], "#FFB4AE", None),
    }
    fill, fg, stroke = fills[kind]
    if disabled:
        fill, fg, stroke = (C["ctl"] if kind != "ghost" else "none"), C["text3"], None
    tw = text_w(label, 13) if label else 0
    pad = 12 if label else 6
    iw = 16 if icon_name else 0
    gap = 6 if icon_name and label else 0
    if w is None:
        w = pad * 2 + iw + gap + tw + (text_w(kbd, 11) + 12 if kbd else 0)
    rect(s, x, y, w, h, fill, 6, stroke)
    cx = x + pad if (label or kbd) else x + (w - 16) / 2
    if w and label and not kbd and not icon_name:
        text(s, x + w / 2, y + h / 2 + 4.5, label, 13, fg, 500, "middle")
        return w
    if icon_name:
        icon(s, icon_name, cx, y + (h - 16) / 2, fg)
        cx += iw + gap
    if label:
        text(s, cx, y + h / 2 + 4.5, label, 13, fg, 500)
        cx += tw
    if kbd:
        kbd_chip(s, x + w - pad - text_w(kbd, 11) - 8, y + (h - 18) / 2, kbd)
    return w


def kbd_chip(s: Svg, x, y, k: str, light=False):
    w = text_w(k, 11) + 8
    rect(s, x, y, w, 18, "none", 4, C["line_hi"])
    text(s, x + w / 2, y + 13, k, 11, C["text3"] if not light else C["text2"], 500, "middle")
    return w


def icon_button(s: Svg, x, y, name, active=False, size=32, badge=None, color=None, tooltip=None):
    if active:
        rect(s, x, y, size, size, C["accent_bg"], 6, C["accent_line"])
    else:
        rect(s, x, y, size, size, "none", 6)
    icon(s, name, x + (size - 16) / 2, y + (size - 16) / 2, color or ("#CFE0FF" if active else C["text2"]))
    if badge:
        bw = max(16, text_w(badge, 10) + 8)
        rect(s, x + size - bw / 2 - 2, y - 4, bw, 16, C["warn"], 8)
        text(s, x + size - 2, y + 8, badge, 10, "#1A1200", 700, "middle")
    if tooltip:
        tooltip_box(s, x + size / 2, y + size + 8, tooltip)


def tooltip_box(s: Svg, cx, y, t: str, kbd=None):
    w = text_w(t, 12) + 20 + (text_w(kbd, 11) + 16 if kbd else 0)
    x = cx - w / 2
    rect(s, x, y, w, 26, "#2B3038", 6, C["line_hi"])
    text(s, x + 10, y + 17, t, 12, C["text"])
    if kbd:
        kbd_chip(s, x + w - text_w(kbd, 11) - 18, y + 4, kbd, True)


def field(s: Svg, x, y, w, value="", placeholder="", h=28, focused=False, suffix=None, prefix_icon=None,
          family=None, invalid=False, align="start"):
    stroke = C["bad"] if invalid else (C["accent"] if focused else C["line_hi"])
    rect(s, x, y, w, h, C["field"], 6, stroke)
    tx = x + 10
    if prefix_icon:
        icon(s, prefix_icon, x + 8, y + (h - 16) / 2, C["text3"])
        tx = x + 30
    if value:
        if align == "end":
            text(s, x + w - 10 - (text_w(suffix, 12) + 4 if suffix else 0), y + h / 2 + 4.5, value, 13, C["text"],
                 anchor="end", family=family)
        else:
            text(s, tx, y + h / 2 + 4.5, value, 13, C["text"], family=family)
    else:
        text(s, tx, y + h / 2 + 4.5, placeholder, 13, C["text3"])
    if focused and value:
        cx = tx + text_w(value, 13) + 1
        line(s, cx, y + 7, cx, y + h - 7, C["accent"], 1.2)
    if suffix:
        text(s, x + w - 8, y + h / 2 + 4, suffix, 12, C["text3"], anchor="end")


def dropdown(s: Svg, x, y, w, value, h=28, muted=False, prefix=None, open_=False):
    rect(s, x, y, w, h, C["ctl"], 6, C["accent"] if open_ else None)
    tx = x + 10
    if prefix:
        text(s, tx, y + h / 2 + 4.5, prefix, 12, C["text3"])
        tx += text_w(prefix, 12) + 6
    text(s, tx, y + h / 2 + 4.5, value, 13, C["text2"] if muted else C["text"])
    icon(s, "chev_d", x + w - 24, y + (h - 16) / 2, C["text3"])


def toggle(s: Svg, x, y, on: bool, label=None):
    rect(s, x, y, 30, 18, C["accent"] if on else C["ctl_hi"], 9)
    s.add(f'<circle cx="{x + (21 if on else 9)}" cy="{y + 9}" r="6.5" fill="#FFFFFF"/>')
    if label:
        text(s, x + 38, y + 13.5, label, 13, C["text"])


def segmented(s: Svg, x, y, items: list[str], active: int, h=28, w_item=None):
    ws = [w_item or (text_w(t, 12) + 20) for t in items]
    total = sum(ws) + 4
    rect(s, x, y, total, h, C["field"], 7, C["line"])
    cx = x + 2
    for i, (t, w) in enumerate(zip(items, ws)):
        if i == active:
            rect(s, cx, y + 2, w, h - 4, C["ctl_hi"], 5)
        text(s, cx + w / 2, y + h / 2 + 4, t, 12, C["text"] if i == active else C["text3"], 600 if i == active else 500,
             "middle")
        cx += w
    return total


def pill(s: Svg, x, y, t, fg, bg, size=10, h=16, weight=600):
    w = text_w(t, size, weight) + 10
    rect(s, x, y, w, h, bg, h / 2)
    text(s, x + w / 2, y + h / 2 + size * 0.36, t, size, fg, weight, "middle")
    return w


def type_tag(s: Svg, x, y, kind: str):
    colors = {"2D": ("#8FC2FF", "#1A2C44"), "UI": ("#B9A6FF", "#29223F"), "3D": ("#7FDCB5", "#173328")}
    fg, bg = colors[kind]
    rect(s, x, y, 22, 15, bg, 4)
    text(s, x + 11, y + 11, kind, 9, fg, 700, "middle")


def heading(s: Svg, x, y, t, right=None, width=None, count=None):
    text(s, x, y, t.upper(), 11, C["text3"], 600, spacing=0.8)
    if count is not None:
        text(s, x + text_w(t.upper(), 11, 600) + 14, y, str(count), 11, C["text3"], 500)
    if right and width:
        text(s, x + width, y, right, 12, C["accent"], 500, "end")


def spinner(s: Svg, cx, cy, r=14, color=None):
    color = color or C["accent"]
    s.add(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{C["line_hi"]}" stroke-width="3"/>')
    a = math.radians(-90)
    b = math.radians(150)
    x1, y1 = cx + r * math.cos(a), cy + r * math.sin(a)
    x2, y2 = cx + r * math.cos(b), cy + r * math.sin(b)
    s.add(f'<path d="M{x1:.1f} {y1:.1f} A{r} {r} 0 0 1 {x2:.1f} {y2:.1f}" fill="none" stroke="{color}" '
          f'stroke-width="3" stroke-linecap="round"/>')


def shadow_defs(s: Svg):
    s.defs.append(
        '<filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">'
        '<feDropShadow dx="0" dy="8" stdDeviation="12" flood-color="#000" flood-opacity="0.55"/></filter>'
    )


def toast(s: Svg, x, y, t: str, kind="ok", action=None, w=None):
    color = {"ok": C["ok"], "warn": C["warn"], "info": C["accent"], "bad": C["bad"]}[kind]
    w = w or text_w(t, 13) + 60 + (text_w(action, 13) + 24 if action else 0)
    rect(s, x, y, w, 40, "#22262D", 8, C["line_hi"], extra=' filter="url(#shadow)"')
    rect(s, x, y + 8, 3, 24, color, 1.5)
    icon(s, {"ok": "check", "warn": "warn", "info": "info", "bad": "warn"}[kind], x + 14, y + 12, color)
    text(s, x + 40, y + 25, t, 13, C["text"])
    if action:
        text(s, x + w - 14, y + 25, action, 13, C["accent"], 600, "end")
    return w


# ----------------------------------------------------------------------------------------------------------------
# Catalog used by all mockups

CATALOG = [
    ("folder", "Gameplay", [
        ("story", "Obstacle Course", "2D", {}),
        ("story", "Pixel Turret", "2D", {"presets": 2}),
    ]),
    ("folder", "Interface", [
        ("story", "Battery Status", "UI", {"scenarios": 2}),
        ("story", "Button States", "UI", {}),
    ]),
    ("folder", "Three D", [
        ("story", "Turntable", "3D", {}),
    ]),
]
FOLDER_OF = {st[1]: f[1] for f in CATALOG for st in f[2]}


# ----------------------------------------------------------------------------------------------------------------
# Regions


def sidebar(s: Svg, h: int, selected: str | None = "home", query: str = "", unsaved: set[str] = frozenset(),
            issues: int = 0, collapsed: set[str] = frozenset(), results: list[str] | None = None, focused_search=False):
    rect(s, 0, 0, SIDEBAR_W, h, C["panel"])
    line(s, SIDEBAR_W - 0.5, 0, SIDEBAR_W - 0.5, h, C["line"])
    # Brand row: app name, exit.
    rect(s, 14, 14, 20, 20, C["accent"], 5)
    s.add(f'<path d="M19 19 H29 M19 24 H26 M19 29 H28" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>')
    text(s, 44, 29, "Storybook", 15, C["text"], 650)
    icon_button(s, SIDEBAR_W - 44, 8, "exit")
    # Search.
    field(s, 12, 56, SIDEBAR_W - 24, query, "Search stories", 32, focused=focused_search, prefix_icon="search")
    if not query:
        kbd_chip(s, SIDEBAR_W - 38, 63, "/")
    else:
        icon(s, "close", SIDEBAR_W - 36, 64, C["text3"], 14)
    y = 104
    # Home row.
    if selected == "home" and not query:
        rect(s, 8, y, SIDEBAR_W - 16, 32, C["ctl_hi"], 6)
    icon(s, "home", 20, y + 8, C["text"] if selected == "home" else C["text2"])
    text(s, 46, y + 21, "Home", 13, C["text"] if selected == "home" else C["text2"], 500)
    y += 44
    total = sum(len(f[2]) for f in CATALOG)
    if results is not None:
        heading(s, 16, y + 4, f"{len(results)} of {total} stories match")
    else:
        heading(s, 16, y + 4, "Stories", count=total)
    y += 18
    for _, folder, stories in CATALOG:
        shown = [st for st in stories if results is None or st[1] in results]
        if results is not None and not shown:
            continue
        is_open = folder not in collapsed
        icon(s, "chev_d" if is_open else "chev_r", 14, y + 8, C["text3"], 14)
        text(s, 34, y + 20, folder, 13, C["text2"], 600)
        text(s, SIDEBAR_W - 20, y + 20, str(len(shown)), 12, C["text3"], 500, "end")
        y += 30
        if not is_open:
            continue
        for _, name, kind, meta in shown:
            sel = name == selected
            if sel:
                rect(s, 8, y, SIDEBAR_W - 16, 30, C["accent_bg"], 6)
                rect(s, 8, y + 7, 3, 16, C["accent"], 1.5)
            type_tag(s, 34, y + 8, kind)
            label = name
            if query and query.lower() in name.lower():
                text_hl(s, 64, y + 19.5, name, query, 13, C["text"] if sel else C["text2"])
            else:
                text(s, 64, y + 19.5, label, 13, C["text"] if sel else C["text2"], 500 if sel else 400)
            rx = SIDEBAR_W - 20
            if name in unsaved:
                s.add(f'<circle cx="{rx - 3}" cy="{y + 15}" r="3.5" fill="{C["warn"]}"/>')
                rx -= 14
            if meta.get("scenarios"):
                text(s, rx, y + 19.5, f'{meta["scenarios"]} scenarios', 11, C["text3"], 500, "end")
            y += 30
        y += 6
    if results is not None and not results:
        text(s, 16, y + 10, "No story matches", 13, C["text2"], 500)
        text(s, 16, y + 30, f"“{query}”. Search looks at titles", 12, C["text3"])
        text(s, 16, y + 47, "and folder names.", 12, C["text3"])
    # Footer: session report.
    line(s, 0, h - 52, SIDEBAR_W, h - 52, C["line"])
    icon(s, "flag", 20, h - 34, C["text2"])
    text(s, 46, h - 21, "Session report", 13, C["text2"], 500)
    if issues:
        pill(s, SIDEBAR_W - 46, h - 34, str(issues), "#1A1200", C["warn"], 11, 18, 700)
    else:
        text(s, SIDEBAR_W - 20, h - 21, "0", 12, C["text3"], 500, "end")


def top_bar(s: Svg, x0, x1, crumbs: list[str], title: str, inspector_open=True, show_inspector_toggle=True,
            right_extra=None, subtitle=None):
    rect(s, x0, 0, x1 - x0, TOP_H, C["bar"])
    line(s, x0, TOP_H - 0.5, x1, TOP_H - 0.5, C["line"])
    x = x0 + 20
    for c in crumbs:
        text(s, x, 30, c, 13, C["text3"], 500)
        x += text_w(c, 13) + 8
        icon(s, "chev_r", x, 19, C["text3"], 12)
        x += 18
    text(s, x, 30, title, 15, C["text"], 650)
    x += text_w(title, 15, 650) + 12
    if subtitle:
        subtitle(x)
    rx = x1 - 12
    if show_inspector_toggle:
        rx -= 32
        icon_button(s, rx, 8, "panel_r", active=inspector_open)
    if right_extra:
        right_extra(s, rx)


def stage_bg(s: Svg, x0, y0, x1, y1):
    s.defs.append(
        '<pattern id="dots" width="16" height="16" patternUnits="userSpaceOnUse">'
        f'<circle cx="1" cy="1" r="1" fill="{C["line"]}"/></pattern>'
    )
    rect(s, x0, y0, x1 - x0, y1 - y0, C["void"])
    rect(s, x0, y0, x1 - x0, y1 - y0, "url(#dots)")


def view_bar(s: Svg, x0, x1, y, tabs=None, active_tab=0, left_hint=None, resolution=None, scale=None,
             scale_kind="normal", pixel=None, camera=None):
    rect(s, x0, y, x1 - x0, VIEWBAR_H, C["bar"])
    line(s, x0, y + VIEWBAR_H - 0.5, x1, y + VIEWBAR_H - 0.5, C["line"])
    x = x0 + 16
    if tabs:
        text(s, x, y + 25, "Scenario", 12, C["text3"], 500)
        x += 64
        for i, t in enumerate(tabs):
            w = text_w(t, 13) + 24
            if i == active_tab:
                rect(s, x, y + 6, w, 28, C["ctl_hi"], 6)
                line(s, x + 10, y + VIEWBAR_H - 1.5, x + w - 10, y + VIEWBAR_H - 1.5, C["accent"], 2)
            text(s, x + w / 2, y + 24.5, t, 13, C["text"] if i == active_tab else C["text3"], 500, "middle")
            text(s, x + w / 2, y + 24.5, "", 13)
            x += w + 4
        kbd_chip(s, x + 4, y + 11, "1–" + str(len(tabs)))
    elif camera:
        icon(s, camera[0], x, y + 12, C["text3"])
        text(s, x + 24, y + 25, camera[1], 12, C["text3"])
    elif left_hint:
        text(s, x, y + 25, left_hint, 12, C["text3"])
    rx = x1 - 12
    if pixel is not None:
        on, fixed = pixel
        w = 118
        rx -= w
        if fixed:
            # Set by the story's definition: shown on, and locked.
            w = 140
            rx -= 22
            rect(s, rx, y + 6, w, 28, C["accent_bg"], 6)
            icon(s, "pixel", rx + 10, y + 12, "#9DB8E0")
            text(s, rx + 32, y + 24.5, "Pixel-perfect", 12, "#9DB8E0", 500)
            icon(s, "lock", rx + w - 24, y + 12, "#9DB8E0", 14)
        else:
            rect(s, rx, y + 6, w, 28, C["accent_bg"] if on else "none", 6, C["accent_line"] if on else C["line_hi"])
            icon(s, "pixel", rx + 10, y + 12, "#CFE0FF" if on else C["text2"])
            text(s, rx + 32, y + 24.5, "Pixel-perfect", 12, "#CFE0FF" if on else C["text2"], 500)
        rx -= 8
    if scale:
        fg, bg = {"normal": (C["text2"], C["ctl"]), "int": ("#8FE0B8", C["ok_bg"]), "down": (C["warn"], C["warn_bg"])}[
            scale_kind]
        w = text_w(scale, 12, 600) + 20
        rx -= w
        rect(s, rx, y + 8, w, 24, bg, 12)
        text(s, rx + w / 2, y + 24, scale, 12, fg, 600, "middle")
        rx -= 8
    if resolution:
        w = 228
        rx -= w
        dropdown(s, rx, y + 6, w, resolution[1], prefix=resolution[0])


def transport(s: Svg, x0, x1, y, playing=True, t=0.9, dur: float | None = 5.0, speed=2, loop=True, sound=False,
              ended=False, disabled=False):
    rect(s, x0, y, x1 - x0, TRANSPORT_H, C["bar"])
    if disabled:
        s.add('<g opacity="0.35">')
    line(s, x0, y + 0.5, x1, y + 0.5, C["line"])
    cy = y + TRANSPORT_H / 2
    x = x0 + 14
    icon_button(s, x, cy - 16, "replay")
    x += 36
    # Play / pause is the main control.
    rect(s, x, cy - 18, 36, 36, C["accent"] if not playing else C["ctl_hi"], 18)
    icon(s, "pause" if playing else "play", x + 10, cy - 8, "#FFFFFF" if not playing else C["text"])
    x += 48
    # Timeline.
    tx0 = x + 4
    tx1 = x1 - 330
    if dur:
        frac = min(t / dur, 1.0)
        rect(s, tx0, cy - 2, tx1 - tx0, 4, C["ctl_hi"], 2)
        rect(s, tx0, cy - 2, (tx1 - tx0) * frac, 4, C["accent"] if not ended else C["text3"], 2)
        s.add(f'<circle cx="{tx0 + (tx1 - tx0) * frac}" cy="{cy}" r="6" fill="#FFFFFF"/>')
        text(s, tx1 + 14, cy + 4.5, f"{t:.1f} / {dur:.1f} s", 12, C["text2"], 500, family=MONO)
    else:
        # No duration: the story runs until replayed.
        line(s, tx0, cy, tx1, cy, C["ctl_hi"], 2, "2 5")
        text(s, tx0, cy - 9, "", 11)
        text(s, tx1 + 14, cy + 4.5, f"{t:.1f} s", 12, C["text2"], 500, family=MONO)
    x = x1 - 236
    segmented(s, x, cy - 14, ["¼×", "½×", "1×"], speed, w_item=38)
    x += 126
    rect(s, x, cy - 16, 64, 32, C["accent_bg"] if loop else "none", 6, C["accent_line"] if loop else C["line_hi"])
    icon(s, "loop", x + 10, cy - 8, "#CFE0FF" if loop else C["text3"])
    text(s, x + 32, cy + 4.5, "Auto", 12, "#CFE0FF" if loop else C["text3"], 500)
    x += 72
    icon_button(s, x, cy - 16, "sound" if sound else "mute")
    if disabled:
        s.add("</g>")


def inspector(s: Svg, x0, y0, h, blocks: list, footer=None):
    rect(s, x0, y0, INSPECTOR_W, h - y0, C["panel"])
    line(s, x0 + 0.5, y0, x0 + 0.5, h, C["line"])
    x = x0 + 16
    w = INSPECTOR_W - 32
    y = y0 + 20
    footer_h = footer[0] if footer else 0
    for kind, data in blocks:
        if kind == "about":
            text(s, x, y + 8, data["title"], 14, C["text"], 650)
            y = paragraph(s, x, y + 30, data["text"], w, 13, C["text2"], 20) + 8
        elif kind == "preset":
            heading(s, x, y + 10, "Preset")
            icon_button(s, x + w - 28, y - 4, "more", size=28)
            y += 22
            dropdown(s, x, y, w, data["value"], h=32, muted=data.get("muted", False), open_=data.get("open", False))
            if data.get("modified"):
                pill(s, x + w - 110, y + 8, "edited", C["warn"], C["warn_bg"])
            y += 32 + 22
        elif kind == "params":
            heading(s, x, y + 10, "Params", "Reset all" if data.get("reset_all") else None, w, len(data["rows"]))
            y += 26
            for row in data["rows"]:
                y = param_row(s, x, y, w, row)
            y += 8
        elif kind == "actions":
            heading(s, x, y + 10, "Actions", width=w, count=len(data["buttons"]))
            y += 24
            bx = x
            for i, b in enumerate(data["buttons"]):
                bw = (w - 8) / 2 if len(data["buttons"]) > 1 else w
                if i % 2 == 0 and i:
                    y += 36
                    bx = x
                button(s, bx, y, b, w=bw, h=30, kind="secondary")
                bx += bw + 8
            y += 42
            if data.get("output"):
                rect(s, x, y, w, 46, C["field"], 6, C["line"])
                text(s, x + 10, y + 18, data["output"][0], 11, C["text3"], family=MONO)
                text(s, x + 10, y + 36, data["output"][1], 12, C["text"], family=MONO)
                y += 46 + 14
            y += 8
        elif kind == "note":
            icon(s, data.get("icon", "info"), x, y, C["text3"])
            y = paragraph(s, x + 24, y + 12, data["text"], w - 24, 12, C["text3"], 18) + 8
        elif kind == "empty":
            rect(s, x, y, w, data.get("h", 120), "none", 8, C["line_hi"], extra=' stroke-dasharray="4 4"')
            text(s, x + w / 2, y + 44, data["title"], 13, C["text2"], 600, "middle")
            for i, ln in enumerate(data["lines"]):
                text(s, x + w / 2, y + 66 + i * 18, ln, 12, C["text3"], anchor="middle")
            y += data.get("h", 120) + 16
        elif kind == "skeleton":
            for bw in data:
                rect(s, x, y, bw, 12, C["ctl"], 4)
                y += 22
            y += 10
        elif kind == "space":
            y += data
    if footer:
        footer[1](s, x0, h - footer_h)
    return y


def param_row(s: Svg, x, y, w, row: dict) -> float:
    changed = row.get("changed", False)
    label = row["label"]
    lx = x
    if changed:
        s.add(f'<circle cx="{x + 3}" cy="{y + 9}" r="3" fill="{C["warn"]}"/>')
        lx += 12
    text(s, lx, y + 13, label, 13, C["text"], 500)
    tx = lx + text_w(label, 13, 500) + 8
    if row.get("source"):
        pill(s, tx, y + 2, row["source"], C["text2"], C["ctl"], 10, 16, 500)
    if changed:
        icon(s, "reset", x + w - 16, y + 2, C["text2"], 14)
        if row.get("reset_hint"):
            tooltip_box(s, x + w - 92, y + 20, "Back to authored value 0.6")
    y += 22
    kind = row["kind"]
    if kind == "slider":
        v, lo, hi = row["value"], row["min"], row["max"]
        sw = w - 104
        frac = (v - lo) / (hi - lo)
        rect(s, x, y + 12, sw, 4, C["ctl_hi"], 2)
        rect(s, x, y + 12, sw * frac, 4, C["warn"] if changed else C["accent"], 2)
        s.add(f'<circle cx="{x + sw * frac}" cy="{y + 14}" r="7" fill="#FFFFFF"/>')
        field(s, x + w - 92, y, 92, row["text"], suffix=row.get("unit"), align="end")
        y += 28
    elif kind == "vector":
        n = len(row["value"])
        fw = (w - 8 * (n - 1)) / n
        for i, (axis, val) in enumerate(zip("xyzw", row["value"])):
            fx = x + i * (fw + 8)
            rect(s, fx, y, fw, 28, C["field"], 6, C["line_hi"])
            text(s, fx + 9, y + 18.5, axis, 12, ["#E5675F", "#6DCB6D", "#5B8DEF", "#C9A2FF"][i], 700)
            text(s, fx + fw - 10, y + 18.5, val, 13, C["text"], anchor="end", family=MONO)
        y += 28
    elif kind == "color":
        rect(s, x, y, 44, 28, row["value"], 6, C["line_hi"])
        field(s, x + 52, y, w - 52, row["value"].upper().lstrip("#") + "FF", family=MONO)
        y += 28
    elif kind == "enum":
        dropdown(s, x, y, w, row["value"])
        y += 28
    elif kind == "bool":
        toggle(s, x, y + 5, row["value"], "On" if row["value"] else "Off")
        y += 28
    elif kind == "text":
        field(s, x, y, w, row["value"])
        y += 28
    elif kind == "readonly":
        rect(s, x, y, w, 28, "none", 6, C["line"])
        text(s, x + 10, y + 18.5, row["value"], 13, C["text3"], family=MONO)
        y += 28
    return y + 16


def dirty_footer(files: list[str], state="dirty", editor=False):
    """state: dirty, saved, failed."""

    def draw(s: Svg, x0, y):
        h = s.h - y
        rect(s, x0, y, INSPECTOR_W, h, "#1B1E24")
        line(s, x0, y + 0.5, x0 + INSPECTOR_W, y + 0.5, C["line_hi"])
        x = x0 + 16
        w = INSPECTOR_W - 32
        if state == "dirty":
            s.add(f'<circle cx="{x + 4}" cy="{y + 22}" r="4" fill="{C["warn"]}"/>')
            text(s, x + 16, y + 27, f"{len(files)} unsaved file" + ("s" if len(files) > 1 else ""), 13, C["text"], 600)
            icon(s, "info", x + w - 16, y + 14, C["text3"])
            yy = y + 50
            for f in files:
                icon(s, "save", x, yy - 12, C["text3"], 14)
                text(s, x + 22, yy, f[0], 12, C["text2"], family=MONO)
                text(s, x + w, yy, f[1], 12, C["text3"], anchor="end")
                yy += 20
            bw = (w - 8) / 2
            button(s, x, yy + 4, "Revert", w=bw, h=32, kind="outline")
            button(s, x + bw + 8, yy + 4, "Save", w=bw, h=32, kind="primary", kbd=None)
            text(s, x + w / 2, yy + 58, ("The editor reloads saved files." if editor else
                                         "Close these files in the editor before saving."), 11, C["text3"],
                 anchor="middle")
        elif state == "saved":
            icon(s, "check", x, y + 14, C["ok"])
            text(s, x + 24, y + 27, "Saved", 13, C["text"], 600)
            text(s, x + w, y + 27, "just now", 12, C["text3"], anchor="end")
            yy = y + 50
            for f in files:
                text(s, x + 24, yy, f[0], 12, C["text2"], family=MONO)
                yy += 20
            if editor:
                icon(s, "editor", x, yy - 6, C["accent"], 14)
                text(s, x + 24, yy + 6, "Reloaded in the editor", 12, C["accent"])
        elif state == "failed":
            icon(s, "warn", x, y + 14, C["bad"])
            text(s, x + 24, y + 27, "Save failed", 13, C["text"], 600)
            yy = y + 50
            for f in files:
                text(s, x + 24, yy, f[0], 12, C["text2"], family=MONO)
                text(s, x + 24, yy + 18, f[1], 12, C["bad"])
                yy += 40
            button(s, x, yy, "Retry", w=w, h=32, kind="secondary")

    return draw


# ----------------------------------------------------------------------------------------------------------------
# Story pictures (what runs in the preview)


def frame_box(s: Svg, x0, y0, x1, y1, design: tuple[int, int], scale: float | None = None, label=None,
              integer=False):
    """Fits the design resolution into the stage; returns the preview rect."""
    aw, ah = x1 - x0 - 64, y1 - y0 - 72
    k = scale if scale else min(aw / design[0], ah / design[1])
    if integer:
        k = max(1, math.floor(min(aw / design[0], ah / design[1])))
    w, h = design[0] * k, design[1] * k
    x = x0 + (x1 - x0 - w) / 2
    y = y0 + (y1 - y0 - h) / 2 - 10
    rect(s, x - 1, y - 1, w + 2, h + 2, "none", 0, C["line_hi"])
    if label:
        text(s, x + w / 2, y + h + 26, label, 12, C["text3"], 500, "middle", family=MONO)
    return x, y, w, h, k


def pic_obstacle(s: Svg, x, y, w, h):
    rect(s, x, y, w, h, "#0F1A26")
    step = w / 14
    for i in range(1, 14):
        line(s, x + i * step, y, x + i * step, y + h, "#16283A")
    for j in range(1, int(h / step) + 1):
        line(s, x, y + j * step, x + w, y + j * step, "#16283A")
    rect(s, x + w * 0.47, y + h * 0.23, w * 0.07, h * 0.55, "#3E5E80")
    s.add(f'<circle cx="{x + w * 0.13}" cy="{y + h * 0.5}" r="{w * 0.024}" fill="#4FD8B4"/>')
    s.add(f'<circle cx="{x + w * 0.13}" cy="{y + h * 0.5}" r="{w * 0.008}" fill="#1E5A4B"/>')
    s.add(f'<circle cx="{x + w * 0.86}" cy="{y + h * 0.5}" r="{w * 0.035}" fill="#5A4024" stroke="#F0B04A" stroke-width="2"/>')
    s.add(f'<path d="M{x + w * 0.16} {y + h * 0.5} C {x + w * 0.35} {y + h * 0.1}, {x + w * 0.6} {y + h * 0.1}, '
          f'{x + w * 0.8} {y + h * 0.45}" fill="none" stroke="#4FD8B4" stroke-width="1.5" stroke-dasharray="4 5" opacity="0.6"/>')


def pic_turret(s: Svg, x, y, w, h, k):
    """320x180 design, drawn on whole design pixels."""
    g = []
    def px(cx, cy, cw, ch, col):
        g.append(f'<rect x="{x + cx * k}" y="{y + cy * k}" width="{cw * k}" height="{ch * k}" fill="{col}"/>')
    px(0, 0, 320, 180, "#1B1D3A")
    for i, (sx, sy) in enumerate([(30, 20), (90, 34), (150, 14), (210, 40), (270, 22), (300, 60), (60, 70)]):
        px(sx, sy, 1, 1, "#8E93D6")
    px(0, 148, 320, 32, "#5A3F2B")
    px(0, 148, 320, 2, "#8A6440")
    for i in range(0, 320, 16):
        px(i + 4, 156, 3, 2, "#4A3322")
    # Turret on its cell.
    px(32, 136, 14, 12, "#3E4C5E")
    px(34, 134, 10, 2, "#56687E")
    px(44, 138, 10, 4, "#8DA3BE")
    px(36, 140, 4, 4, "#F0C060")
    # Bullets.
    for bx in (78, 120, 162, 204, 246, 288):
        px(bx, 139, 4, 2, "#FFC74D")
        px(bx - 3, 139, 3, 2, "#B5762A")
    s.add('<g shape-rendering="crispEdges">' + "".join(g) + "</g>")


def pic_battery(s: Svg, x, y, w, h, pct=15, low=True):
    rect(s, x, y, w, h, "#0A0F16")
    cw = w * 0.42
    f = cw / 445
    ch = 290 * f
    cx, cy = x + (w - cw) / 2, y + (h - ch) / 2
    rect(s, cx, cy, cw, ch, "#132232", cw * 0.04)
    text(s, cx + 36 * f, cy + 58 * f, "Battery status", 26 * f, "#9FB3C8", 600)
    text(s, cx + 36 * f, cy + 150 * f, f"{pct}%", 64 * f, "#F3F6FA", 700)
    rect(s, cx + 36 * f, cy + 186 * f, 372 * f, 10 * f, "#0C1622", 5 * f)
    rect(s, cx + 36 * f, cy + 186 * f, 372 * f * pct / 100, 10 * f, "#E5675F" if low else "#3FD3A6", 5 * f)
    rect(s, cx + 36 * f, cy + 215 * f, 372 * f, 46 * f, "#0E1722", 4 * f)
    text(s, cx + 222 * f, cy + 246 * f, "Recharge", 20 * f, "#C9D3DE", 600, "middle")
    if low:
        text(s, cx + 408 * f, cy + 58 * f, "LOW", 16 * f, "#E5675F", 700, "end")


def pic_turntable(s: Svg, x, y, w, h):
    rect(s, x, y, w, h, "#0C1119")
    cx, cy = x + w / 2, y + h * 0.58
    s.add(f'<ellipse cx="{cx}" cy="{cy + 40}" rx="{w * 0.15}" ry="{w * 0.05}" fill="#29344A"/>')
    s.add(f'<ellipse cx="{cx}" cy="{cy + 28}" rx="{w * 0.15}" ry="{w * 0.05}" fill="#38455F"/>')
    a = w * 0.085
    top = [(cx, cy - 2.1 * a), (cx + 1.15 * a, cy - 1.45 * a), (cx, cy - 0.8 * a), (cx - 1.15 * a, cy - 1.45 * a)]
    left = [(cx - 1.15 * a, cy - 1.45 * a), (cx, cy - 0.8 * a), (cx, cy + 0.55 * a), (cx - 1.15 * a, cy - 0.1 * a)]
    right = [(cx, cy - 0.8 * a), (cx + 1.15 * a, cy - 1.45 * a), (cx + 1.15 * a, cy - 0.1 * a), (cx, cy + 0.55 * a)]
    for pts, col in ((top, "#4FC7B0"), (left, "#2E8A79"), (right, "#24705F")):
        s.add(f'<polygon points="{" ".join(f"{px:.1f},{py:.1f}" for px, py in pts)}" fill="{col}"/>')
    # Orbit hint.
    s.add(f'<ellipse cx="{cx}" cy="{cy - 0.6 * a}" rx="{w * 0.22}" ry="{w * 0.07}" fill="none" stroke="{C["accent"]}" '
          f'stroke-width="1" stroke-dasharray="3 6" opacity="0.45"/>')


def pic_gallery(s: Svg, x, y, w, h):
    rect(s, x, y, w, h, "#10141A")
    f = w / 1280
    text(s, x + 32 * f, y + 52 * f, "Buttons", 22 * f, "#E8ECF1", 700)
    text(s, x + 32 * f, y + 78 * f, "Every state of the primary and secondary button.", 14 * f, "#8C96A3")
    states = [("Normal", "#3A7BE0", "#FFFFFF", None), ("Hover", "#4C8DF0", "#FFFFFF", None),
              ("Pressed", "#2E62B4", "#DCE8FF", None), ("Focused", "#3A7BE0", "#FFFFFF", "#9CC2FF"),
              ("Disabled", "#26303C", "#5D6875", None), ("Loading", "#3A7BE0", "#FFFFFF", None)]
    cw, chh = 380 * f, 150 * f
    for i, (name, bg, fg, ring) in enumerate(states):
        col, row = i % 3, i // 3
        cx = x + 32 * f + col * (cw + 20 * f)
        cy = y + 104 * f + row * (chh + 56 * f)
        rect(s, cx, cy, cw, chh, "#171C24", 8 * f, "#252C37")
        text(s, cx + 16 * f, cy + 28 * f, name, 14 * f, "#C9D1DB", 600)
        bx, by, bw, bh = cx + cw / 2 - 90 * f, cy + 60 * f, 180 * f, 44 * f
        if ring:
            rect(s, bx - 4 * f, by - 4 * f, bw + 8 * f, bh + 8 * f, "none", 10 * f, ring, 2 * f)
        rect(s, bx, by, bw, bh, bg, 6 * f)
        if name == "Loading":
            spinner(s, bx + bw / 2, by + bh / 2, 9 * f, "#FFFFFF")
        else:
            text(s, bx + bw / 2, by + bh / 2 + 5 * f, "Continue", 15 * f, fg, 600, "middle")
        text(s, cx, cy + chh + 22 * f, {"Focused": "Keyboard focus ring: 2 px outside.",
                                        "Disabled": "No hover, no pointer.",
                                        "Loading": "Replaces the label; same width."}.get(name, ""), 12 * f, "#6E7884")


# ----------------------------------------------------------------------------------------------------------------
# Whole views


def story_view(name: str, title: str, *, selected: str, crumbs: list[str], picture, design, view: dict,
               play: dict, blocks: list | None, footer=None, inspector_open=True, sidebar_kw=None, overlays=(),
               w=1600, h=900, top_right=None, subtitle=None, frame_label=None, integer=False, scale=None):
    s = Svg(w, h, title)
    shadow_defs(s)
    sidebar(s, h, selected, **(sidebar_kw or {}))
    x1 = w - INSPECTOR_W if inspector_open else w
    top_bar(s, SIDEBAR_W, w, crumbs, selected if selected != "home" else "Home", inspector_open, True,
            top_right, subtitle)
    view_bar(s, SIDEBAR_W, x1, TOP_H, **view)
    sy0, sy1 = TOP_H + VIEWBAR_H, h - TRANSPORT_H
    stage_bg(s, SIDEBAR_W, sy0, x1, sy1)
    if picture:
        bx, by, bw, bh, k = frame_box(s, SIDEBAR_W, sy0, x1, sy1, design, scale, frame_label, integer)
        picture(s, bx, by, bw, bh, k)
    transport(s, SIDEBAR_W, x1, sy1, **play)
    if inspector_open and blocks is not None:
        inspector(s, x1, TOP_H, h, blocks, footer)
    for o in overlays:
        o(s, SIDEBAR_W, sy0, x1, sy1)
    s.save(name)
    return s


def obstacle_blocks(output=None, speed=220, changed=False):
    return [
        ("about", {"title": "Obstacle Course", "text": "Click to move the marker around the wall and into the ring."
                   " Change Move Speed, or press Replay to start over."}),
        ("params", {"rows": [
            {"label": "Move Speed", "kind": "slider", "value": speed, "min": 0, "max": 600, "text": str(speed),
             "unit": "px/s", "changed": changed},
            {"label": "Marker Color", "kind": "color", "value": "#4FD8B4"},
            {"label": "Path", "kind": "enum", "value": "Curved"},
            {"label": "Show Trail", "kind": "bool", "value": True},
        ], "reset_all": changed}),
        ("actions", {"buttons": ["Teleport to goal", "Drop obstacle"], "output": output}),
    ]


def main():
    # 01 Home ------------------------------------------------------------------------------------------------
    s = Svg(1600, 900, "Home")
    shadow_defs(s)
    sidebar(s, 900, "home", issues=0)
    top_bar(s, SIDEBAR_W, 1600, [], "Home", show_inspector_toggle=False)
    home_content(s, SIDEBAR_W, TOP_H, 1600, 900)
    s.save("01-home.svg")

    # 02 Home, first run ---------------------------------------------------------------------------------------
    s = Svg(1600, 900, "Home: no stories yet")
    shadow_defs(s)
    empty_sidebar(s, 900)
    top_bar(s, SIDEBAR_W, 1600, [], "Home", show_inspector_toggle=False)
    home_empty(s, SIDEBAR_W, TOP_H, 1600, 900)
    s.save("02-home-empty.svg")

    # 03 Search results, 04 no match ------------------------------------------------------------------------------
    s = Svg(1600, 900, "Search")
    shadow_defs(s)
    sidebar(s, 900, None, query="stat", results=["Battery Status", "Button States"], focused_search=True)
    top_bar(s, SIDEBAR_W, 1600, [], "Search", show_inspector_toggle=False)
    home_content(s, SIDEBAR_W, TOP_H, 1600, 900, search=("stat", ["Battery Status", "Button States"]))
    s.save("03-search.svg")

    s = Svg(1600, 900, "Search: no match")
    shadow_defs(s)
    sidebar(s, 900, None, query="slime", results=[], focused_search=True)
    top_bar(s, SIDEBAR_W, 1600, [], "Search", show_inspector_toggle=False)
    search_empty(s, SIDEBAR_W, TOP_H, 1600, 900, "slime")
    s.save("04-search-empty.svg")

    # 05 2D story playing ---------------------------------------------------------------------------------------
    story_view(
        "05-story-2d.svg", "2D story playing", selected="Obstacle Course", crumbs=["Gameplay"],
        picture=lambda s, x, y, w, h, k: pic_obstacle(s, x, y, w, h), design=(1280, 720),
        frame_label="1280 × 720  ·  0.71×",
        view={"camera": ("move", "Scene camera"), "resolution": ("Resolution", "Story · 1280 × 720"),
              "scale": "0.71×", "pixel": (False, False)},
        play={"playing": True, "t": 3.4, "dur": None, "speed": 2, "loop": True},
        blocks=obstacle_blocks(output=("Teleport to goal · 12:04:31", "Reached the ring in 0.0 s")),
    )

    # 06 Pixel-perfect 2D, preset, edited params -----------------------------------------------------------------
    story_view(
        "06-story-pixel.svg", "Pixel-art story with presets", selected="Pixel Turret", crumbs=["Gameplay"],
        picture=pic_turret, design=(320, 180), integer=True,
        frame_label="320 × 180  ·  2× whole pixels",
        view={"camera": ("move", "Pan camera  ·  drag to pan, wheel zooms 1× steps, F refocuses"),
              "resolution": ("Resolution", "Project · 320 × 180"), "scale": "2×", "scale_kind": "int",
              "pixel": (True, True)},
        play={"playing": True, "t": 2.1, "dur": 6.0, "speed": 2, "loop": True},
        blocks=[
            ("about", {"title": "Pixel Turret", "text": "A turret on a 320 × 180 field. Try the presets, then tune"
                       " the fire rate."}),
            ("preset", {"value": "Rapid fire", "modified": True}),
            ("params", {"rows": [
                {"label": "Fire Interval", "kind": "slider", "value": 0.25, "min": 0.05, "max": 2.0, "text": "0.25",
                 "unit": "s", "changed": True},
                {"label": "Bullet Speed", "kind": "slider", "value": 240, "min": 20, "max": 400, "text": "240",
                 "unit": "px/s", "changed": True},
                {"label": "Turret Cell", "kind": "vector", "value": ["4", "17"]},
                {"label": "Bullet Color", "kind": "color", "value": "#FFC74D"},
            ], "reset_all": True}),
            ("actions", {"buttons": ["Fire now"]}),
        ],
    )

    # 07 UI story with scenarios, downscaled ----------------------------------------------------------------------
    story_view(
        "07-story-ui-scenarios.svg", "UI story with scenarios", selected="Battery Status", crumbs=["Interface"],
        picture=lambda s, x, y, w, h, k: pic_battery(s, x, y, w, h, 15, True), design=(1920, 1080),
        frame_label="1920 × 1080  ·  0.48×",
        view={"tabs": ["Low charge", "Normal charge"], "active_tab": 0,
              "resolution": ("Resolution", "Story · 1920 × 1080"), "scale": "0.48×  downscaled",
              "scale_kind": "down"},
        play={"playing": True, "t": 0.9, "dur": None, "speed": 2, "loop": False},
        blocks=[
            ("about", {"title": "Battery Status", "text": "Adjust the charge in the inspector, or press Recharge in"
                       " the preview."}),
            ("params", {"rows": [
                {"label": "Charge", "kind": "slider", "value": 15, "min": 0, "max": 100, "text": "15", "unit": "%"},
                {"label": "Label", "kind": "text", "value": "Battery status"},
                {"label": "Theme", "kind": "enum", "value": "Dark"},
            ]}),
            ("actions", {"buttons": ["Add 10% charge", "Drain"]}),
            ("note", {"text": "Downscaled: the preview is smaller than the story's 1920 × 1080. Pick a smaller"
                      " resolution, or widen the window, to see it at 1×."}),
        ],
    )

    # 08 3D story, unsaved .tres -----------------------------------------------------------------------------------
    story_view(
        "08-story-3d-unsaved.svg", "3D story with unsaved resource edits", selected="Turntable",
        crumbs=["Three D"], picture=lambda s, x, y, w, h, k: pic_turntable(s, x, y, w, h), design=(16, 9),
        scale=None, frame_label=None,
        view={"camera": ("orbit", "Orbit camera  ·  drag to orbit, right-drag pans, wheel zooms, F refocuses")},
        play={"playing": True, "t": 4.2, "dur": 8.0, "speed": 2, "loop": True},
        sidebar_kw={"unsaved": {"Turntable"}},
        blocks=[
            ("about", {"title": "Turntable", "text": "Change Spin Speed to see the turntable respond live. Save"
                       " writes it to turntable_settings.tres."}),
            ("params", {"rows": [
                {"label": "Spin Speed", "kind": "slider", "value": 1.8, "min": 0, "max": 6, "text": "1.8",
                 "unit": "rad/s", "changed": True, "source": ".tres"},
                {"label": "Tilt", "kind": "slider", "value": 12, "min": -45, "max": 45, "text": "12", "unit": "°",
                 "source": ".tres", "changed": True},
                {"label": "Box Size", "kind": "vector", "value": ["1.0", "1.0", "1.0"]},
                {"label": "Mesh", "kind": "readonly", "value": "BoxMesh (not editable)"},
            ], "reset_all": True}),
        ],
        footer=(178, dirty_footer([("turntable_settings.tres", "2 values")])),
    )

    # 09 Saved, started from the editor: preset menu open -----------------------------------------------------------
    def preset_menu(s, x0, y0, x1, y1):
        x = 1600 - INSPECTOR_W + 16
        y = TOP_H + 20 + 22 + 140 + 32 + 4
        w = INSPECTOR_W - 32
        items = [("Authored values", False, None), ("Rapid fire", True, None), ("High ground, slow", False, None),
                 None, ("Copy values as preset", False, "copy"), ("Add as preset in editor", False, "editor")]
        hh = 6 + sum(32 if it else 9 for it in items) + 6
        rect(s, x, y, w, hh, "#22262D", 8, C["line_hi"], extra=' filter="url(#shadow)"')
        yy = y + 6
        for it in items:
            if it is None:
                line(s, x + 8, yy + 4.5, x + w - 8, yy + 4.5, C["line_hi"])
                yy += 9
                continue
            label, sel, ic = it
            if label == "Add as preset in editor":
                rect(s, x + 4, yy, w - 8, 32, C["accent_bg"], 5)
            if sel:
                icon(s, "check", x + 12, yy + 8, C["accent"])
            if ic:
                icon(s, ic, x + 12, yy + 8, C["text2"])
            text(s, x + 38, yy + 21, label, 13, C["text"])
            if label == "Add as preset in editor":
                text(s, x + w - 12, yy + 21, "editor", 11, C["text3"], anchor="end")
            yy += 32

    story_view(
        "09-story-editor-linked.svg", "Started from the editor: saved, preset menu", selected="Pixel Turret",
        crumbs=["Gameplay"], picture=pic_turret, design=(320, 180), integer=True,
        frame_label="320 × 180  ·  2× whole pixels",
        view={"camera": ("move", "Pan camera  ·  drag to pan, wheel zooms 1× steps, F refocuses"),
              "resolution": ("Resolution", "Project · 320 × 180"), "scale": "2×", "scale_kind": "int",
              "pixel": (True, True)},
        play={"playing": True, "t": 2.1, "dur": 6.0, "speed": 2, "loop": True},
        top_right=editor_chip,
        blocks=[
            ("about", {"title": "Pixel Turret", "text": "A turret on a 320 × 180 field. Try the presets, then tune"
                       " the fire rate."}),
            ("preset", {"value": "Rapid fire", "open": True}),
            ("params", {"rows": [
                {"label": "Fire Interval", "kind": "slider", "value": 0.1, "min": 0.05, "max": 2.0, "text": "0.10",
                 "unit": "s"},
                {"label": "Bullet Speed", "kind": "slider", "value": 240, "min": 20, "max": 400, "text": "240",
                 "unit": "px/s"},
            ]}),
        ],
        footer=(110, dirty_footer([("turret_tuning.tres", "")], "saved", editor=True)),
        overlays=[preset_menu,
                  lambda s, x0, y0, x1, y1: toast(s, x0 + 24, y1 - 56, "Saved turret_tuning.tres. The editor reloaded it.",
                                                  "ok")],
    )

    # 10 Paused at the end, slow speed, auto-replay off ------------------------------------------------------------
    def ended_overlay(s, x0, y0, x1, y1):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 - 10
        rect(s, cx - 150, cy - 56, 300, 112, "#1C2027", 10, C["line_hi"], extra=' filter="url(#shadow)"')
        text(s, cx, cy - 22, "Finished at 8.0 s", 15, C["text"], 650, "middle")
        text(s, cx, cy, "Auto-replay is off.", 12, C["text3"], anchor="middle")
        button(s, cx - 64, cy + 14, "Replay", w=128, h=32, kind="primary", icon_name="replay")

    story_view(
        "10-story-ended.svg", "Story ended, auto-replay off", selected="Turntable", crumbs=["Three D"],
        picture=lambda s, x, y, w, h, k: (pic_turntable(s, x, y, w, h), rect(s, x, y, w, h, "#000000", 0,
                                                                              opacity=0.45)),
        design=(16, 9),
        view={"camera": ("orbit", "Orbit camera  ·  drag to orbit, right-drag pans, wheel zooms, F refocuses")},
        play={"playing": False, "t": 8.0, "dur": 8.0, "speed": 0, "loop": False, "sound": True, "ended": True},
        blocks=[
            ("about", {"title": "Turntable", "text": "Change Spin Speed to see the turntable respond live. Save"
                       " writes it to turntable_settings.tres."}),
            ("params", {"rows": [
                {"label": "Spin Speed", "kind": "slider", "value": 0.6, "min": 0, "max": 6, "text": "0.6",
                 "unit": "rad/s", "source": ".tres"},
                {"label": "Tilt", "kind": "slider", "value": 0, "min": -45, "max": 45, "text": "0", "unit": "°",
                 "source": ".tres"},
            ]}),
        ],
        overlays=[ended_overlay,
                  lambda s, x0, y0, x1, y1: pill(s, x0 + 16, y0 + 14, "PAUSED  ·  ¼ SPEED", C["warn"], C["warn_bg"], 11,
                                                 24, 700)],
    )

    # 11 Loading ---------------------------------------------------------------------------------------------------
    def loading(s, x0, y0, x1, y1):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        spinner(s, cx, cy - 16, 16)
        text(s, cx, cy + 24, "Loading Turntable…", 13, C["text2"], 500, "middle")
        text(s, cx, cy + 44, "res://stories/three_d/turntable.story.tscn", 11, C["text3"], anchor="middle", family=MONO)

    s = story_view(
        "11-story-loading.svg", "Loading a story", selected="Turntable", crumbs=["Three D"], picture=None,
        design=(16, 9), view={"left_hint": ""},
        play={"playing": False, "t": 0.0, "dur": None, "speed": 2, "loop": True, "disabled": True},
        blocks=[("skeleton", [180, 290, 250]), ("space", 18), ("skeleton", [120, 300]), ("space", 10),
                ("skeleton", [140, 300])],
        overlays=[loading],
    )

    # 12 Failed ----------------------------------------------------------------------------------------------------
    def failed(s, x0, y0, x1, y1):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 - 20
        w = 520
        x = cx - w / 2
        rect(s, x, cy - 110, w, 236, "#1A1D23", 10, C["line_hi"])
        rect(s, x, cy - 110, w, 4, C["bad"], 2)
        icon(s, "warn", x + 24, cy - 82, C["bad"], 20)
        text(s, x + 56, cy - 66, "This scene isn't a story yet", 16, C["text"], 650)
        text(s, x + 24, cy - 36, "res://stories/interface/button_states.story.tscn", 12, C["text2"], family=MONO)
        paragraph(s, x + 24, cy - 8, "It has no StoryDefinition node. Add one directly under the scene's root, then"
                  " open the story again.", w - 48, 13, C["text2"], 20)
        button(s, x + 24, cy + 58, "Try again", h=32, kind="primary", icon_name="replay")
        button(s, x + 140, cy + 58, "Copy path", h=32, kind="secondary", icon_name="copy")
        text(s, x + 24, cy + 116, "Also shown for: missing file, not a scene, a collection with no scenarios.", 11,
             C["text3"])

    story_view(
        "12-story-failed.svg", "Story failed to open", selected="Button States", crumbs=["Interface"], picture=None,
        design=(16, 9), view={"left_hint": ""},
        play={"playing": False, "t": 0.0, "dur": None, "speed": 2, "loop": True, "disabled": True},
        blocks=[("empty", {"title": "Nothing to inspect", "lines": ["Params and actions appear once", "the story opens."],
                           "h": 120})],
        overlays=[failed],
    )

    # 13 Focus mode: inspector and sidebar hidden, story without params -----------------------------------------------
    s = Svg(1600, 900, "Focus mode")
    shadow_defs(s)
    rect(s, 0, 0, 1600, TOP_H, C["bar"])
    line(s, 0, TOP_H - 0.5, 1600, TOP_H - 0.5, C["line"])
    icon_button(s, 8, 8, "panel_l")

    text(s, 52, 30, "Interface", 13, C["text3"], 500)
    icon(s, "chev_r", 114, 17, C["text3"], 12)
    text(s, 130, 30, "Button States", 15, C["text"], 650)
    icon_button(s, 1600 - 44, 8, "panel_r")
    icon_button(s, 1600 - 84, 8, "flag")
    view_bar(s, 0, 1600, TOP_H, left_hint="Story list and inspector hidden: S and I bring them back. This gallery story has no params.",
             resolution=("Resolution", "Story · 1280 × 720"), scale="0.95×", scale_kind="down")
    stage_bg(s, 0, TOP_H + VIEWBAR_H, 1600, 900 - TRANSPORT_H)
    bx, by, bw, bh, k = frame_box(s, 0, TOP_H + VIEWBAR_H, 1600, 900 - TRANSPORT_H, (1280, 720), None,
                                  "1280 × 720  ·  0.95×")
    pic_gallery(s, bx, by, bw, bh)
    transport(s, 0, 1600, 900 - TRANSPORT_H, playing=True, t=12.5, dur=None, loop=False)

    s.save("13-focus-mode.svg")

    # 14 Report drawer --------------------------------------------------------------------------------------------
    s = Svg(1600, 900, "Session report drawer")
    shadow_defs(s)
    sidebar(s, 900, "Battery Status", issues=2)
    top_bar(s, SIDEBAR_W, 1600, ["Interface"], "Battery Status")
    view_bar(s, SIDEBAR_W, 1600 - INSPECTOR_W, TOP_H, tabs=["Low charge", "Normal charge"], active_tab=0,
             resolution=("Resolution", "Story · 1920 × 1080"), scale="0.48×  downscaled", scale_kind="down")
    stage_bg(s, SIDEBAR_W, TOP_H + VIEWBAR_H, 1600 - INSPECTOR_W, 900 - TRANSPORT_H)
    bx, by, bw, bh, k = frame_box(s, SIDEBAR_W, TOP_H + VIEWBAR_H, 1600 - INSPECTOR_W, 900 - TRANSPORT_H, (1920, 1080))
    pic_battery(s, bx, by, bw, bh, 15, True)
    transport(s, SIDEBAR_W, 1600 - INSPECTOR_W, 900 - TRANSPORT_H, playing=True, t=0.9, dur=None, loop=False)
    inspector(s, 1600 - INSPECTOR_W, TOP_H, 900, [("about", {"title": "Battery Status", "text": "Adjust the charge."})])
    rect(s, 0, 0, 1600, 900, C["scrim"], opacity=0.55)
    report_drawer(s, 1600, 900)
    s.save("14-report.svg")

    # 15 Narrow window ---------------------------------------------------------------------------------------------
    narrow(1024, 640)

    # 16-17 Editor plugin ---------------------------------------------------------------------------------------------
    editor_dialogs()
    editor_menus()

    # 00 Anatomy -----------------------------------------------------------------------------------------------------
    anatomy()


def editor_chip(s: Svg, rx):
    """Shown in the top bar while an editor with the plugin is listening."""
    label = "Linked to editor"
    w = text_w(label, 12, 500) + 40
    x = rx - w - 10
    rect(s, x, 12, w, 24, C["ok_bg"], 12)
    s.add(f'<circle cx="{x + 14}" cy="24" r="4" fill="{C["ok"]}"/>')
    text(s, x + 26, 28, label, 12, "#8FE0B8", 500)


# ----------------------------------------------------------------------------------------------------------------
# Home


def card(s: Svg, x, y, w, name, kind, picture, meta=None, continue_=False, highlight=None):
    h = w * 9 / 16 + 48
    rect(s, x, y, w, h, "#1A1D23", 8, C["accent_line"] if continue_ else C["line"])
    pw, ph = w - 12, (w - 12) * 9 / 16
    s.add(f'<clipPath id="c{int(x)}{int(y)}"><rect x="{x + 6}" y="{y + 6}" width="{pw}" height="{ph}" rx="5"/></clipPath>')
    s.add(f'<g clip-path="url(#c{int(x)}{int(y)})">')
    if picture:
        picture(s, x + 6, y + 6, pw, ph)
    else:
        rect(s, x + 6, y + 6, pw, ph, "#0F1216")
        icon(s, "scene", x + w / 2 - 12, y + 6 + ph / 2 - 20, C["text3"], 24)
        text(s, x + w / 2, y + 6 + ph / 2 + 22, "No preview yet", 12, C["text3"], anchor="middle")
    s.add("</g>")
    type_tag(s, x + 12, y + ph + 22, kind)
    if highlight:
        text_hl(s, x + 42, y + ph + 34, name, highlight, 14, C["text"], 600)
    else:
        text(s, x + 42, y + ph + 34, name, 14, C["text"], 600)
    if meta:
        text(s, x + w - 12, y + ph + 34, meta, 12, C["text3"], anchor="end")
    return h


PICS = {
    "Obstacle Course": lambda s, x, y, w, h: pic_obstacle(s, x, y, w, h),
    "Pixel Turret": lambda s, x, y, w, h: pic_turret(s, x, y, w, h, w / 320),
    "Battery Status": lambda s, x, y, w, h: pic_battery(s, x, y, w, h, 15, True),
    "Button States": None,  # shows the "no preview yet" card state
    "Turntable": lambda s, x, y, w, h: pic_turntable(s, x, y, w, h),
}
KIND = {st[1]: st[2] for f in CATALOG for st in f[2]}
META = {"Battery Status": "2 scenarios", "Pixel Turret": "2 presets"}


def home_content(s: Svg, x0, y0, x1, y1, search=None):
    x = x0 + 40
    w = x1 - x0 - 80
    y = y0 + 44
    if search:
        q, found = search
        text(s, x, y + 10, f"{len(found)} stories match “{q}”", 24, C["text"], 700)
        text(s, x, y + 38, "Enter opens the first match. Esc clears the search.", 13, C["text3"])
        y += 76
        cw = 300
        for i, name in enumerate(found):
            card(s, x + i * (cw + 20), y, cw, name, KIND[name], PICS[name], META.get(name), highlight=q)
            text(s, x + i * (cw + 20), y + cw * 9 / 16 + 80, FOLDER_OF[name], 12, C["text3"])
        rect(s, x - 4, y - 4, cw + 8, cw * 9 / 16 + 66, "none", 10, C["accent"], 2)
        return
    text(s, x, y + 10, "Stories", 28, C["text"], 700)
    text(s, x, y + 40, "5 stories in 3 folders  ·  res://stories", 13, C["text3"])
    # Continue: the last story, large.
    cy = y + 70
    rect(s, x, cy, w, 150, "#171A20", 10, C["line"])
    pw = 240
    s.add(f'<clipPath id="cont"><rect x="{x + 10}" y="{cy + 10}" width="{pw}" height="{pw * 9 / 16}" rx="6"/></clipPath>')
    s.add('<g clip-path="url(#cont)">')
    pic_turret(s, x + 10, cy + 10, pw, pw * 9 / 16, pw / 320)
    s.add("</g>")
    text(s, x + pw + 32, cy + 40, "CONTINUE", 11, C["text3"], 600, spacing=0.8)
    text(s, x + pw + 32, cy + 70, "Pixel Turret", 20, C["text"], 700)
    text(s, x + pw + 32, cy + 96, "Gameplay  ·  opened yesterday  ·  preset “Rapid fire”", 13, C["text3"])
    button(s, x + w - 160, cy + 50, "Open", w=136, h=36, kind="primary", icon_name="play")
    text(s, x + w - 92, cy + 106, "or press Enter", 12, C["text3"], anchor="middle")
    y = cy + 182
    cw = (w - 3 * 20) / 4
    for _, folder, stories in CATALOG:
        icon(s, "chev_d", x - 2, y - 4, C["text3"], 14)
        text(s, x + 20, y + 8, folder, 15, C["text"], 650)
        text(s, x + 28 + text_w(folder, 15, 650), y + 8, str(len(stories)), 13, C["text3"])
        line(s, x + 48 + text_w(folder, 15, 650), y + 3, x + w, y + 3, C["line"])
        y += 24
        for i, (_, name, kind, meta) in enumerate(stories):
            hh = card(s, x + i * (cw + 20), y, cw, name, kind, PICS[name],
                      META.get(name))
        y += hh + 28
        if y > y1 - 60:
            break


def home_empty(s: Svg, x0, y0, x1, y1):
    cx = (x0 + x1) / 2
    y = y0 + 150
    rect(s, cx - 36, y, 72, 72, C["accent_bg"], 18)
    icon(s, "folder", cx - 18, y + 18, "#CFE0FF", 36)
    text(s, cx, y + 120, "No stories yet", 24, C["text"], 700, "middle")
    text(s, cx, y + 150, "Storybook looks for *.story.tscn files under res://stories.", 14, C["text2"], anchor="middle")
    w = 640
    x = cx - w / 2
    yy = y + 190
    rect(s, x, yy, w, 210, "#171A20", 10, C["line"])
    steps = [
        ("1", "Save a scene as res://stories/<folder>/<name>.story.tscn."),
        ("2", "Add a StoryDefinition node directly under its root."),
        ("3", "Press Refresh, or reopen Storybook."),
    ]
    for i, (n, t) in enumerate(steps):
        sy = yy + 28 + i * 40
        s.add(f'<circle cx="{x + 34}" cy="{sy + 8}" r="12" fill="{C["ctl_hi"]}"/>')
        text(s, x + 34, sy + 12.5, n, 12, C["text"], 700, "middle")
        text(s, x + 58, sy + 13, t, 14, C["text"])
    line(s, x + 20, yy + 150, x + w - 20, yy + 150, C["line"])
    icon(s, "info", x + 22, yy + 170, C["text3"])
    text(s, x + 46, yy + 182, "With the editor plugin on: Project > Tools > Storybook: New Story…", 13, C["text3"])
    button(s, cx - 130, yy + 236, "Refresh", w=120, h=36, kind="primary", icon_name="replay")
    button(s, cx + 10, yy + 236, "Change folder…", w=150, h=36, kind="secondary")
    text(s, cx, yy + 300, "storybook/stories_root in Project Settings", 12, C["text3"], anchor="middle", family=MONO)


def empty_sidebar(s: Svg, h):
    rect(s, 0, 0, SIDEBAR_W, h, C["panel"])
    line(s, SIDEBAR_W - 0.5, 0, SIDEBAR_W - 0.5, h, C["line"])
    rect(s, 14, 14, 20, 20, C["accent"], 5)
    s.add('<path d="M19 19 H29 M19 24 H26 M19 29 H28" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>')
    text(s, 44, 29, "Storybook", 15, C["text"], 650)
    icon_button(s, SIDEBAR_W - 44, 8, "exit")
    field(s, 12, 56, SIDEBAR_W - 24, "", "Search stories", 32, prefix_icon="search")
    rect(s, 8, 104, SIDEBAR_W - 16, 32, C["ctl_hi"], 6)
    icon(s, "home", 20, 112, C["text"])
    text(s, 46, 125, "Home", 13, C["text"], 500)
    heading(s, 16, 152, "Stories", count=0)
    text(s, 16, 180, "Nothing under res://stories.", 12, C["text3"])
    line(s, 0, h - 52, SIDEBAR_W, h - 52, C["line"])
    icon(s, "flag", 20, h - 34, C["text2"])
    text(s, 46, h - 21, "Session report", 13, C["text2"], 500)
    text(s, SIDEBAR_W - 20, h - 21, "0", 12, C["text3"], 500, "end")


def search_empty(s: Svg, x0, y0, x1, y1, q):
    cx = (x0 + x1) / 2
    y = y0 + 220
    icon(s, "search", cx - 20, y, C["text3"], 40)
    text(s, cx, y + 86, f"No story matches “{q}”", 22, C["text"], 700, "middle")
    text(s, cx, y + 116, "Search looks at story titles and folder names.", 14, C["text2"], anchor="middle")
    button(s, cx - 70, y + 146, "Clear search", w=140, h=34, kind="secondary", kbd=None)
    text(s, cx, y + 204, "Esc", 12, C["text3"], anchor="middle")


# ----------------------------------------------------------------------------------------------------------------
# Report


def report_drawer(s: Svg, W, H):
    w = 440
    x = W - w
    rect(s, x, 0, w, H, C["panel"], extra=' filter="url(#shadow)"')
    line(s, x + 0.5, 0, x + 0.5, H, C["line_hi"])
    text(s, x + 24, 34, "Session report", 17, C["text"], 700)
    pill(s, x + 168, 21, "2 issues", "#1A1200", C["warn"], 11, 18, 700)
    icon_button(s, W - 48, 14, "close")
    line(s, x, 60, W, 60, C["line"])
    # Composer.
    y = 84
    heading(s, x + 24, y, "New issue")
    y += 16
    rect(s, x + 24, y, w - 48, 52, C["field"], 8, C["line"])
    type_tag(s, x + 36, y + 10, "UI")
    text(s, x + 66, y + 22, "Battery Status", 13, C["text"], 600)
    text(s, x + 66 + text_w("Battery Status", 13, 600) + 8, y + 22, "·  Low charge", 13, C["text3"])
    text(s, x + 36, y + 41, "interface/battery_status.story.tscn", 11, C["text3"], family=MONO)
    y += 64
    rect(s, x + 24, y, w - 48, 120, C["field"], 8, C["accent"])
    paragraph(s, x + 36, y + 24, "The LOW label overlaps the percentage when the panel is narrower than 360 px.",
              w - 72, 13, C["text"], 20)
    line(s, x + 36 + text_w("narrower than 360 px.", 13), y + 32, x + 36 + text_w("narrower than 360 px.", 13), y + 48,
         C["accent"], 1.2)
    y += 132
    text(s, x + 24, y + 18, "Ctrl+Enter adds the issue", 12, C["text3"])
    button(s, W - 24 - 112, y, "Add issue", w=112, h=32, kind="primary", icon_name="plus")
    y += 56
    line(s, x, y, W, y, C["line"])
    y += 28
    heading(s, x + 24, y, "This session", count=2)
    y += 16
    issues = [
        ("Pixel Turret", "2D", "Rapid fire", "12:01",
         "Bullets spawn one pixel above the muzzle at 3× zoom."),
        ("Turntable", "3D", None, "11:47",
         "Spin Speed 0 still drifts slowly; expected a full stop."),
    ]
    for name, kind, extra, t, body in issues:
        rect(s, x + 24, y, w - 48, 108, "#1B1F25", 8, C["line"])
        type_tag(s, x + 36, y + 12, kind)
        text(s, x + 66, y + 24, name, 13, C["text"], 600)
        if extra:
            text(s, x + 66 + text_w(name, 13, 600) + 8, y + 24, "·  " + extra, 12, C["text3"])
        text(s, W - 36, y + 24, t, 12, C["text3"], anchor="end", family=MONO)
        paragraph(s, x + 36, y + 50, body, w - 72, 13, C["text2"], 19)
        text(s, x + 36, y + 94, "Open story", 12, C["accent"], 500)
        y += 120
    # Footer.
    line(s, x, H - 64, W, H - 64, C["line"])
    text(s, x + 24, H - 27, "Kept until you close Storybook.", 12, C["text3"])
    button(s, W - 24 - 168, H - 48, "Copy as Markdown", w=168, h=32, kind="secondary", icon_name="copy")


# ----------------------------------------------------------------------------------------------------------------
# Narrow window


def narrow(W, H):
    s = Svg(W, H, "Narrow window")
    shadow_defs(s)
    rail = 52
    rect(s, 0, 0, rail, H, C["panel"])
    line(s, rail - 0.5, 0, rail - 0.5, H, C["line"])
    rect(s, 16, 14, 20, 20, C["accent"], 5)
    s.add('<path d="M21 19 H31 M21 24 H28 M21 29 H30" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>')
    for i, (ic, active) in enumerate((("search", False), ("home", False), ("grid", True))):
        icon_button(s, 10, 56 + i * 44, ic, active)
    icon_button(s, 10, H - 44, "flag", badge="2")
    top_bar(s, rail, W, [], "Pixel Turret", inspector_open=True)
    x1 = W
    view_bar(s, rail, x1, TOP_H, camera=("move", "Pan camera"), scale="2×", scale_kind="int", pixel=(True, True))
    sy0, sy1 = TOP_H + VIEWBAR_H, H - TRANSPORT_H
    stage_bg(s, rail, sy0, x1, sy1)
    bx, by, bw, bh, k = frame_box(s, rail, sy0, x1, sy1, (320, 180), integer=True, label="320 × 180  ·  2×")
    pic_turret(s, bx, by, bw, bh, k)
    # Compact transport.
    y = sy1
    rect(s, rail, y, W - rail, TRANSPORT_H, C["bar"])
    line(s, rail, y + 0.5, W, y + 0.5, C["line"])
    cy = y + TRANSPORT_H / 2
    icon_button(s, rail + 12, cy - 16, "replay")
    rect(s, rail + 50, cy - 18, 36, 36, C["ctl_hi"], 18)
    icon(s, "pause", rail + 60, cy - 8, C["text"])
    rect(s, rail + 100, cy - 2, W - rail - 330, 4, C["ctl_hi"], 2)
    rect(s, rail + 100, cy - 2, (W - rail - 330) * 0.35, 4, C["accent"], 2)
    text(s, W - 218, cy + 4.5, "2.1 / 6.0 s", 12, C["text2"], family=MONO)
    dropdown(s, W - 130, cy - 14, 68, "1×")
    icon_button(s, W - 48, cy - 16, "mute")
    # Inspector as a sheet over the stage.
    sw = 320
    sx = W - sw
    rect(s, rail, TOP_H, W - rail, H - TOP_H, C["scrim"], opacity=0.35)
    rect(s, sx, TOP_H, sw, H - TOP_H, C["panel"], extra=' filter="url(#shadow)"')
    line(s, sx + 0.5, TOP_H, sx + 0.5, H, C["line_hi"])
    text(s, sx + 16, TOP_H + 30, "Inspector", 14, C["text"], 650)
    icon_button(s, W - 44, TOP_H + 10, "close")
    global INSPECTOR_W
    keep = INSPECTOR_W
    INSPECTOR_W = sw
    s.parts.append(f'<g>')
    inspector_body = [
        ("preset", {"value": "Rapid fire"}),
        ("params", {"rows": [
            {"label": "Fire Interval", "kind": "slider", "value": 0.1, "min": 0.05, "max": 2.0, "text": "0.10",
             "unit": "s"},
            {"label": "Bullet Speed", "kind": "slider", "value": 240, "min": 20, "max": 400, "text": "240",
             "unit": "px/s"},
            {"label": "Turret Cell", "kind": "vector", "value": ["4", "17"]},
        ]}),
        ("actions", {"buttons": ["Fire now"]}),
    ]
    x = sx + 16
    y = TOP_H + 56
    for kind, data in inspector_body:
        if kind == "preset":
            heading(s, x, y + 10, "Preset")
            dropdown(s, x, y + 22, sw - 32, data["value"], h=32)
            y += 76
        elif kind == "params":
            heading(s, x, y + 10, "Params", count=len(data["rows"]))
            y += 26
            for row in data["rows"]:
                y = param_row(s, x, y, sw - 32, row)
        elif kind == "actions":
            heading(s, x, y + 18, "Actions", count=1)
            button(s, x, y + 32, "Fire now", w=sw - 32, h=30)
    s.parts.append("</g>")
    INSPECTOR_W = keep
    text(s, sx + 16, H - 20, "Below 1200 px the inspector opens over the preview (I).", 11, C["text3"])
    s.save("15-narrow.svg")


# ----------------------------------------------------------------------------------------------------------------
# Editor plugin


ED = {"bg": "#21252B", "panel": "#282C34", "bar": "#1D2026", "line": "#353A44", "text": "#D7DBE2", "text2": "#9AA1AC"}


def editor_frame(s: Svg, W, H, menu_open=None):
    rect(s, 0, 0, W, H, ED["bg"])
    rect(s, 0, 0, W, 34, ED["bar"])
    x = 14
    for m in ("Scene", "Project", "Debug", "Editor", "Help"):
        if m == menu_open:
            rect(s, x - 8, 4, text_w(m, 13) + 16, 26, "#353B46", 4)
        text(s, x, 22, m, 13, ED["text"])
        x += text_w(m, 13) + 24
    text(s, W / 2, 22, "2D   3D   Script   AssetLib", 13, ED["text2"], anchor="middle")
    text(s, W - 14, 22, "Godot editor (simplified)", 12, "#5E6570", anchor="end")
    # FileSystem dock.
    rect(s, 0, 34, 300, H - 34, ED["panel"])
    line(s, 300, 34, 300, H, ED["line"])
    text(s, 14, 58, "FileSystem", 13, ED["text"], 600)
    tree = [(0, "folder", "res://"), (1, "folder", "addons"), (1, "folder", "stories"), (2, "folder", "gameplay"),
            (3, "scene", "obstacle_course.story.tscn"), (3, "scene", "pixel_turret.story.tscn"),
            (2, "folder", "interface"), (3, "scene", "battery_status.story.tscn"), (2, "folder", "three_d"),
            (3, "scene", "turntable.story.tscn"), (1, "folder", "src")]
    for i, (d, ic, name) in enumerate(tree):
        yy = 80 + i * 26
        icon(s, ic, 14 + d * 16, yy, "#8DB5E8" if ic == "folder" else ED["text2"], 14)
        text(s, 36 + d * 16, yy + 12, name, 13, ED["text"])
    return tree


def editor_menus():
    W, H = 1600, 900
    s = Svg(W, H, "Editor plugin menus")
    shadow_defs(s)
    rect(s, 0, 0, W, H, "#17191E")
    panels = [
        ("Project > Tools", 40),
        ("FileSystem: a story file", 560),
        ("FileSystem: a folder > Create New", 1080),
    ]
    pw, ph = 480, 640
    for title, px in panels:
        py = 90
        pill(s, px, py - 40, title.upper(), "#C9D1DB", "#2B3039", 11, 22, 600)
        rect(s, px, py, pw, ph, ED["bg"], 8, ED["line"])
        s.add(f'<clipPath id="p{px}"><rect x="{px}" y="{py}" width="{pw}" height="{ph}" rx="8"/></clipPath>')
    # Panel 1: menu bar, Project menu, Tools submenu.
    px, py = 40, 90
    s.add(f'<g clip-path="url(#p{px})">')
    rect(s, px, py, pw, 34, ED["bar"])
    x = px + 14
    for m in ("Scene", "Project", "Debug", "Editor", "Help"):
        if m == "Project":
            rect(s, x - 8, py + 4, text_w(m, 13) + 16, 26, "#353B46", 4)
        text(s, x, py + 22, m, 13, ED["text"])
        x += text_w(m, 13) + 24
    mx, my, mw = px + 56, py + 34, 230
    items = ["Project Settings…", "Version Control", "Export…", "Open User Data Folder", "Tools",
             "Reload Current Project", "Quit to Project List"]
    rect(s, mx, my, mw, len(items) * 30 + 12, "#2B3039", 6, ED["line"], extra=' filter="url(#shadow)"')
    for i, it in enumerate(items):
        yy = my + 6 + i * 30
        if it == "Tools":
            rect(s, mx + 4, yy, mw - 8, 30, "#3B4F6E", 4)
            icon(s, "chev_r", mx + mw - 26, yy + 7, ED["text"], 14)
        text(s, mx + 16, yy + 20, it, 13, ED["text"])
    sx, sy, sw = px + 40, my + 6 + 5 * 30 + 6, 420
    sub = [("plus", "Storybook: New Story…", "Ctrl+Alt+N", False),
           ("play_scene", "Storybook: Run Storybook", "Ctrl+Alt+B", False),
           ("play", "Storybook: Run Current Scene in Storybook", "Ctrl+Alt+R", True)]
    rect(s, sx, sy, sw, len(sub) * 34 + 12, "#2B3039", 6, ED["line"], extra=' filter="url(#shadow)"')
    for i, (ic, label, key, hi) in enumerate(sub):
        yy = sy + 6 + i * 34
        if hi:
            rect(s, sx + 4, yy, sw - 8, 34, "#3B4F6E", 4)
        icon(s, ic, sx + 14, yy + 9, ED["text"], 16)
        text(s, sx + 42, yy + 22, label, 13, ED["text"])
        text(s, sx + sw - 14, yy + 22, key, 12, ED["text2"], anchor="end")
    s.add("</g>")
    notes1 = ["Shortcuts are proposals.", "“Run Current Scene…” is greyed out", "when the open scene isn't a story."]
    for i, n in enumerate(notes1):
        text(s, px + 20, py + ph - 70 + i * 20, n, 13, "#AAB1BB")
    # Panel 2: file dock with a context menu on a story.
    px = 560
    s.add(f'<g clip-path="url(#p{px})">')
    text(s, px + 14, py + 26, "FileSystem", 13, ED["text"], 600)
    tree = [(0, "folder", "res://"), (1, "folder", "stories"), (2, "folder", "gameplay"),
            (3, "scene", "obstacle_course.story.tscn"), (3, "scene", "pixel_turret.story.tscn"),
            (2, "folder", "interface"), (2, "folder", "three_d")]
    for i, (d, ic, name) in enumerate(tree):
        yy = py + 48 + i * 26
        if name.startswith("pixel_turret"):
            rect(s, px + 4, yy - 5, pw - 8, 24, "#3B4F6E", 4)
        icon(s, ic, px + 14 + d * 16, yy, "#8DB5E8" if ic == "folder" else ED["text2"], 14)
        text(s, px + 36 + d * 16, yy + 12, name, 13, ED["text"])
    cx, cy, cw = px + 150, py + 48 + 4 * 26 + 22, 250
    ctx = [("Open", None), ("Run in Storybook", "play"), None, ("Copy Path", None), ("Copy UID", None),
           ("Rename…", None), ("Duplicate…", None), None, ("Delete", None)]
    hh = sum(30 if c else 9 for c in ctx) + 12
    rect(s, cx, cy, cw, hh, "#2B3039", 6, ED["line"], extra=' filter="url(#shadow)"')
    yy = cy + 6
    for c in ctx:
        if c is None:
            line(s, cx + 8, yy + 4.5, cx + cw - 8, yy + 4.5, ED["line"])
            yy += 9
            continue
        label, ic = c
        if ic:
            rect(s, cx + 4, yy, cw - 8, 30, "#3B4F6E", 4)
            icon(s, ic, cx + 14, yy + 7, "#9CC2FF", 16)
        text(s, cx + 42, yy + 20, label, 13, ED["text"])
        yy += 30
    s.add("</g>")
    for i, n in enumerate(["Only on *.story.tscn files.", "Plays Storybook on that story."]):
        text(s, px + 20, py + ph - 50 + i * 20, n, 13, "#AAB1BB")
    # Panel 3: Create New on a folder.
    px = 1080
    s.add(f'<g clip-path="url(#p{px})">')
    text(s, px + 14, py + 26, "FileSystem", 13, ED["text"], 600)
    tree = [(0, "folder", "res://"), (1, "folder", "stories"), (2, "folder", "enemies"), (2, "folder", "gameplay")]
    for i, (d, ic, name) in enumerate(tree):
        yy = py + 48 + i * 26
        if name == "enemies":
            rect(s, px + 4, yy - 5, pw - 8, 24, "#3B4F6E", 4)
        icon(s, ic, px + 14 + d * 16, yy, "#8DB5E8", 14)
        text(s, px + 36 + d * 16, yy + 12, name, 13, ED["text"])
    m1x, m1y, m1w = px + 110, py + 48 + 2 * 26 + 20, 170
    rect(s, m1x, m1y, m1w, 4 * 30 + 12, "#2B3039", 6, ED["line"], extra=' filter="url(#shadow)"')
    for i, label in enumerate(("Create New", "Copy Path", "Rename…", "Delete")):
        yy = m1y + 6 + i * 30
        if i == 0:
            rect(s, m1x + 4, yy, m1w - 8, 30, "#3B4F6E", 4)
            icon(s, "chev_r", m1x + m1w - 26, yy + 8, ED["text"], 14)
        text(s, m1x + 16, yy + 20, label, 13, ED["text"])
    ox, oy, ow = m1x + m1w - 4, m1y + 6, 200
    for i, (label, ic, hi) in enumerate((("Folder…", "folder", False), ("Scene…", "scene", False),
                                         ("Script…", "editor", False), ("Resource…", "save", False),
                                         ("Story…", "plus", True))):
        if i == 0:
            rect(s, ox, oy, ow, 5 * 30 + 12, "#2B3039", 6, ED["line"], extra=' filter="url(#shadow)"')
        yy = oy + 6 + i * 30
        if hi:
            rect(s, ox + 4, yy, ow - 8, 30, "#3B4F6E", 4)
        icon(s, ic, ox + 14, yy + 7, "#9CC2FF" if hi else ED["text2"], 16)
        text(s, ox + 42, yy + 20, label, 13, ED["text"])
    s.add("</g>")
    for i, n in enumerate(["Opens New Story with this folder", "filled in (16-editor-new-story)."]):
        text(s, px + 20, py + ph - 50 + i * 20, n, 13, "#AAB1BB")
    s.save("17-editor-menus.svg")


def editor_dialogs():
    W, H = 1600, 900
    s = Svg(W, H, "Editor plugin: New Story dialog")
    shadow_defs(s)
    editor_frame(s, W, H)
    rect(s, 300, 34, W - 300, H - 34, "#30353E")
    rect(s, 0, 0, W, H, "#000000", opacity=0.45)
    states = [
        ("Valid", "Slime Patrol", "res://stories/enemies", 0, "res://stories/enemies/slime_patrol.story.tscn", "ok",
         None),
        ("Outside the stories root", "Hit Flash", "res://src/vfx", 0, "res://src/vfx/hit_flash.story.tscn", "warn",
         "Not under res://stories: the browser won't list it."),
        ("Already exists", "Pixel Turret", "res://stories/gameplay", 0,
         "res://stories/gameplay/pixel_turret.story.tscn", "bad", "A story with this name already exists here."),
    ]
    dw = 410
    for i, (label, title, folder, rt, path, kind, msg) in enumerate(states):
        x = 318 + i * (dw + 20)
        y = 150
        pill(s, x, y - 34, label.upper(), "#C9D1DB", "#2B3039", 11, 22, 600)
        new_story_dialog(s, x, y, dw, title, folder, rt, path, kind, msg, focused_title=(i == 0))
    text(s, 330 + (3 * 410 + 48) / 2, 720, "Enter creates when valid. The new scene opens with its StoryDefinition selected.", 13,
         "#AAB1BB", anchor="middle")
    s.save("16-editor-new-story.svg")


def new_story_dialog(s: Svg, x, y, w, title, folder, root_type, path, kind, msg, focused_title=False):
    h = 500
    rect(s, x, y, w, h, ED["panel"], 8, ED["line"], extra=' filter="url(#shadow)"')
    rect(s, x, y, w, 40, ED["bar"], 8)
    rect(s, x, y + 32, w, 8, ED["bar"])
    text(s, x + 16, y + 26, "New Story", 14, ED["text"], 650)
    icon(s, "close", x + w - 30, y + 12, ED["text2"])
    fx = x + 20
    fw = w - 40
    yy = y + 64
    text(s, fx, yy, "Title", 12, ED["text2"], 600)
    field(s, fx, yy + 8, fw, title, focused=focused_title, invalid=(kind == "bad"))
    yy += 60
    text(s, fx, yy, "Folder", 12, ED["text2"], 600)
    field(s, fx, yy + 8, fw - 38, folder, family=MONO)
    rect(s, fx + fw - 32, yy + 8, 32, 28, C["ctl"], 6)
    icon(s, "folder", fx + fw - 24, yy + 14, ED["text2"])
    yy += 60
    text(s, fx, yy, "Root type", 12, ED["text2"], 600)
    opts = [("Node2D", "2D", "Gameplay, sprites, effects"), ("Control", "UI", "Menus, HUD, widgets"),
            ("Node3D", "3D", "Models; orbit camera, light")]
    ow = (fw - 16) / 3
    for j, (name, tag, desc) in enumerate(opts):
        ox = fx + j * (ow + 8)
        sel = j == root_type
        rect(s, ox, yy + 8, ow, 64, C["accent_bg"] if sel else C["field"], 6, C["accent"] if sel else C["line_hi"])
        type_tag(s, ox + 10, yy + 18, tag)
        text(s, ox + 38, yy + 30, name, 13, ED["text"], 600)
        for k, ln in enumerate(wrap(desc, ow - 20, 11)):
            text(s, ox + 10, yy + 50 + k * 13, ln, 11, ED["text2"])
    yy += 92
    text(s, fx, yy, "Description", 12, ED["text2"], 600)
    text(s, fx + fw, yy, "optional", 11, "#6C737E", anchor="end")
    field(s, fx, yy + 8, fw, "", "What to look at, what to try")
    yy += 60
    # Result.
    color = {"ok": C["ok"], "warn": C["warn"], "bad": C["bad"]}[kind]
    bg = {"ok": C["ok_bg"], "warn": C["warn_bg"], "bad": C["bad_bg"]}[kind]
    rect(s, fx, yy, fw, 76 if msg else 52, bg, 6)
    icon(s, {"ok": "check", "warn": "warn", "bad": "warn"}[kind], fx + 12, yy + 12, color)
    text(s, fx + 38, yy + 24, "Creates", 11, color, 600)
    text(s, fx + 38, yy + 42, path, 12, ED["text"], family=MONO)
    if msg:
        text(s, fx + 38, yy + 64, msg, 12, color)
    by = y + h - 52
    button(s, x + w - 20 - 100, by, "Create", w=100, h=32, kind="primary", disabled=(kind == "bad"))
    button(s, x + w - 20 - 100 - 8 - 90, by, "Cancel", w=90, h=32, kind="secondary")


# ----------------------------------------------------------------------------------------------------------------
# Anatomy


def anatomy():
    W, H = 1600, 900
    s = Svg(W, H + 260, "Anatomy of the story view")
    shadow_defs(s)
    sidebar(s, H, "Pixel Turret", issues=1, unsaved={"Pixel Turret"})
    x1 = W - INSPECTOR_W
    top_bar(s, SIDEBAR_W, W, ["Gameplay"], "Pixel Turret")
    view_bar(s, SIDEBAR_W, x1, TOP_H, camera=("move", "Pan camera  ·  drag to pan, wheel zooms 1× steps, F refocuses"),
             resolution=("Resolution", "Project · 320 × 180"), scale="2×", scale_kind="int", pixel=(True, True))
    sy0, sy1 = TOP_H + VIEWBAR_H, H - TRANSPORT_H
    stage_bg(s, SIDEBAR_W, sy0, x1, sy1)
    bx, by, bw, bh, k = frame_box(s, SIDEBAR_W, sy0, x1, sy1, (320, 180), integer=True, label="320 × 180  ·  2× whole pixels")
    pic_turret(s, bx, by, bw, bh, k)
    transport(s, SIDEBAR_W, x1, sy1, playing=True, t=2.1, dur=6.0)
    inspector(s, x1, TOP_H, H, [
        ("about", {"title": "Pixel Turret", "text": "A turret on a 320 × 180 field."}),
        ("preset", {"value": "Rapid fire", "modified": True}),
        ("params", {"rows": [
            {"label": "Fire Interval", "kind": "slider", "value": 0.25, "min": 0.05, "max": 2.0, "text": "0.25",
             "unit": "s", "changed": True},
            {"label": "Bullet Speed", "kind": "slider", "value": 240, "min": 20, "max": 400, "text": "240",
             "unit": "px/s", "source": ".tres", "changed": True},
        ], "reset_all": True}),
        ("actions", {"buttons": ["Fire now"]}),
    ], footer=(158, dirty_footer([("turret_tuning.tres", "1 value")])))
    marks = [
        (1, 200, 148, "Story list", "Folders, type tags, search with /, unsaved dot per story."),
        (2, 680, 24, "Top bar", "Where you are (folder › story); inspector toggle."),
        (3, 730, 68, "View bar", "Scenario tabs or camera hint; resolution, scale, pixel-perfect."),
        (4, 290, 120, "Stage", "The story at its design size, framed and labelled."),
        (5, 760, 872, "Transport", "Replay, play/pause, timeline, speed, auto-replay, sound."),
        (6, 1350, 132, "Preset", "Picker plus menu: copy values, add in editor."),
        (7, 1372, 208, "Params", "Changed rows get a dot and a reset; .tres rows are tagged."),
        (8, 1420, 764, "Save bar", "Only while .tres files have unsaved changes."),
        (9, 166, 874, "Session report", "Drawer; count of issues this session."),
    ]
    for n, mx, my, t, d in marks:
        s.add(f'<circle cx="{mx}" cy="{my}" r="13" fill="{C["warn"]}" stroke="#000" stroke-width="2"/>')
        text(s, mx, my + 5, str(n), 13, "#1A1200", 800, "middle")
    rect(s, 0, H, W, 260, "#0E1013")
    line(s, 0, H, W, H, C["line_hi"])
    for i, (n, _, _, t, d) in enumerate(marks):
        col, row = i % 3, i // 3
        x = 40 + col * 520
        y = H + 50 + row * 66
        s.add(f'<circle cx="{x + 12}" cy="{y - 4}" r="12" fill="{C["warn"]}"/>')
        text(s, x + 12, y + 1, str(n), 12, "#1A1200", 800, "middle")
        text(s, x + 34, y + 1, t, 14, C["text"], 650)
        text(s, x + 34, y + 22, d, 12, C["text2"])
    s.save("00-anatomy.svg")


# ----------------------------------------------------------------------------------------------------------------
# Icons for the addon: the same shapes, white, so Godot tints them with theme colours.

EXTRA_ICONS = {
    "dot": '<circle cx="8" cy="8" r="3.5" fill="#FFFFFF" stroke="none"/>',
    "grabber": '<circle cx="8" cy="8" r="6.5" fill="#FFFFFF" stroke="none"/>',
}


def export_icons():
    out = OUT.parent.parent / "addons" / "storybook" / "ui" / "icons"
    out.mkdir(parents=True, exist_ok=True)
    for name, body in {**ICONS, **EXTRA_ICONS}.items():
        body = body.replace("currentColor", "#FFFFFF")
        svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16" fill="none" '
               'stroke="#FFFFFF" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">'
               f"{body}</svg>\n")
        (out / f"{name}.svg").write_text(svg, encoding="utf-8")
    logo = ('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">'
            f'<rect width="20" height="20" rx="5" fill="{C["accent"]}"/>'
            '<path d="M5 5 H15 M5 10 H12 M5 15 H14" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/></svg>\n')
    (out / "logo.svg").write_text(logo, encoding="utf-8")
    for name, on in (("toggle_on", True), ("toggle_off", False)):
        svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="30" height="18" viewBox="0 0 30 18">'
               f'<rect width="30" height="18" rx="9" fill="{C["accent"] if on else C["ctl_hi"]}"/>'
               f'<circle cx="{21 if on else 9}" cy="9" r="6.5" fill="#FFFFFF"/></svg>\n')
        (out / f"{name}.svg").write_text(svg, encoding="utf-8")


if __name__ == "__main__":
    main()
    export_icons()
