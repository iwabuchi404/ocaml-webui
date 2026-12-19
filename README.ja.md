# TypedWebView

デスクトップWebView UIのためのOCamlアプリケーションランタイム — 型付き
Command、構造化エラー、協調キャンセル、そして JavaScript → OCaml →
Worker をまたぐ単一トレース。

> **改名:** このプロジェクトは `v0.1.0` まで `ocaml-webui` でした。`v0.1.1` から
> リポジトリ・opam パッケージ・Dune ライブラリ（`typed-webview.*`）・
> CLI（`typed-webview.command-gen`）は新しい名前を使います。
> OCaml モジュール名（`Webui_*`）、JS bridge global、protocol v1、
> wire形式は不変です。[移行](#ocaml-webui-からの移行)を参照。
>
> **[v0.1.0](https://github.com/iwabuchi404/typed-webview/releases/tag/v0.1.0)** のソースアーカイブを公開しています（旧名の下で）。
> 初めて使う方は[型付きCommandの導入ガイド](docs/getting-started.ja.md)をご覧ください。
> 0.x 系では API が変更される可能性があります。

## これは何か

Commandを一度だけ定義します — 制限OCaml構文の宣言ファイル
（`commands.ml`。新規アプリはこれが推奨入力）— `typed-webview.command-gen`
がbridgeの両側を生成します：

- OCaml: `handlers` record（handler欠落は**コンパイルエラー**）、codec、
  登録リスト。
- TypeScript: 型付き `CommandDescriptor`。
- canonical JS client（`--emit-client`）— protocol v1 を実装する
  `invokeCommand` / `cancelCommand` / `ProtocolError` /
  `ApplicationError`。

`traceId` / `requestId` が1つ、JSのinvokeからOCaml handler、worker
domain、外部プロセスまで追従します — 層ごとのログではなく、一本の
統一トレースです。

## クイックスタート

```bash
git clone --recurse-submodules https://github.com/iwabuchi404/typed-webview.git
cd typed-webview
opam switch create . 5.4.1
opam install . --deps-only   # または下記のpin手順
cd examples/typed-hello/web && npm ci && cd ../..
opam exec -- dune exec examples/typed-hello/bin/main.exe
```

`--recurse-submodules` は必須 — `vendor/webview` はsubmoduleであり、
無しではビルドに失敗します。Windowsでは先に
[プラットフォーム](#プラットフォーム) の前提環境を確認してください
（WebView2 runtime、MinGW-w64 C++ toolchain）。

`examples/typed-hello` は想定する経路全体を実演します：

| Command        | 実演内容                                               |
|----------------|--------------------------------------------------------|
| `hello.ping`   | sync ATD Command、型付き validation error              |
| `work.count`   | worker domain上のasync Command、JS cancel、timeout watchdog |
| `trace.recent` | 統一trace ring bufferを読む raw_json Command            |

`examples/minimal` は同じ境界をnpm・コード生成無しで示すサンプル —
手組みの protocol v1 envelope が passthrough codec を呼びます。wireの
素形を見るためのもので、実アプリのコピー元にはしません。

ライブラリとして使う手順: [docs/getting-started.ja.md](docs/getting-started.ja.md)
新規アプリは `commands.ml` 宣言を使ってください —
[docs/getting-started.ja.md](docs/getting-started.ja.md)。JSON
manifestは中間表現として残っています
（[docs/commands-manifest.ja.md](docs/commands-manifest.ja.md)）。
その他のdocsは [docs/README.ja.md](docs/README.ja.md)（現行
リファレンス vs 計画・履歴資料の索引）参照。
English docs: [README.md](README.md) /
[docs/getting-started.md](docs/getting-started.md) /
[docs/commands-manifest.md](docs/commands-manifest.md)

## プラットフォーム

| プラットフォーム | バックエンド | 状態 |
|---|---|---|
| Windows 10/11 | WebView2 | 検証済み。複数Window同時実行可 |
| Linux (Ubuntu 24.04 / WSL2) | WebKitGTK 4.1 | 検証済み。**同時Windowは1つ**、`Window.create`はプロセス初期スレッド上必須 |
| Linux (非WSL) | WebKitGTK 4.1 | Ubuntu 22.04 VM/X11で検証済み。ubuntu-24.04 CIでもXvfb gateを実行 |
| macOS (arm64) | Cocoa/WebKit | **Experimental**。リポジトリ内で起動・応答・終了は確認済みだが、アーカイブ導入・外部アプリ検証は未実施。**同時Windowは1つ**、`Window.create`はプロセス初期スレッド上必須 |

LinuxとmacOSの「同時Windowは1つ、プロセス初期スレッド上でcreate」は初期公開契約として
freeze済みです。明示destroy後の順次create/destroyは利用できます。

v0.1.0ではmacOSを **Experimental** とします。リポジトリ内検証では起動・応答・
終了を確認済みですが、配布アーカイブからの導入、外部アプリでの実行、
native close後のWebView参照残留・遅延callbackの調査は未実施です。
検証済みの公開区分はWindows x86_64とUbuntuです。

## ライセンス

TypedWebView 本体は [MIT](LICENSE) です。同梱する webview は MIT、
WebView2 SDK ヘッダーは BSD 3-Clause です。
[第三者ライセンスと再配布時の注意](docs/dependencies.md)も参照してください。

## 公開ライブラリ

| ライブラリ | 用途 |
|---|---|
| `typed-webview.raw` | 自前のネイティブWebViewバインディング: Windowライフサイクル、binding、Call |
| `typed-webview.bridge-atd` | 型付きCommand bridge — 主経路 |
| `typed-webview.async` | Domainベースの非同期処理、cancel token、並列結果収集 |
| `typed-webview.trace` | 統一トレースイベント + ring buffer |
| `typed-webview.exec` | one-shot外部プロセス実行（timeout/cancel/上限） |
| `typed-webview.worker` | 永続NDJSON supervised worker |
| `typed-webview.resource` | ライフサイクル連動のリソース管理 |
| `typed-webview.command-schema` | spike共用のATDスキーマ。参考用 |
| `typed-webview.bridge-baseline` | 手書きbridge — **参考・比較用のみ**。推奨経路ではない |
| `typed-webview.command-gen` | 実行ファイル: manifest → OCaml + TS コード生成 |

### API の安定性と公開範囲

| 区分 | モジュール | 位置づけ |
|---|---|---|
| 推奨経路 | `bridge-atd`、`command-gen`、emitされる`client.ts` | アプリを作る文書化された経路 |
| 低レベル部品 | `raw`、`async`、`trace` | 公開だが推奨経路より下位 |
| 実験的 | `worker`、`exec`、`resource` | 動作するが最も変更の可能性が高い |
| 参考のみ | `bridge-baseline`、`command-schema` | 比較・テスト用 — 新規アプリ向けではない |

- `commands.ml` は `command-gen` が読む**制限宣言構文** — parseは
  されるがcompileはされない（[getting-started.ja.md](docs/getting-started.ja.md)
  参照）。JSON manifestは中間表現として残る（`--manifest`）。
- **protocol v1 envelope** が emit `client.ts` と `bridge-atd` の間の
  wire上の契約。wireを壊す変更はprotocol番号を上げてchangelogで告知する。
  OCaml/TSのAPIは0.xの間は変更の可能性がある。


各レイヤーの使い方（trace/async/exec/worker/resourceの組み合わせ）:
[docs/runtime-layers.ja.md](docs/runtime-layers.ja.md)。

## リポジトリ構成

```
lib/            公開ライブラリ
js/webui_client.ts   canonical TS client（--emit-client の出力元）
tool/command_gen/    manifestコード生成器
test/         headless単体・結合テスト（dune runtest）
spikes/       対話型WebView probe（dune exec）
examples/     利用者向けサンプル（minimal, typed-hello）
docs/         設計資料・リファレンス
```

## opamでのインストール（git pin）

> **重要:** `opam pin add <pkg> git+https://...` は git submodule を初期化
> しません。`vendor/webview`（C++ stubsが必要とする上流ヘッダ）は
> submoduleなので、素のURL pinはビルドに失敗します。下記の通り
> `--recurse-submodules` でcloneしてローカルパスをpinしてください —
> early adopter向けの推奨手順です。

```bash
git clone --recurse-submodules https://github.com/iwabuchi404/typed-webview.git
cd typed-webview
opam switch create . 5.4.1
opam pin add typed-webview .
opam install typed-webview
```

OCamlライブラリのみ使う場合はnode不要。esbuild経路が必要なのは
`examples/typed-hello` と TS probe のビルド時だけです。

## 前提環境

### Windows

- WebView2 runtime 入りの Windows 10 / 11
- opam 2.5以降、プロジェクトローカル OCaml 5.4.1 switch
- dune と対応する MinGW-w64 C++ toolchain
  （`opam install dune yojson conf-c++ conf-mingw-w64-g++-x86_64`）

### macOS

- Cocoa/WebKit system framework（macOS付属）
- C++14対応 `clang++` を含む Xcode Command Line Tools
- optionalなraw runtime gateのtimeout wrapper用 Python 3
- 実Windowを開くprobe用の対話GUI login session

### Linux 移植性検証

- OCaml 5.4以降、Dune 3.18以降
- Yojson 3.0以降
- C++14コンパイラと `pkg-config`
- GTK 3 / WebKitGTK 4.1 開発パッケージ

Ubuntu 24.04 / WSL2:

```bash
sudo apt update
sudo apt install -y build-essential pkg-config opam \
  libgtk-3-dev libwebkit2gtk-4.1-dev
```

## 開発・probe

`dune runtest` の headlessテストはディスプレイ不要。Linuxのraw runtime gateは
次の1コマンドで実行でき、GTK critical・timeout・完了marker欠落を失敗扱いにし、
WSLgのEGL/Zink fallback warningは失敗扱いにしません:

```bash
tool/run-linux-raw-gate.sh          # 既存のX display
xvfb-run -a tool/run-linux-raw-gate.sh  # headless CI相当
```

macOSでも同等のgateを実行できます。対話GUI login session内で実行してください:

```bash
tool/run-macos-raw-gate.sh
```

実WebViewを開く個別probeは手動実行:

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

async Command probeは `define_async` をend-to-endで検証 — worker
domain実行、JS cancel、OCaml/JS timeout、close-while-pending:

```powershell
opam exec -- dune exec spikes/async-command/main.exe
```

Phase spike（証拠として保持）:

```powershell
opam exec -- dune exec spikes/phase1-threading/main.exe -- --auto
opam exec -- dune exec spikes/phase1-domain-dispatch/main.exe -- --auto
opam exec -- dune exec spikes/phase1-window-close/main.exe
opam exec -- dune exec spikes/phase2-handwritten-bridge/main.exe
opam exec -- dune exec spikes/phase3-atd-command/main.exe   # web/phase3-atd-command/ で npm ci が必要
```

resource-safety probeは意図的に生きたWindowをfinalizeしてleak検出を
確認するため、成功終了でもbackend cleanup warningが出る場合があります。
WSLgではEGL/Zink fallback warningも出ますが結果には影響しません。

## ocaml-webui からの移行

`v0.1.1` で改名しました。変わるのはパッケージ面の名前だけです:

| 旧（`≤ v0.1.0`） | 新（`≥ v0.1.1`） |
|---|---|
| `iwabuchi404/ocaml-webui` | `iwabuchi404/typed-webview` |
| opam `ocaml-webui` | `typed-webview` |
| `ocaml-webui.*` Duneライブラリ | `typed-webview.*` |
| `ocaml-webui.command-gen` | `typed-webview.command-gen` |
| `ocaml-webui-*.tar.gz` | `typed-webview-*.tar.gz` |

不変: OCamlモジュール名（`Webui_raw`、`Webui_bridge_atd` など）、
`__ocaml_webui_invoke` JS global、FFIシンボル名、protocol v1、
Command名/payload、traceイベント形式 — handlerとUIの**ソースは
編集不要**です。変わるのはビルド配線だけです:

```diff
 (libraries
-  ocaml-webui.raw ocaml-webui.bridge-atd ocaml-webui.async ocaml-webui.trace)
+  typed-webview.raw typed-webview.bridge-atd typed-webview.async typed-webview.trace)
```

```diff
- (run ocaml-webui.command-gen --decl commands.ml --atd app.atd ...)
+ (run typed-webview.command-gen --decl commands.ml --atd app.atd ...)
```

旧パッケージをpinしている場合は別switchで切り替えてください
（同名のOCamlモジュールを公開するため共存できません）:

```bash
opam remove ocaml-webui
opam pin add typed-webview git+https://github.com/iwabuchi404/typed-webview#v0.1.1
opam install typed-webview
```

## 設計資料

- [`Webui_raw`: OCaml WebView raw binding design](docs/webui-raw-binding-design.md)
- [`Webui_raw`: OCaml WebView raw binding設計（日本語）](docs/webui-raw-binding-design.ja.md)
- [`Webui_raw` implementation status（日本語）](docs/webui-raw-implementation-status.ja.md)
- [Handwritten bridge baseline design（日本語）](docs/handwritten-bridge-baseline.ja.md)
- [Command SSOT Phase 0 inventory（日本語）](docs/command-ssot-phase0-inventory.ja.md)
- [Dependency provenance](docs/dependencies.md)
