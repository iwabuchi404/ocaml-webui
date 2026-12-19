# Changelog

## Unreleased

## v0.1.1 — rename to TypedWebView

- Renamed the project to **TypedWebView** (`typed-webview`) per the opam
  naming policy. Repository, opam package, Dune public libraries
  (`typed-webview.*`), and the CLI (`typed-webview.command-gen`) use the
  new name. OCaml module names (`Webui_*`), the `__ocaml_webui_invoke`
  JS global, FFI symbols, protocol v1, Command names/payloads, and the
  trace format are unchanged — consumer source code needs no edits; only
  build wiring (dune `libraries`, `run` rules, opam pin) changes.
- Install notices under `share/typed-webview/` (was `share/ocaml-webui/`).
- Linux system dependencies now resolve via `conf-gtk3-webkit` and
  `conf-pkg-config` instead of a fixed `depexts` list (same approach as
  the opam-repository submission).

## v0.1.0 (2026-12-15)

- Support OCaml 5.5 in the command generator. Reject unsupported type
  declarations with a source location instead of a pattern-match failure.

- Install upstream webview and WebView2 SDK notices under
  `share/ocaml-webui/`. Remove the unused owebview submodule and its D3 demo.
  Preserve LF line endings in shell scripts.
- Limit opam availability to Linux, macOS and x86_64 Windows. The Windows
  build uses the MinGW-w64 toolchain.
- Fix the generated handler field and async cancellation examples in both
  getting-started guides.

## v0.1.0-rc.1

Changes since the v0.1 prototype. Public APIs may change during 0.x.

### Installation and compatibility

- The release tarball includes the pinned webview sources. Install from the
  extracted directory with `opam install .` without cloning submodules or
  installing Node.js. The TypeScript examples still need Node.js and npm.
- The [runtime guide](docs/runtime-layers.md) covers tracing, cancellation,
  one-shot processes, supervised workers, and resource cleanup. The README
  now distinguishes recommended, low-level, experimental, and reference APIs.
- Use OCaml 5.4.x. Windows x86_64 and Ubuntu are the primary release targets.
  macOS arm64 is experimental. Archive installation and external applications
  on macOS remain unverified. Native close may retain Cocoa WebView objects;
  late callbacks after close still need investigation.

### Runtime and examples

- Submit binding replies directly on the UI thread to avoid queuing work
  against a destroyed engine. Release the OCaml runtime lock while native
  teardown drains callbacks.
- Strengthen the Domain exception probe and check off-main-thread Window
  creation independently of the single-window limit.
- macOS backend: add Cocoa/WebKit build support, enforce the same one-live
  Window/process-initial-thread contract as Linux, support the native-close
  verification hook, and add an interactive macOS raw runtime gate.
- typed-hello: align the `trace.recent` TypeScript contract with the unified
  trace wire format and add a typecheck alias for the generated client/UI.
- Linux backend: freeze the initial public contract as one live Window at a
  time, created on the process initial thread.
- Linux backend: verified the raw runtime gate on a non-WSL Ubuntu VM/X11 and
  added an Xvfb-based Linux CI gate with critical-log classification.

## v0.1 — documented prototype (2026-11-22)

First article-reader-facing state. Prototype status: APIs are not frozen.

### Command generation

- `ocaml-webui.command-gen`: generates OCaml handler contracts +
  registration (`commands_gen.ml`) and TypeScript descriptors
  (`commands_gen.ts`) from a single input.
- Two inputs, one IR: `--decl commands.ml` (restricted-OCaml-syntax
  declarations — types + `command` applications, recommended for new
  apps) and `--manifest commands.json` (the underlying IR).
- `--emit-client`: emits the canonical `client.ts` protocol v1 client.
- Missing handlers are compile errors; forgetting a `pack` is
  structurally impossible.

### Runtime libraries

- `ocaml-webui.raw` — owned WebView binding (WebView2 / WebKitGTK),
  lifecycle state machine.
- `ocaml-webui.bridge-atd` — protocol v1 envelope, ATD payload codecs,
  structured errors.
- `ocaml-webui.async` — domain-based async Commands, cooperative
  cancellation, watchdog timeouts.
- `ocaml-webui.trace` — unified trace across JS → OCaml → Worker.
- `ocaml-webui.exec` — one-shot external process execution.
- `ocaml-webui.worker` / `ocaml-webui.resource` — explicit Worker
  separation and resource scoping.

### Examples

- `examples/minimal` — raw protocol v1 envelope, no npm, no codegen.
- `examples/typed-hello` — `commands.ml` → full generated pipeline:
  sync ATD Command, async Command with cancel/timeout, `raw_json`
  trace Command.

### Known limits

- `commands.ml` is parsed, not compiled (no Merlin typecheck yet).
- No JS→OCaml event push; JS-side events are not recorded in the trace.
- Linux backend: one live Window at a time.
