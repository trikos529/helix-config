# helix-snippets — user snippets for Helix

A standalone snippet plugin for Helix. It does not depend on the `cmade`
plugin, so it can be installed, updated or removed on its own.

Helix 25.07 can only expand snippets with tabstops when they come from an LSP
server, so the stdlib-only Python server (`snippet_server.py`) serves
`snippets.toml` as completion items. Helix does the insertion and tabstop
handling.

## Files

- `snippets.toml` — the snippet definitions.
- `snippet_server.py` — the LSP completion server.
- `snippets.html` — quick reference card for every snippet (open in a browser).
- `render_snippets.py` — regenerates `snippets.html` from `snippets.toml`.

Installed paths:

```text
~/.config/snippets/snippets.toml
~/.config/snippets/snippet_server.py
~/.config/snippets/snippets.html
~/.config/snippets/render_snippets.py
```

`~/.config/helix/languages.toml` registers the server and attaches it to each
language:

```toml
[language-server.helix-snippets]
command = "python3"
args = ["/home/thanasis/.config/snippets/snippet_server.py"]

[[language]]
name = "cpp"
language-servers = ["clangd", "helix-snippets"]

[[language]]
name = "css"
language-servers = ["helix-snippets"]

[[language]]
name = "python"
language-servers = ["helix-snippets"]

[[language]]
name = "scheme"
language-servers = ["helix-snippets"]
```

## Usage

Type a trigger in insert mode. The completion popup appears (Helix
auto-completion) or press `Ctrl-x`. Select the snippet with `Ctrl-n` and press
`Enter`, then jump through the placeholders with `Tab`. The last stop is `$0`.

```text
C++     out  in  svec  while  for  dowhile  func  class  switch
CSS     class  .class  id  #id  element  group  hover  typo  color  grid  flex  center
Python  import  from  bpy  bpyprops  switch  if  for  while  try  with
        def  class  lambda  main
Blender addon  addon  op  modal  panel  props  register
        scene  active  select  mesh  mod  applymod  convert
        assetin  assetout  assetload  importobj  importgltf  exportgltf
        collection  material
Steel   req  reqb  reqp  reqrun  reqports  provide  def  defn  lambda
        let  letstar  setv  if  when  cond  doc  cmd  plugin
        readf  writef  appendf  run  runsh
```

## Quick reference card

`snippets.html` shows every trigger, its description and the text it inserts,
with placeholders highlighted by tab-stop number. Open it directly in a
browser; no server is needed. It has a filter box and a dark mode toggle.

Regenerate it after editing `snippets.toml`:

```sh
python3 render_snippets.py
```

Python snippets are aimed at Blender addon development: `addon` is the full
`bl_info` + register skeleton, `switch` inserts a `match`/`case`, and
`assetin`/`assetout` mark and clear the active object as an asset.

Steel snippets are for `.scm` files (Helix's language id for them is
`scheme`). Notes:

- `req` inserts `(require "...")`; `reqb` inserts `(require-builtin ...)`.
- `reqports` is needed before `readf`/`writef`/`appendf`, and `reqrun` before
  `run`/`runsh` (the latter loads the `run-command` cog).
- `cmd` writes a `;;@doc` comment, a `(define (name . args) ...)` command and
  the matching `(provide name)`.
- `plugin` is the full skeleton: imports, `provide`, doc comment and command.
- `runsh` runs a command and shows its output (or error) in the status line.
- `readf`/`writef`/`appendf` are meant to go inside a function body.

For the CSS selectors you can type either `class` (the snippet inserts the
`.`) or `.class` (the dot is already typed). Same for `id` / `#id`.

Editing `snippets.toml` takes effect on the next completion without restarting
Helix (the server reloads the file when its mtime changes).

Snippets use VSCode syntax: `$1`, `${1:placeholder}`, `$0` for the final
cursor. Repeating the same number links the placeholders, e.g. `class`
fills the constructor and destructor names when you type the class name.
