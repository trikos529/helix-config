# cmade — a CMake project generator for Helix (Steel)

A small Helix plugin written in [Steel](https://github.com/mattwparas/steel)
that scaffolds a CMake C++ project.

## Usage

From Helix:

```text
:cmade <name> <executable|library>
:cmade <name>          " prompts for the type
:cmade                 " prompts for name and type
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
:cmade myapp executable ~/Projects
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
~/.config/helix/cmade.scm       -> ~/.config/cmade/cmade.scm
~/.config/helix/cmade-core.scm  -> ~/.config/cmade/cmade-core.scm
```

`~/.config/helix/helix.scm` loads it with:

```scheme
(require "cmade.scm")
(provide cmade)
```

Restart Helix (or run `:config-reload`) after changing the plugin.

## Files

- `cmade.scm` — Helix command/prompt UI. Depends on the Helix Steel APIs.
- `cmade-core.scm` — pure Steel scaffolding logic. It can be tested outside
  Helix with the `steel` CLI:

  ```sh
  steel ~/.config/cmade/cmade-core.scm
  ```

