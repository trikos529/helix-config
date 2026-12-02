#!/usr/bin/env python3
"""Render snippets.toml as a raylib-cheatsheet-style HTML page.

Usage:
    python3 render_snippets.py

The page is written to snippets.html next to this script. It is a quick
reference card: every trigger, its description and the text it inserts, with
the VSCode placeholders expanded and highlighted by tab-stop number.
"""

from __future__ import annotations

import html
import re
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "snippets.toml"
TARGET = HERE / "snippets.html"

# Bodies mix regular Python snippets and Blender-only ones in the same
# `[python]` table. The Blender-only triggers are listed here so the page can
# show two separate modules; anything else under `[python]` stays in `python`.
BLENDER_TRIGGERS = {
    "addon",
    "op",
    "modal",
    "panel",
    "props",
    "register",
    "scene",
    "active",
    "select",
    "mesh",
    "mod",
    "applymod",
    "convert",
    "assetin",
    "assetout",
    "assetload",
    "importobj",
    "importgltf",
    "exportgltf",
    "collection",
    "material",
}

# id, label, CSS style class (raylib cheatsheet module palette)
MODULES = [
    ("cpp", "cpp", "core"),
    ("css", "css", "shapes"),
    ("python", "python", "textures"),
    ("blender", "blender addon", "audio"),
    ("steel", "steel", "models"),
]

TOKEN = re.compile(r"\$\{(\d+)(?::([^}]*))?\}|\$(\d+)")


def render_body(body: str) -> tuple[str, str]:
    """Return (HTML with highlighted placeholders, plain expanded text)."""
    pieces: list[str] = []
    plain: list[str] = []
    position = 0

    for match in TOKEN.finditer(body):
        chunk = body[position : match.start()]
        if chunk:
            pieces.append(html.escape(chunk))
            plain.append(chunk)

        number = int(match.group(1) or match.group(3))
        default = match.group(2) or ""

        if number == 0:
            pieces.append('<span class="stop" title="Final cursor ($0)">$0</span>')
        elif default:
            title = html.escape(f"${{{number}:{default}}}", quote=True)
            pieces.append(
                f'<span class="ph" data-n="{number}" title="{title}">'
                f"{html.escape(default)}</span>"
            )
            plain.append(default)
        else:
            pieces.append(
                f'<span class="ph empty" data-n="{number}" '
                f'title="Tab stop ${number}"></span>'
            )

        position = match.end()

    tail = body[position:]
    pieces.append(html.escape(tail))
    plain.append(tail)
    return "".join(pieces), "".join(plain)


def snippet_html(trigger: str, entry: dict) -> str:
    description = entry.get("description", "")
    body = entry.get("body", "")
    rendered, plain = render_body(body)
    search = " ".join(
        f"{trigger} {description} {body} {plain}".split()
    ).lower()
    search = html.escape(search, quote=True)
    return (
        f'\n<article class="snippet" data-search="{search}">'
        f'\n  <div class="snippet-head">'
        f'<code class="trigger">{html.escape(trigger)}</code>'
        f'<span class="desc">{html.escape(description)}</span>'
        f"</div>"
        f'\n  <pre class="body"><code>{rendered}</code></pre>'
        f"\n</article>"
    )


def module_html(section_id: str, label: str, style: str, table: dict) -> str:
    snippets = "".join(snippet_html(trigger, entry) for trigger, entry in table.items())
    count = len(table)
    noun = "snippet" if count == 1 else "snippets"
    return (
        f'\n<section class="module {style}" id="{section_id}">'
        f'\n  <p class="module-title">module: {label} '
        f'<a href="#{section_id}" title="link to this module">&rarr;</a>'
        f'<span class="count">{count} {noun}</span></p>'
        f'\n  <div class="module-box">{snippets}</div>'
        f"\n</section>"
    )


