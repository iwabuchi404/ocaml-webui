# Dependency provenance

Updated 2026-12-15

This document records the native and build dependencies used by the Windows,
Linux, and macOS implementations. The project's own code is released under
the [MIT license](https://github.com/iwabuchi404/typed-webview/blob/main/LICENSE). The source archive preserves third-party
license files. Installed copies are in the switch's `share/typed-webview/`
directory alongside this document. Retain the applicable notices when
redistributing code or binaries.

## Upstream webview

- Project: `webview/webview`
- Repository: <https://github.com/webview/webview>
- API version: `0.12.0`
- Pinned revision: `0.12.0-55-gcbbdee4`
- Commit: `cbbdee44afff22867de9fd88a9fc8350d9bdd399`
- Local path: `vendor/webview`
- License: MIT (`vendor/webview/LICENSE`, installed as `LICENSE-webview`)
- Role: pinned C/C++ WebView abstraction used directly by `Webui_raw`

The project owns the OCaml FFI, lifecycle, dispatch queue, callback roots, and
response state. It does not fork or reimplement the WebView backend.

The released `0.12.0` commit was evaluated first, but its Windows WebView2
environment creation loop could stall indefinitely in the local MinGW setup.
The pinned post-release revision contains upstream's bounded retry delay fix
(`922a796`) while retaining the 0.12 C API. The exact commit is recorded so the
dependency remains reproducible despite the lack of a newer upstream release.

## Microsoft WebView2 SDK headers

- Version: `1.0.1150.38`
- Local path: `vendor/webview2-sdk-1.0.1150.38`
- License: BSD 3-Clause terms in `vendor/webview2-sdk-1.0.1150.38/LICENSE.txt`
  (installed as `LICENSE-WebView2-SDK.txt`). For binary redistribution,
  reproduce the copyright, conditions and disclaimer in the accompanying
  documentation or materials. The license also restricts endorsements.
- Source: [Microsoft.Web.WebView2 1.0.1150.38](https://www.nuget.org/packages/Microsoft.Web.WebView2/1.0.1150.38).
  The Windows checkout matched the NuGet header and license byte for byte
  on 2026-12-15. Git stores the header with LF line endings. The archive's
  header matches the original after normalizing CRLF to LF.
- Role: header required by the pinned webview 0.12 Windows backend

The Microsoft Edge WebView2 Runtime is a system prerequisite and is not
distributed by this repository.

## Historical notices for v0.1.0-rc.1

The rc.1 source archive included the former
[owebview reference submodule](https://github.com/korkorran/owebview/tree/57e78514bd9e4f32dcd99f1e8cacece69c25327c)
under its MIT license and a demo containing [D3 7.9.0](https://github.com/d3/d3/blob/v7.9.0/LICENSE)
under the ISC license. The submodule and its demos were removed after rc.1.
Neither was linked into the runtime.

## Windows build toolchain

- OCaml: 5.4 or later (Windows validation used 5.4.1), project-local opam switch
- Dune: `>= 3.18`
- C compiler: MinGW-w64 matching the OCaml switch
- C++ compiler package: `conf-mingw-w64-g++-x86_64`
- Required Windows libraries: `advapi32`, `ole32`, `shell32`, `shlwapi`,
  `user32`, and `version`

The selected compiler, include paths, and link flags are encoded by the shared
`lib/raw/dune` build rule. The focused spikes link `typed-webview.raw` and retain
only their measurement logic and historical results.

## Linux portability toolchain

- Initial distribution: Ubuntu 24.04 LTS under WSL2/WSLg
- C++ compiler: a C++14-capable system compiler
- Discovery: `pkg-config`
- UI toolkit: GTK 3 (`gtk+-3.0`)
- Browser engine: WebKitGTK 4.1 (`webkit2gtk-4.1`)
- Additional native library: `dl`

On Ubuntu the development packages are `build-essential`, `pkg-config`,
`libgtk-3-dev`, and `libwebkit2gtk-4.1-dev`. `lib/raw/discover.ml` emits the
Dune C/C++ and linker flags for the active host. Windows retains the pinned
WebView2 headers and Win32 libraries; Linux uses the system GTK/WebKitGTK
packages.

Ubuntu 24.04 under WSL2/WSLg has passed the full build, raw state-machine tests,
runtime probes, shutdown stress, and the three Phase 1 spikes with OCaml 5.4.1,
Dune 3.24.0, GTK 3.24.41, and WebKitGTK 2.52.3. WSLg logs EGL/Zink fallback
warnings on this host but no GTK critical warning after the Created-state
cleanup fix.

The same raw runtime gate also passes on a non-WSL Ubuntu 22.04.5 LTS VM
(X11 `DISPLAY=:0`, OCaml 5.4.1, Dune 3.25.0, GTK 3.24.33, WebKitGTK 2.50.4)
and under `xvfb-run`. The executable gate is `tool/run-linux-raw-gate.sh`;
it treats critical backend log messages, fatal errors, timeouts, and missing
automatic-probe completion markers as failures while allowing known non-critical
EGL/Zink and AT-SPI/dbind warnings. The Linux CI job runs the gate on ubuntu-24.04
under Xvfb.

## macOS toolchain

- UI toolkit/browser engine: Cocoa and WebKit system frameworks
- C++ compiler: C++14-capable `clang++` from the Xcode Command Line Tools
- Objective-C runtime library: `objc`
- Additional runtime-gate helper: Python 3 for process timeouts

`lib/raw/discover.ml` detects Darwin with `uname -s` and emits `-lc++`,
`-lobjc`, `-framework WebKit`, and `-framework Cocoa`. No pkg-config or
third-party WebView runtime installation is required. Probes that open windows
must run inside an interactive GUI login session. The executable gate is
`tool/run-macos-raw-gate.sh`; it covers lifecycle, dispatch, binding, close,
stress, bridge, async, and typed-hello smoke probes.
