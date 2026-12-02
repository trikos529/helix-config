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

cmakep/                -> ~/.config/cmakep
├── cmakep.scm         :cmakep <name> <executable|library>
├── cmakep-core.scm    pure-Steel project scaffolding logic
├── README.md          cmakep documentation
└── snippets/
    ├── snippets.toml  C++, CSS, Python (Blender) and Steel snippets
    └── snippet_server.py  stdlib-only LSP that serves the snippets
```

`helix.scm` requires `cmakep.scm`, so `install.sh` symlinks the plugin from
`~/.config/cmakep` into `~/.config/helix`.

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
- `python3` 3.11 or newer (the snippet server uses `tomllib`).
- `clangd` for C++ completions (optional).
- `lazygit` for the `C-g` keymap (optional).

## Updating

The repo is a snapshot of the live config. After changing files in
`~/.config/helix` or `~/.config/cmakep`, copy them back and push:

```sh
cd ~/Projects/helix-config
cp ~/.config/helix/config.toml ~/.config/helix/languages.toml \
   ~/.config/helix/init.scm ~/.config/helix/helix.scm helix/
cp ~/.config/helix/themes/custom.toml helix/themes/
cp ~/.config/cmakep/cmakep.scm ~/.config/cmakep/cmakep-core.scm \
   ~/.config/cmakep/README.md cmakep/
cp ~/.config/cmakep/snippets/snippets.toml \
   ~/.config/cmakep/snippets/snippet_server.py cmakep/snippets/
git add -A && git commit -m "update" && git push
```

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
`assets/`. See `cmakep/README.md` for details.

## Snippets

Helix 25.07 only expands snippets with tab stops when they come from an LSP
server, so `cmakep/snippets/snippet_server.py` serves `snippets.toml` as
completion items and Helix does the insertion.

Type a trigger in insert mode, select it with `Ctrl-n`, press `Enter`, then
jump through the placeholders with `Tab`.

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

Python snippets are aimed at Blender addon development: `addon` is the full
`bl_info` + register skeleton, `switch` inserts a `match`/`case`, and
`assetin`/`assetout` mark and clear the active object as an asset.

Steel snippets apply to `.scm` files (Helix's language id for them is
`scheme`). `reqports` is needed before `readf`/`writef`/`appendf`, and
`reqrun` before `run`/`runsh`.

Edit `snippets.toml` and the server reloads it on the next completion; no
Helix restart needed.
