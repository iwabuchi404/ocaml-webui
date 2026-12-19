# TypedWebView

[日本語版 README](README.ja.md)

An OCaml application runtime for desktop WebView UIs — typed commands,
structured errors, cooperative cancellation, and a single trace spanning
JavaScript → OCaml → workers.

> **Renamed:** this project was `ocaml-webui` through `v0.1.0`; from
> `v0.1.1` the repository, opam package, Dune libraries
> (`typed-webview.*`), and CLI (`typed-webview.command-gen`) use the new
> name. OCaml module names (`Webui_*`), the JS bridge global, protocol
> v1, and wire formats are unchanged. See
> [migration](#migrating-from-ocaml-webui).
>
> **[v0.1.0](https://github.com/iwabuchi404/typed-webview/releases/tag/v0.1.0)** is available as a source release (under the old name).
> Start with the [typed command guide](docs/getting-started.md).
> APIs may change during 0.x.

## What it is

You define Commands once — in a restricted-OCaml-syntax declaration
file (`commands.ml`), which is the recommended input for new apps — and
`typed-webview.command-gen` generates both sides of the bridge:

- OCaml: a `handlers` record (missing a handler is a **compile error**),
  codecs, and the registration list.
- TypeScript: typed `CommandDescriptor`s.
- A canonical JS client (`--emit-client`) implementing protocol v1 with
  `invokeCommand`, `cancelCommand`, `ProtocolError`, and `ApplicationError`.

One `traceId`/`requestId` follows each call through the JS invoke, OCaml
handler, worker domains, and external processes — one unified trace, not
per-layer logs.

## Quickstart

```bash
git clone --recurse-submodules https://github.com/iwabuchi404/typed-webview.git
cd typed-webview
opam switch create . 5.4.1
opam install . --deps-only   # or pin per below
cd examples/typed-hello/web && npm ci && cd ../..
opam exec -- dune exec examples/typed-hello/bin/main.exe
```

`--recurse-submodules` is required — `vendor/webview` is a submodule and
the build fails without it. On Windows, check the prerequisites in
[Platform support](#platform-support) first (WebView2 runtime, MinGW-w64
C++ toolchain).

`examples/typed-hello` demonstrates the full intended path:

| Command       | Shows                                              |
|---------------|----------------------------------------------------|
| `hello.ping`  | sync ATD Command, typed validation errors           |
| `work.count`  | async Command on a worker domain, JS cancel, timeout watchdog |
| `trace.recent`| raw_json Command reading the unified trace ring buffer |

`examples/minimal` is the same boundary with no npm and no code generation
— a hand-built protocol v1 envelope calling a passthrough codec. Read it
to see the wire shape; don't copy it for real apps.

To consume as a library, see [docs/getting-started.md](docs/getting-started.md).
New apps should use `commands.ml` declarations — see
[docs/getting-started.md](docs/getting-started.md). The JSON manifest
remains as the underlying intermediate form
([docs/commands-manifest.md](docs/commands-manifest.md)).
All other docs: [docs/README.md](docs/README.md) (index of current
reference vs. plan/history documents).

## Platform support

| Platform | Backend   | Status                                  |
|----------|-----------|-----------------------------------------|
| Windows 10/11 | WebView2 | Verified; concurrent windows supported |
| Linux (Ubuntu 24.04 / WSL2) | WebKitGTK 4.1 | Verified; **one live window at a time**, `Window.create` must run on the process initial thread |
| Linux (non-WSL) | WebKitGTK 4.1 | Verified on an Ubuntu 22.04 VM/X11; ubuntu-24.04 CI runs the Xvfb gate |
| macOS (arm64) | Cocoa/WebKit | **Experimental**; launch/response/close verified in-repo, but archive install + external-app verification not yet done. **One live window at a time**, `Window.create` must run on the process initial thread |

The Linux and macOS restriction — one live window at a time and creation on
the process initial thread — is frozen as the initial public contract.
Sequential create/destroy after an explicit destroy is supported.

macOS is marked **Experimental** for v0.1.0: in-repo verification covered
launch, response, and close, but the distribution-archive install, the
external-app run, and the investigation of possible WebView reference
retention / delayed callbacks after a native close have not been performed.
Windows x86_64 and Ubuntu are the verified platforms.

## License

TypedWebView is [MIT licensed](LICENSE). The bundled webview sources use MIT
and the WebView2 SDK header uses BSD 3-Clause. See the
[third-party notices and redistribution terms](docs/dependencies.md).

## Public libraries

| Library                    | Purpose                                                        |
|----------------------------|----------------------------------------------------------------|
| `typed-webview.raw`          | Owned native WebView binding: window lifecycle, bindings, calls |
| `typed-webview.bridge-atd`   | Typed Command bridge — the main path                            |
| `typed-webview.async`        | Domain-based async work, cancellation tokens, parallel results  |
| `typed-webview.trace`        | Unified trace events + ring buffer                              |
| `typed-webview.exec`         | One-shot external process execution (timeout/cancel/limits)     |
| `typed-webview.worker`       | Persistent supervised NDJSON workers                            |
| `typed-webview.resource`     | Lifecycle-scoped resource management                            |
| `typed-webview.command-schema` | ATD schema shared by spikes; reference                        |
| `typed-webview.bridge-baseline` | Handwritten bridge — **reference/comparison only**, not the recommended path |
| `typed-webview.command-gen`  | Executable: manifest → OCaml + TS codegen                       |

### API stability and public surface

| Tier | Modules | Contract |
|---|---|---|
| Recommended path | `bridge-atd`, `command-gen`, emitted `client.ts` | The documented way to build apps |
| Low-level building blocks | `raw`, `async`, `trace` | Public but beneath the recommended path |
| Experimental | `worker`, `exec`, `resource` | Working but most likely to change |
| Reference only | `bridge-baseline`, `command-schema` | Kept for comparison/tests — not for new apps |

- `commands.ml` is a **restricted declaration syntax** read by
  `command-gen` — it is parsed, not compiled (see
  [getting-started.md](docs/getting-started.md)). The JSON manifest
  remains the underlying IR (`--manifest`).
- The **protocol v1 envelope** is the wire contract between the emitted
  `client.ts` and `bridge-atd`. Wire-breaking changes will bump the
  protocol number and are announced in the changelog; OCaml/TS APIs may
  still change during 0.x.

Layer-by-layer usage (trace/async/exec/worker/resource and how they
compose): [docs/runtime-layers.md](docs/runtime-layers.md).

## Repository layout

```
lib/            public libraries
js/webui_client.ts   canonical TS client (emitted by --emit-client)
tool/command_gen/    manifest code generator
test/         headless unit/integration tests (dune runtest)
spikes/       interactive WebView probes (dune exec)
examples/     user-facing samples (minimal, typed-hello)
docs/         design docs and references
```

## Installing with opam (git pin)

> **Important:** `opam pin add <pkg> git+https://...` does **not** initialize
> git submodules. `vendor/webview` (upstream headers required by the C++
> stubs) is a submodule, so a plain URL pin fails to build. Clone with
> `--recurse-submodules` and pin the local path instead — this is the
> recommended flow for early adopters.

```bash
git clone --recurse-submodules https://github.com/iwabuchi404/typed-webview.git
cd typed-webview
opam switch create . 5.4.1
opam pin add typed-webview .
opam install typed-webview
```

Consumers of only the OCaml libraries do not need node; the esbuild path is
required only to build `examples/typed-hello` and the TS probes.

## Prerequisites

### Windows

- Windows 10 or 11 with the WebView2 runtime
- opam 2.5 or later, project-local OCaml 5.4.1 switch
- dune and the matching MinGW-w64 C++ toolchain
  (`opam install dune yojson conf-c++ conf-mingw-w64-g++-x86_64`)

### macOS

- Cocoa/WebKit system frameworks (provided by macOS)
- Xcode Command Line Tools with a C++14-capable `clang++`
- Python 3 for the timeout wrapper in the optional raw runtime gate
- an interactive GUI login session for probes that open real windows

### Linux portability verification

- OCaml 5.4 or later and Dune 3.18 or later
- Yojson 3.0 or later
- a C++14 compiler and `pkg-config`
- GTK 3 and WebKitGTK 4.1 development packages

On Ubuntu 24.04 / WSL2:

```bash
sudo apt update
sudo apt install -y build-essential pkg-config opam \
  libgtk-3-dev libwebkit2gtk-4.1-dev
```

## Development / probes

Headless tests run via `dune runtest` without a display. The Linux raw runtime
gate is executable as one command; it fails on GTK criticals, timeouts, and
missing completion markers, while allowing WSLg's EGL/Zink fallback warnings:

```bash
tool/run-linux-raw-gate.sh              # existing X display
xvfb-run -a tool/run-linux-raw-gate.sh  # headless CI-equivalent
```

On macOS the equivalent gate must run in an interactive GUI session:

```bash
tool/run-macos-raw-gate.sh
```

Probes that open real WebView windows run manually:

```powershell
opam exec -- dune build @all
opam exec -- dune exec test/raw/lifecycle_probe.exe
opam exec -- dune exec test/raw/dispatch_probe.exe
opam exec -- dune exec test/raw/binding_probe.exe
opam exec -- dune exec test/raw/window_close_stress.exe -- --iterations 20
opam exec -- dune exec test/raw/multi_window_stress.exe -- --cycles 10 --dispatches 40
opam exec -- dune exec test/raw/pending_call_stress.exe -- --cycles 10 --calls 48
opam exec -- dune exec test/raw/abnormal_cleanup_probe.exe
opam exec -- dune exec test/raw/native_close_probe.exe
opam exec -- dune exec test/raw/resource_safety_probe.exe
opam exec -- dune exec test/bridge_atd/install_probe.exe
opam exec -- dune runtest test/bridge_baseline
```

The async Command probe exercises `define_async` end to end — worker-domain
execution, JS cancel, OCaml/JS timeouts, close-while-pending — against a
real WebView2 window:

```powershell
opam exec -- dune exec spikes/async-command/main.exe
```

Phase spikes (kept as evidence):

```powershell
opam exec -- dune exec spikes/phase1-threading/main.exe -- --auto
opam exec -- dune exec spikes/phase1-domain-dispatch/main.exe -- --auto
opam exec -- dune exec spikes/phase1-window-close/main.exe
opam exec -- dune exec spikes/phase2-handwritten-bridge/main.exe
opam exec -- dune exec spikes/phase3-atd-command/main.exe   # requires npm ci in web/phase3-atd-command/
```

The resource-safety probe deliberately finalizes one live Window to verify
leak detection and may emit a backend cleanup warning while still exiting
successfully. WSLg may emit EGL/Zink fallback warnings that do not affect
the result.

## Migrating from ocaml-webui

The project was renamed at `v0.1.1`. Only packaging-level names changed:

| Old (`≤ v0.1.0`) | New (`≥ v0.1.1`) |
|---|---|
| `iwabuchi404/ocaml-webui` | `iwabuchi404/typed-webview` |
| opam `ocaml-webui` | `typed-webview` |
| `ocaml-webui.*` Dune libraries | `typed-webview.*` |
| `ocaml-webui.command-gen` | `typed-webview.command-gen` |
| `ocaml-webui-*.tar.gz` | `typed-webview-*.tar.gz` |

Unchanged: OCaml module names (`Webui_raw`, `Webui_bridge_atd`, …), the
`__ocaml_webui_invoke` JS global, FFI symbol names, protocol v1, Command
names/payloads, and the trace event format — so handler and UI **source
code needs no edits**. What changes is only build wiring:

```diff
 (libraries
-  ocaml-webui.raw ocaml-webui.bridge-atd ocaml-webui.async ocaml-webui.trace)
+  typed-webview.raw typed-webview.bridge-atd typed-webview.async typed-webview.trace)
```

```diff
- (run ocaml-webui.command-gen --decl commands.ml --atd app.atd ...)
+ (run typed-webview.command-gen --decl commands.ml --atd app.atd ...)
```

If you pinned the old package, switch pins in a separate switch (both
packages expose the same OCaml module names, so they cannot coexist):

```bash
opam remove ocaml-webui
opam pin add typed-webview git+https://github.com/iwabuchi404/typed-webview#v0.1.1
opam install typed-webview
```

## Design docs

- [`Webui_raw`: OCaml WebView raw binding design](docs/webui-raw-binding-design.md)
- [`Webui_raw`: OCaml WebView raw binding設計（日本語）](docs/webui-raw-binding-design.ja.md)
- [`Webui_raw` implementation status（日本語）](docs/webui-raw-implementation-status.ja.md)
- [Handwritten bridge baseline design（日本語）](docs/handwritten-bridge-baseline.ja.md)
- [Command SSOT Phase 0 inventory（日本語）](docs/command-ssot-phase0-inventory.ja.md)
- [Dependency provenance](docs/dependencies.md)
