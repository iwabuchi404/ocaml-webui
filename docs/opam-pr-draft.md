This PR adds [ocaml-webui](https://github.com/iwabuchi404/ocaml-webui), a library for building desktop applications using native WebViews.

### About ocaml-webui

Like Tauri, ocaml-webui uses the system WebView to display a web frontend in a desktop application.

It generates OCaml handler signatures and TypeScript command descriptors from a shared declaration. A common trace ID lets developers follow a request from the TypeScript frontend through the OCaml backend, making it easier to debug interactions between the two.

### Package name

Could we keep the name `ocaml-webui` under the exceptions described in [policy 7](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md#7-new-package-names-should-avoid-the-ocaml-prefixsuffix)?

The shorter name `webui` could be mistaken for a binding to [webui-dev/webui](https://github.com/webui-dev/webui), a separate project. This library uses [webview/webview](https://github.com/webview/webview).

Keeping the existing name would also maintain consistency with the published Dune libraries (`ocaml-webui.*`) and CLI (`ocaml-webui.command-gen`).

### Packaging and platform support

The release tarball includes the pinned webview headers. Building the library does not require Node.js.

The primary targets are Windows x86_64 and Ubuntu. macOS support is experimental.

Maintainer: @iwabuchi404

*This PR description was originally written in Japanese by the maintainer and translated into English with AI assistance.*