CSS = """
:root { --content-width: 920px; --accent: #888888; }
* { box-sizing: border-box; }
html { scroll-behavior: smooth; }
body {
    margin: 0;
    background: #f5f5f5;
    color: #111;
    font-family: "Courier New", Courier, monospace;
    font-size: 13px;
    line-height: 24px;
}
a { color: #111; text-decoration: none; }
a:hover { color: #666; }
#wrap { max-width: var(--content-width); margin: 0 auto; padding: 0 16px 40px; }

#header {
    display: flex;
    gap: 20px;
    align-items: flex-start;
    margin-bottom: 22px;
    padding: 22px 0 16px;
    border-bottom: 2px solid #8c8c8c;
}
#logo {
    flex: 0 0 112px;
    width: 112px;
    height: 112px;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    border: 6px solid #b38e00;
    background: #ffcb00;
    color: #111;
    font-weight: bold;
    line-height: 1;
    transition: border-color .15s, transform .15s;
}
#logo span { font-size: 27px; }
#logo small { margin-top: 9px; font-size: 11px; letter-spacing: 2px; }
#logo:hover { border-color: #111; color: #111; transform: translateY(-2px); }
.header-text { min-width: 0; }
#title { margin: 0 0 8px; font-size: 15px; font-weight: bold; line-height: 1.5; }
#plinks, #version { margin: 0; font-size: 12px; line-height: 1.9; color: #5c5a5a; }
#plinks a, #version a {
    color: inherit;
    text-decoration: underline;
    text-underline-offset: 2px;
}
#plinks a:hover, #version a:hover { color: #000; }

#tools {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px 18px;
    margin-bottom: 8px;
}
#filter {
    flex: 1 1 280px;
    min-width: 220px;
    padding: 7px 10px;
    border: 2px solid #8c8c8c;
    background: #fff;
    color: #111;
    font: inherit;
    outline: none;
}
#filter:focus { border-color: #111; }
.jump { margin: 0; font-size: 12px; }
.jump a { color: #5c5a5a; text-decoration: underline; text-underline-offset: 2px; }
.jump a:hover { color: #000; }

.hint { margin: 6px 0 22px; max-width: 82ch; font-size: 12px; color: #5c5a5a; }
.hint kbd {
    padding: 0 4px;
    border: 1px solid #999;
    border-bottom-width: 2px;
    background: #fff;
    color: #111;
    font-family: inherit;
    font-size: 11px;
}
.hint .stop { border-color: #8c8c8c; color: #5c5a5a; }

.module { margin: 0 0 26px; }
.module-title {
    margin: 0 0 6px;
    font-size: 13px;
    font-weight: bold;
    color: var(--title);
}
.module-title a { color: inherit; }
.module-title a:hover { color: #000; }
.count { margin-left: 10px; font-size: 11px; font-weight: normal; color: #8b8b8b; }
.module-box {
    border: 10px solid var(--accent);
    background: var(--tint);
    padding: 4px 14px 12px;
}
.module.core    { --accent: #888888; --tint: #dbdbe1; --title: #5c5a5a; }
.module.shapes  { --accent: #e66666; --tint: #e9d0d6; --title: #c55757; }
.module.textures{ --accent: #75a06d; --tint: #c3e4bf; --title: #60815a; }
.module.audio   { --accent: #d3b157; --tint: #e5d7ae; --title: #8c7539; }
.module.models  { --accent: #5d9cbd; --tint: #b9d6e8; --title: #417794; }

.snippet { padding: 10px 0; }
.snippet + .snippet { border-top: 1px dashed rgba(0, 0, 0, .22); }
.snippet-head {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    gap: 3px 10px;
    margin-bottom: 5px;
}
.trigger {
    padding: 1px 8px;
    border: 2px solid rgba(0, 0, 0, .18);
    background: var(--accent);
    color: #fff;
    font-family: inherit;
    font-size: 12px;
    font-weight: bold;
    line-height: 18px;
    text-shadow: 1px 1px 0 rgba(0, 0, 0, .25);
}
.desc { font-size: 12px; color: #444; }
.body {
    margin: 0;
    padding: 6px 8px;
    border-left: 3px solid var(--accent);
    background: rgba(255, 255, 255, .4);
    color: #111;
    font-family: inherit;
    font-size: 12.5px;
    line-height: 1.55;
    white-space: pre-wrap;
    overflow-wrap: anywhere;
}
.ph {
    padding: 0 2px;
    border: 1px solid rgba(0, 0, 0, .14);
    border-bottom: 2px solid var(--accent);
    background: #fff;
    color: #111;
}
.ph::before {
    content: attr(data-n);
    margin-right: 2px;
    vertical-align: super;
    font-size: 8px;
    font-weight: bold;
    color: var(--accent);
}
.ph.empty { display: inline-block; min-width: 1.5em; height: 1em; }
.stop {
    padding: 0 2px;
    border: 1px dashed var(--accent);
    color: var(--accent);
    font-size: 10px;
    font-weight: bold;
    vertical-align: 1px;
}

#copyright {
    margin-top: 30px;
    padding-top: 10px;
    border-top: 1px solid #c8c8c8;
    color: #8b8b8b;
    font-size: 11px;
}
#copyright p { margin: 2px 0; }
#copyright a { color: #828282; text-decoration: underline; }
#copyright a:hover { color: #000; }

/* raylib cheatsheet dark mode: the tinted code boxes stay light */
.darkmode { background: #1e1e1e; color: #e1e1e1; }
.darkmode a { color: #e1e1e1; }
.darkmode #header { border-color: #4a4a4a; }
.darkmode #plinks, .darkmode #version { color: #bdbdbd; }
.darkmode #plinks a:hover, .darkmode #version a:hover { color: #fff; }
.darkmode .jump a { color: #bdbdbd; }
.darkmode .jump a:hover { color: #fff; }
.darkmode .hint { color: #bdbdbd; }
.darkmode .hint kbd { background: #333; border-color: #777; color: #e1e1e1; }
.darkmode .hint .stop { border-color: #9a9a9a; color: #bdbdbd; }
.darkmode .module-title { color: #e1e1e1; }
.darkmode .module-title a:hover { color: #fff; }
.darkmode .count { color: #9a9a9a; }
.darkmode #filter {
    border-color: #555;
    background: #2a2a2a;
    color: #e1e1e1;
}
.darkmode #filter:focus { border-color: #e1e1e1; }
.darkmode #copyright { border-color: #3a3a3a; color: #8b8b8b; }
.darkmode #copyright a { color: #9a9a9a; }
.darkmode #copyright a:hover { color: #fff; }

@media (max-width: 640px) {
    #header { flex-direction: column; gap: 14px; }
    #logo { width: 88px; height: 88px; flex-basis: 88px; }
    #logo span { font-size: 22px; }
    .module-box { border-width: 6px; padding: 2px 9px 10px; }
    .body { font-size: 11.5px; }
}
"""

