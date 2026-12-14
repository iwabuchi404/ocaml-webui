# ocaml-webui v0.1.0-rc.1 — Typed desktop WebView apps in OCaml

Define a command once in `commands.ml` and generate both its OCaml handler
contract and its TypeScript client descriptor. Follow a request through the
bridge with one trace ID, cancel long-running work, or set a timeout.

This release candidate packages the native WebView sources with the library.
It also adds experimental Cocoa/WebKit support and improves shutdown handling
when a window closes with a reply pending.

## Install from the release assets

Download **ocaml-webui-v0.1.0-rc.1.tar.gz** and its **.sha256** file from
Assets. GitHub's automatic source archives omit required submodule contents.
Use an OCaml 5.4.x switch and the [native prerequisites](https://github.com/iwabuchi404/ocaml-webui/blob/v0.1.0-rc.1/README.md).
Run these commands in Bash from the download directory.

```bash
dist=ocaml-webui-v0.1.0-rc.1
sha256sum -c "$dist.tar.gz.sha256"
tar -xzf "$dist.tar.gz" && cd "$dist"
opam install .
```

On macOS, use `shasum -a 256 -c "$dist.tar.gz.sha256"` for verification.
Node.js is only needed for the frontend build. To try the included demo,
run the following from the extracted directory with Node.js and npm installed.

```bash
(cd examples/typed-hello/web && npm ci)
opam exec -- dune exec examples/typed-hello/bin/main.exe
```

## Platform support and known limits

- Windows x86_64 uses WebView2. Ubuntu uses GTK 3 and WebKitGTK 4.1.
- macOS arm64 uses Cocoa/WebKit and is experimental. In-repository GUI probes
  passed. Archive installation and external app builds are unverified on Mac.
  Closing a native window may retain WebView objects. Late callbacks after
  close still need investigation.
- On Ubuntu and macOS, create windows on the initial thread and destroy the
  current window before creating another.
- APIs may change during 0.x. The generator parses a restricted subset of
  OCaml syntax in `commands.ml`. Worker, Exec, and Resource are experimental.

[Getting started](https://github.com/iwabuchi404/ocaml-webui/blob/v0.1.0-rc.1/docs/getting-started.md) ·
[日本語ガイド](https://github.com/iwabuchi404/ocaml-webui/blob/v0.1.0-rc.1/docs/getting-started.ja.md) ·
[Changelog](https://github.com/iwabuchi404/ocaml-webui/blob/v0.1.0-rc.1/CHANGELOG.md)

Please [report installation or runtime issues](https://github.com/iwabuchi404/ocaml-webui/issues)
with your OS, OCaml version, and the first failing command.
