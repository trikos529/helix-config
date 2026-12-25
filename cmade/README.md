# cmade — a CMake project generator and runner for Helix (Steel)

A small Helix plugin written in [Steel](https://github.com/mattwparas/steel)
that scaffolds, links, builds and runs CMake C++ projects.

## Usage

From Helix:

```text
:cmade <name> <executable|library>    " create a project
:cmade <name>                         " prompts for the type
:cmade                                " prompts for name and type

:cmade-link <name> <include-path> <lib-name>  " add/replace a dependency link
:cmade-link <pkg-config-package>             " add/replace a pkg-config link

:cmade-build [project-dir]            " configure and build
:cmade-build-android [project-dir] [--abi ABI[,ABI...]] [--api LEVEL]
                      [--release] [--stl STL]  " cross-compile with the NDK
:cmade-execute [args...]              " run the built executable
:cmade-run [args...]                  " alias for :cmade-execute
```

`<name>` may contain letters, digits, `_`, `-` and `.`. The type accepts
`executable`/`exe`/`app` and `library`/`lib`/`static`/`shared`
(case-insensitive).

## Creating a project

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

## Linking dependencies

`:cmade-link` finds the nearest `CMakeLists.txt` using the same lookup as
`:cmade-build` (focused file's directory first, then Helix's working directory,
walking up) and appends a delimited dependency block to it:

```text
:cmade-link THORVG /usr/include/thorvg-1 thorvg-1
```

writes:

```cmake
# --- cmade-link: THORVG ---
target_include_directories(${PROJECT_NAME} PRIVATE /usr/include/thorvg-1)
target_link_libraries(${PROJECT_NAME} PRIVATE thorvg-1)
# --- end cmade-link: THORVG ---
```

`<name>` may contain letters, digits, `_`, `-`, `.` and `+` (and must not
start with punctuation), so pkg-config package names such as
`tracker-sparql-3.0` work. Re-running with the same `<name>` replaces that
block in place instead of adding a duplicate; blocks with other names are
left untouched. The include path and library name are CMake-quoted when they
contain spaces or special characters.

With only one argument, cmade checks `pkg-config --exists <name>` and emits a
pkg-config block when the package is available:

```text
:cmade-link THORVG
```

produces:

```cmake
# --- cmade-link: THORVG ---
find_package(PkgConfig REQUIRED)
pkg_check_modules(THORVG REQUIRED IMPORTED_TARGET THORVG)
target_link_libraries(${PROJECT_NAME} PRIVATE PkgConfig::THORVG)
# --- end cmade-link: THORVG ---
```

If `pkg-config` does not know the package, the command reports an error and
leaves `CMakeLists.txt` unchanged. The three-argument form links manually
without running `pkg-config`.

Success is reported in Helix's status line. If `CMakeLists.txt` is open in
Helix, it is reloaded after writing; save any unsaved changes to it first, or
the command refuses to overwrite them.

## Building

```text
:cmade-build
:cmade-build ~/Projects/myapp
:cmade-build src
```

With no argument, cmade looks for the nearest `CMakeLists.txt` walking up from
the focused file, then from Helix's working directory. The optional argument
can be a project directory or any file/directory inside one; it is resolved
relative to Helix's working directory, and `~` expands to `$HOME`.

The build configures `build/` and compiles with:

```sh
cmake -S <project> -B <project>/build
cmake --build <project>/build --parallel
```

The output is shown in Helix's shell popup when the command finishes. Compiler
errors are included there too; a failed build ends with a line such as:

```text
[cmade] build failed (exit 2)
```

## Building for Android (NDK)

`:cmade-build-android` cross-compiles the current CMake project with the
Android NDK toolchain:

```text
:cmade-build-android
:cmade-build-android ~/Projects/NodecodeDev
:cmade-build-android --abi arm64-v8a,armeabi-v7a --api 24 --release
:cmade-build-android --stl c++_shared
```

Options:

- `--abi ABI[,ABI...]` — one or more of `arm64-v8a`, `armeabi-v7a`, `x86`,
  `x86_64`, `riscv64`. Defaults to `arm64-v8a`.
- `--api LEVEL` — Android API level, written as `24` or `android-24`. Defaults
  to `android-24`.
- `--release` — build with `CMAKE_BUILD_TYPE=Release` (default is `Debug`;
  `--debug` switches back if both are given).
- `--stl STL` — pass `ANDROID_STL=<STL>`, for example `c++_shared` or
  `c++_static`. When omitted the NDK default is used.

The `--abi=...`, `--api=...` and `--stl=...` spellings also work, and the
optional project directory may appear before or after the options. Project
lookup is the same as `:cmade-build`.

The NDK is discovered automatically, in this order:

1. `ANDROID_NDK_HOME`, `ANDROID_NDK_ROOT` or `ANDROID_NDK` — either an NDK
   directory or a direct path to `build/cmake/android.toolchain.cmake`.
2. An SDK directory from `ANDROID_HOME` or `ANDROID_SDK_ROOT`, then
   `~/Android/Sdk`, `~/Android/sdk`, `~/Library/Android/sdk`,
   `~/.local/share/android-sdk`, `/opt/android-sdk`,
   `/usr/local/android-sdk` and `/usr/lib/android-sdk`. The newest version
   directory under `<sdk>/ndk/` is selected (falling back to
   `<sdk>/ndk-bundle`).

For each selected ABI it configures and builds in
`<project>/build-android/<abi>/`:

```sh
cmake -S <project> -B <project>/build-android/<abi> \
  -DCMAKE_TOOLCHAIN_FILE=<ndk>/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=<abi> \
  -DANDROID_PLATFORM=android-<LEVEL> \
  -DCMAKE_BUILD_TYPE=<Debug|Release> \
  [-DANDROID_STL=<STL>]
cmake --build <project>/build-android/<abi> --parallel
```

Output is shown in Helix's shell popup, including compiler errors and a
failure marker such as `[cmade] android build failed (exit 2)`. Multiple ABIs
are built one after another and stop at the first failure. If no NDK is
found, the command reports that immediately and leaves the project untouched.

This command builds native Android executables or libraries with CMake and
the NDK; it does not create an APK/AAB or run Gradle. Use `./gradlew` for
Gradle-based Android apps, or copy built `.so` files into an app's
`jniLibs/<abi>/` when needed. Android NDK is required (optional for the other
cmade commands).

## Executing

```text
:cmade-execute
:cmade-execute --verbose input.txt
:cmade-run
```

`:cmade-execute` (and its alias `:cmade-run`) runs the project's executable
from the project root, so paths like `assets/...` resolve the same way they do
when you run the program from a terminal. Extra arguments are passed through
to the program.

The executable is chosen by reading `CMakeLists.txt`: cmade prefers an
`add_executable()` target matching the `project()` name, otherwise it uses the
first `add_executable()` target. It looks for the binary under `build/`
(including the usual multi-config subdirectories such as `build/Debug/` and
`build/Release/`), with a recursive search of `build/` as a fallback. Library
projects can be built, but have no executable to run.

Run `:cmade-build` first; if the binary is missing, `:cmade-execute` reports
that instead of running a stale or partial build. Program output is shown in
the shell popup, and a non-zero exit is reported at the end, for example:

```text
[cmade] program exited with status 3
```

Output is captured and stdin is `/dev/null`, so fully interactive terminal
programs are not supported by these commands; run those from a terminal.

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
(provide cmade cmade-build cmade-build-android cmade-execute cmade-run cmade-link)
```

Restart Helix (or run `:config-reload`) after changing the plugin.

## Files

- `cmade.scm` — Helix commands/prompts. Depends on the Helix Steel APIs.
- `cmade-core.scm` — pure Steel project scaffolding plus the CMakeLists.txt
  reader, dependency-link writer and build/execute command builders. It can
  be tested outside Helix with the `steel` CLI:

  ```sh
  steel ~/.config/cmade/cmade-core.scm
  ```
