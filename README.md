# helix-config

My [Helix](https://helix-editor.com) configuration plus the Steel extensions I
use with it.

This setup targets the Steel-enabled Helix build (`helix-steel-git`), which
lets Helix load Scheme (`.scm`) plugins.

## Contents

```
helix/                 -> ~/.config/helix
├── config.toml        editor settings and keymaps
├── languages.toml     language servers, including the snippet server
├── init.scm           entry point, requires helix.scm
├── helix.scm          loads the cmakep plugin, defines hello-steel
└── themes/
    └── custom.toml    a spare theme (not enabled)

cmade/                 -> ~/.config/cmade
├── cmakep.scm         :cmakep <name> <executable|library>
├── cmakep-core.scm    pure-Steel project scaffolding logic
├── README.md          cmakep documentation
└── snippets/
    ├── snippets.toml  C++, CSS and Steel snippets
    └── snippet_server.py  stdlib-only LSP that serves the snippets
```

`helix.scm` requires `cmakep.scm`, so `install.sh` symlinks the plugin from
`~/.config/cmade` into `~/.config/helix`.

## Install

```sh
git clone <this repo> ~/Projects/helix-config
cd ~/Projects/helix-config
./install.sh
```

Existing config files are backed up as `*.bak-<timestamp>` first. The script
also rewrites the absolute snippet-server path in `languages.toml` for the
current user.

## Requirements

- Helix with Steel support (`helix-steel-git`), so `.scm` plugins load.
- `python3` (the snippet server only uses the standard library).
- `clangd` for C++ completions (optional).
- `lazygit` for the `C-g` keymap (optional).

## Keymaps

- `C-g` opens lazygit in a scratch buffer.

## cmakep

From Helix:

```text
:cmakep <name> <executable|library>
:cmakep <name>
:cmakep
```

Creates a CMake project with `CMakeLists.txt`, `build/`, `src/`, `dep/` and
`assets/`. See `cmade/README.md` for details.

## Snippets

Helix 25.07 only expands snippets with tab stops when they come from an LSP
server, so `cmade/snippets/snippet_server.py` serves `snippets.toml` as
completion items and Helix does the insertion.

Type a trigger in insert mode, select it with `Ctrl-n`, press `Enter`, then
jump through the placeholders with `Tab`.

```text
C++     out  in  svec  while  for  dowhile  func  class  switch
CSS     class  .class  id  #id  element  group  hover  typo  color  grid  flex  center
Steel   req  reqb  reqp  reqrun  reqports  provide  def  defn  lambda
        let  letstar  setv  if  when  cond  doc  cmd  plugin
        readf  writef  appendf  run  runsh
```

Steel snippets apply to `.scm` files (Helix's language id for them is
`scheme`). `reqports` is needed before `readf`/`writef`/`appendf`, and
`reqrun` before `run`/`runsh`.

Edit `snippets.toml` and the server reloads it on the next completion; no
Helix restart needed.