SCRIPT = """
(function () {
    var body = document.body;
    var toggle = document.getElementById("darkmode");
    var key = "helix-snippets-dark";

    function label() {
        toggle.textContent = body.classList.contains("darkmode")
            ? "[light mode]"
            : "[dark mode]";
    }

    if (localStorage.getItem(key) === "1") body.classList.add("darkmode");
    label();

    toggle.addEventListener("click", function (event) {
        event.preventDefault();
        body.classList.toggle("darkmode");
        localStorage.setItem(key, body.classList.contains("darkmode") ? "1" : "0");
        label();
    });

    var filter = document.getElementById("filter");
    filter.addEventListener("input", function () {
        var query = filter.value.trim().toLowerCase();
        document.querySelectorAll(".snippet").forEach(function (snippet) {
            snippet.hidden =
                query !== "" && snippet.dataset.search.indexOf(query) === -1;
        });
        document.querySelectorAll(".module").forEach(function (module) {
            module.hidden = !module.querySelector(".snippet:not([hidden])");
        });
    });
})();
"""


def main() -> None:
    data = tomllib.loads(SOURCE.read_text(encoding="utf-8"))

    python = data.get("python", {})
    blender = {k: v for k, v in python.items() if k in BLENDER_TRIGGERS}
    general_python = {k: v for k, v in python.items() if k not in BLENDER_TRIGGERS}
    tables = {
        "cpp": data.get("cpp", {}),
        "css": data.get("css", {}),
        "python": general_python,
        "blender": blender,
        "steel": data.get("scheme", {}),
    }

    modules = "".join(
        module_html(section_id, label, style, tables[section_id])
        for section_id, label, style in MODULES
    )
    total = sum(len(table) for table in tables.values())

    document = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Type" content="text/html; charset=UTF-8">
<meta name="viewport" content="width=device-width">
<title>helix snippets - quick reference card</title>
<meta name="description" content="Quick reference card for my Helix snippets: triggers, descriptions and the text each one inserts.">
<style>{CSS}</style>
</head>
<body id="top">
<div id="wrap">
<div id="header">
  <a id="logo" href="#top" aria-label="helix snippets"><span>&lt;/&gt;</span><small>helix</small></a>
  <div class="header-text">
    <p id="title">A simple and easy-to-use snippet reference for Helix</p>
    <p id="plinks">[<a href="snippets.toml">snippets.toml</a>][<a href="snippet_server.py">snippet_server.py</a>][<a href="https://github.com/trikos529/helix-config">github.com/trikos529/helix-config</a>]</p>
    <p id="version">quick reference card &mdash; {total} snippets in {len(MODULES)} modules [<a href="#" id="darkmode">dark mode</a>]</p>
  </div>
</div>

<div id="tools">
  <input id="filter" type="search" placeholder="filter snippets (trigger, description, body)" aria-label="Filter snippets">
  <p class="jump">[<a href="#cpp">cpp</a>][<a href="#css">css</a>][<a href="#python">python</a>][<a href="#blender">blender</a>][<a href="#steel">steel</a>]</p>
</div>
<p class="hint">Type a trigger in insert mode, pick it from the completion popup with <kbd>Ctrl-n</kbd> and press <kbd>Enter</kbd>. Placeholders show the default text and their tab-stop number; jump through them with <kbd>Tab</kbd>. <span class="stop">$0</span> marks the final cursor.</p>
{modules}
<div id="copyright">
  <p>Generated from <a href="snippets.toml">snippets.toml</a> by <a href="render_snippets.py">render_snippets.py</a>.</p>
  <p>Layout borrowed from the <a href="https://www.raylib.com/cheatsheet/cheatsheet.html">raylib cheatsheet</a>.</p>
</div>
</div>
<script>{SCRIPT}</script>
</body>
</html>
"""

    TARGET.write_text(document, encoding="utf-8")
    print(f"Wrote {TARGET.relative_to(HERE)} ({total} snippets)")


if __name__ == "__main__":
    main()
