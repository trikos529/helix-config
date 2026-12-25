# helix-config

My [Helix](https://helix-editor.com) configuration plus the Steel extensions and
the snippet plugin I use with it.

This setup targets the Steel-enabled Helix build (`helix-steel-git`), which
lets Helix load Scheme (`.scm`) plugins.

## Contents

```
helix/                 -> ~/.config/helix
├── config.toml        editor settings and keymaps
├── languages.toml     language servers, including the snippet server
├── init.scm           entry point, requires helix.scm
├── helix.scm          loads the cmade plugin, defines hello-steel
└── themes/
    └── custom.toml    a spare theme (not enabled)

cmade/                 -> ~/.config/cmade
├── cmade.scm          :cmade, :cmade-link, :cmade-build, :cmade-build-android, :cmade-execute / :cmade-run
├── cmade-core.scm     pure-Steel scaffolding, link and build/run helpers
└── README.md          cmade documentation

snippets/              -> ~/.config/snippets
├── snippets.toml      C++, CSS, Python (Blender) and Steel snippets
├── snippet_server.py  stdlib-only LSP that serves the snippets
├── snippets.html      raylib-style quick reference card
├── render_snippets.py regenerates snippets.html from snippets.toml
└── README.md          snippet plugin documentation
```

`helix.scm` requires `cmade.scm`, so `install.sh` symlinks the plugin from
`~/.config/cmade` into `~/.config/helix`.

The `cmade` and `snippets` plugins are independent: each one has its own folder
and install target, and either can be installed, updated or removed on its own.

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
- `cmake` and a C++ compiler for `:cmade-build` / `:cmade-execute`.
- Android NDK and `cmake` for `:cmade-build-android` (optional).
- `pkg-config` for the single-argument `:cmade-link <package>` form (optional).
- `python3` 3.11 or newer (the snippet server uses `tomllib`).
- `clangd` for C++ completions (optional).
- `lazygit` for the `C-g` keymap (optional).

## Updating

The repo is a snapshot of the live config. After changing files in
`~/.config/helix`, `~/.config/cmade` or `~/.config/snippets`, copy them back and
push:

```sh
cd ~/Projects/helix-config
cp ~/.config/helix/config.toml ~/.config/helix/languages.toml \
   ~/.config/helix/init.scm ~/.config/helix/helix.scm helix/
cp ~/.config/helix/themes/custom.toml helix/themes/
cp ~/.config/cmade/cmade.scm ~/.config/cmade/cmade-core.scm \
   ~/.config/cmade/README.md cmade/
cp ~/.config/snippets/snippets.toml \
   ~/.config/snippets/snippet_server.py \
   ~/.config/snippets/render_snippets.py \
   ~/.config/snippets/README.md snippets/
python3 snippets/render_snippets.py
git add -A && git commit -m "update" && git push
```

## Keymaps

- `C-g` opens lazygit in a scratch buffer.

## cmade

From Helix:

```text
:cmade <name> <executable|library>
:cmade <name>
:cmade

:cmade-link <name> <include-path> <lib-name>
:cmade-link <pkg-config-package>

:cmade-build [project-dir]
:cmade-build-android [project-dir] [--abi ABI[,ABI...]] [--api LEVEL]
                      [--release] [--stl STL]
:cmade-execute [args...]
:cmade-run [args...]
```

`:cmade` creates a CMake project with `CMakeLists.txt`, `build/`, `src/`,
`dep/` and `assets/`.

`:cmade-link` appends a delimited dependency block to the nearest
`CMakeLists.txt`, or replaces its existing block when run again with the same
`<name>`. With only `<name>`, it checks `pkg-config --exists <name>` and emits
a `pkg_check_modules` block instead.

`:cmade-build` finds the nearest `CMakeLists.txt` (from the focused file, then
Helix's working directory), configures `build/` and runs
`cmake --build build --parallel`. The output, including compiler errors, is
shown in Helix's shell popup.

`:cmade-build-android` cross-compiles the project with the Android NDK
toolchain into `build-android/<abi>/`. It defaults to `arm64-v8a`, API 24 and
a Debug build, supports multiple ABIs, and finds the NDK from `ANDROID_NDK_HOME`
/ `ANDROID_NDK_ROOT`, `ANDROID_HOME` / `ANDROID_SDK_ROOT`, or common SDK
locations. It builds native code only; Gradle app builds still use
`./gradlew`.

`:cmade-execute` (alias `:cmade-run`) runs the built executable from the
project root and passes any extra arguments to it. Run `:cmade-build` first.

See `cmade/README.md` for details.

## Snippets

Helix 25.07 only expands snippets with tab stops when they come from an LSP
server, so `snippets/snippet_server.py` serves `snippets.toml` as completion
items and Helix does the insertion.

Type a trigger in insert mode, select it with `Ctrl-n`, press `Enter`, then
jump through the placeholders with `Tab`.

Open `snippets/snippets.html` in a browser for a filterable quick reference
card: every trigger, its description and the text it inserts, with the
placeholders highlighted by tab-stop number.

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

See `snippets/README.md` for the full trigger list and notes. Edit
`snippets.toml` and the server reloads it on the next completion; no Helix
restart needed.
