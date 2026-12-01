# cmakep — a CMake project generator for Helix (Steel)

A small Helix plugin written in [Steel](https://github.com/mattwparas/steel)
that scaffolds a CMake C++ project.

## Usage

From Helix:

```text
:cmakep <name> <executable|library>
:cmakep <name>          " prompts for the type
:cmakep                 " prompts for name and type
```

`<name>` may contain letters, digits, `_`, `-` and `.`. The type accepts
`executable`/`exe`/`app` and `library`/`lib`/`static`/`shared`
(case-insensitive).

By default the project is created in a new folder named `<name>` inside
Helix's current working directory:

```text
<name>/
├── CMakeLists.txt
├── build/
├── src/
│   ├── main.cpp              # executables
│   │   or
│   ├── <name>.hpp            # libraries
│   └── <name>.cpp
├── dep/
└── assets/
```

A fourth argument overrides the base directory:

```text
:cmakep myapp executable ~/Projects
```

creates `~/Projects/myapp`.

If the target folder already contains a `CMakeLists.txt`, the command refuses
to overwrite it.

## Example generated CMakeLists.txt (executable)

```cmake
cmake_minimum_required(VERSION 3.20)
project(hello-app VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

add_executable(hello-app src/main.cpp)

target_include_directories(hello-app PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${CMAKE_CURRENT_SOURCE_DIR}/dep)
```

Libraries use `add_library(<name> src/<name>.cpp)` and a `PUBLIC` include
directory instead.

## Installation

The plugin lives here and is linked into the Helix config:

```text
~/.config/helix/cmakep.scm       -> ~/.config/cmade/cmakep.scm
~/.config/helix/cmakep-core.scm  -> ~/.config/cmade/cmakep-core.scm
```

`~/.config/helix/helix.scm` loads it with:

```scheme
(require "cmakep.scm")
(provide cmakep)
```

Restart Helix (or run `:config-reload`) after changing the plugin.

## Files

- `cmakep.scm` — Helix command/prompt UI. Depends on the Helix Steel APIs.
- `cmakep-core.scm` — pure Steel scaffolding logic. It can be tested outside
  Helix with the `steel` CLI:

  ```sh
  steel -e '(require "/home/thanasis/.config/cmade/cmakep-core.scm")'
  ```

# Snippets

`snippets/` holds user snippets for Helix. Helix 25.07 can only expand snippets
with tabstops when they come from an LSP server, so a tiny stdlib-only Python
server (`snippets/snippet_server.py`) serves `snippets/snippets.toml` as
completion items. Helix does the insertion and tabstop handling.

## Files

- `snippets/snippets.toml` — the snippet definitions.
- `snippets/snippet_server.py` — the LSP completion server.

`~/.config/helix/languages.toml` registers it:

```toml
[language-server.cmade-snippets]
command = "python3"
args = ["/home/thanasis/.config/cmade/snippets/snippet_server.py"]

[[language]]
name = "cpp"
language-servers = ["clangd", "cmade-snippets"]

[[language]]
name = "css"
language-servers = ["cmade-snippets"]

# Steel plugins are .scm files, which Helix treats as "scheme".
[[language]]
name = "scheme"
language-servers = ["cmade-snippets"]
```

## Usage

Type a trigger in insert mode. The completion popup appears (Helix
auto-completion) or press `Ctrl-x`. Select the snippet with `Ctrl-n` and press
`Enter`, then jump through the placeholders with `Tab`. The last stop is `$0`.

```text
C++     out  in  svec  while  for  dowhile  func  class  switch
CSS     class  .class  id  #id  element  group  hover  typo  color  grid  flex  center
Steel   req  reqb  reqp  reqrun  reqports  provide  def  defn  lambda
        let  letstar  setv  if  when  cond  doc  cmd  plugin
        readf  writef  appendf  run  runsh
```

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
