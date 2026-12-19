# ocaml-webui 改名手順書

2026-12-19 作成。**Step 0–4 実施済み（2026-12-21）。** 名称 TypedWebView / `typed-webview`、
`v0.1.1` リリース済み。opam PR #31487 の差分は `typed-webview.0.1.1` へ更新済みで、
残るのは本人による PR 本文更新・メンテナー返信・掲載後確認のみ。
以下は計画書として残し、実施記録を末尾に追記する。

目的は、[opam PR #31487](https://github.com/ocaml/opam-repository/pull/31487) の
レビューを受け、[命名規定第7項](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md)
に沿って、WebView と型付き通信の用途が伝わる名前に統一すること。

## Step 0　名称・範囲を確定する

| 対象 | 現在 | 移行案 |
|---|---|---|
| 表示名 | ocaml-webui | TypedWebView |
| GitHub | iwabuchi404/ocaml-webui | iwabuchi404/typed-webview |
| opam・Dune package | ocaml-webui | typed-webview |
| Dune 公開ライブラリ | ocaml-webui.* | typed-webview.* |
| 生成器 | ocaml-webui.command-gen | typed-webview.command-gen |
| Git タグ・opam 版 | v0.1.0・0.1.0 | v0.1.1・0.1.1 |
| 配布物 | ocaml-webui-v0.1.0.tar.gz | typed-webview-v0.1.1.tar.gz |

- [ ] 本人が名前と版を確定する。GitHub の移行先、opam の既存名・申請中の名前を再確認する。
  メンテナーへの改名方針の返信は本人が行う。
- [ ] OCaml の `Webui_*` モジュール、Dune の内部ライブラリ名、FFI シンボル、
  JS のグローバル名・native binding 名、protocol v1、Command 名・payload・trace 形式を維持する。
  生成器の利用方法と Dune の依存名は利用者側にも変更が必要になる。
- [ ] 旧版と新版は同名の OCaml モジュールを公開する。移行検証は別 switch で行い、
  旧版を pin している利用者向けに切り替え手順を記載する。ローカルのフォルダ名変更は任意。

## Step 1　作業を分離する

- [ ] 本体、Usage Monitor、opam の Fork でそれぞれ `git status -sb` と差分を確認する。
  本体の基準 SHA、submodule SHA、既存タグと配布物のチェックサム、PR の head SHA を控える。
- [ ] 本体は専用ブランチで作業する。作成時点では Linux の依存修正が本体側で未コミット。
  `dune-project`、opam ファイル、CI の変更を確認し、改名と別コミットで扱う。
  申請ブランチの `bf5827cd` にある Linux 限定の `conf-pkg-config` と
  `conf-gtk3-webkit` を保ち、旧版の直接指定 `depexts` を復活させない。
- [ ] 既存の未コミット原稿 `docs/opam-pr-draft.md` と申請メモは本人の編集内容を保護する。
  旧名の履歴、過去の実測記録、旧リリース、vendor 内のファイルを一括置換しない。

## Step 2　本体の公開名を変更する

1. `dune-project` のプロジェクト名、package 名、GitHub の source・documentation と、
   ルート `dune` のライセンス install 先の package 指定を更新する。
2. `ocaml-webui.opam.template` を `typed-webview.opam.template` に移動する。
   旧生成ファイルを移動し、`opam exec -- dune build typed-webview.opam` で再生成する。
   旧名の opam ファイルが残っていないことを確認する。
3. `lib/*/dune` の9個の `public_name` と依存参照、`tool/command_gen/dune` の
   CLI 公開名を変更する。examples、spikes、test、生成器の使用例とエラー表示を確認する。
4. `.github/workflows/ci.yml` の生成差分チェック・lint、`tool/make-dist-archive.sh` の
   必須ファイルと既定の展開先を更新する。webview の固定 SHA とライセンス同梱を維持する。
5. 日英 README・Getting Started・利用ガイド・CHANGELOG を更新する。
   名前の対応表と旧版からの移行例を載せる。opam 掲載までは添付 tarball の導入方法を案内する。

**確認**　`git grep -n -i ocaml-webui` で残存箇所を分類する。互換性のために残す名前、
移行説明、履歴を除き、現行のコマンドやパスに旧名が残っていないこと。

## Step 3　公開前にビルドと移行を検証する

両方の frontend 依存を `web/phase3-atd-command` と `examples/typed-hello/web` で
それぞれ `npm ci` してから、リポジトリ直下で実行する。

```bash
opam exec -- dune build @all
opam exec -- dune runtest --force
opam exec -- dune build @phase3_ts_check @phase3_ts_test @typed_hello_ts_check
opam lint typed-webview.opam
git diff --check
```

- [ ] 改名をコミットしたクリーンな checkout で
  `bash tool/make-dist-archive.sh dist/typed-webview-v0.1.1.tar.gz` を実行する。
  別ディレクトリで展開し、最上位名・opam ファイル・ヘッダー・第三者ライセンスを照合する。
- [ ] 新しい switch で展開先から `opam install . --with-test` を実行する。
  `opam exec -- typed-webview.command-gen --emit-client client.ts` と `--decl` による生成を確認する。
  外部アプリを再ビルドし、実画面で ping、型付きエラー、cancel、timeout、再実行、trace を確認する。
  自動終了だけで合格にせず、全件成功のマーカーと終了コードを記録する。
- [ ] `D:/work/ai-usage-monitor` は別ブランチまたは検証コピーで、
  `ai-usage-monitor.opam`、`bin/dune`、`bin/commands.ml`、`lib/providers/dune`、
  `.github/workflows/ci.yml` の clone・pin・CLI・依存参照を点検する。
  ローカルでは新パッケージを pin し、取得・終了を検証する。新 URL が有効になるまで
  利用側の CI を新 URL に切り替えない。

**完了条件**　Windows と Ubuntu で生成・ビルド・外部利用の成功を確認し、
OS・SHA・ログを記録する。macOS は未検証部分を明示し Experimental を維持する。

## Step 4　GitHub を改名し、新版を公開する

- [ ] 公開対象と検証結果を本人が確認したら、[GitHub の Rename](https://docs.github.com/en/repositories/creating-and-managing-repositories/renaming-a-repository)
  で既存リポジトリを改名する。旧名を再利用しない。
- [ ] 各 clone の `git remote -v` を確認し、元の HTTPS / SSH 方式に合わせて
  `origin` を更新する。About、README リンク、旧 URL の転送、旧タグと添付物の取得を確認する。
- [ ] 新 URL で改名コミットを main に反映し、同じ SHA の Windows・Linux CI を確認する。
  CI 失敗時は公開を保留する。旧タグと既存アーカイブはそのまま残す。
- [ ] 検証済み SHA に新タグを付け、新名の tarball と SHA-256 を添付する。
  公開 URL から再取得し、ハッシュ、展開、導入、外部アプリのビルドを再確認する。
  Usage Monitor 側の変更も新 URL で検証する。

## Step 5　既存の opam PR を更新する

- [ ] `D:/work/opam-webui-0.1.0` で PR #31487 の状態と最新コメントを確認する。
  Open なら既存 head ブランチ `add-ocaml-webui-0.1.0` を維持する。
  sparse checkout の場合は `git sparse-checkout add packages/typed-webview` を先に実行する。
- [ ] 申請中の `packages/ocaml-webui/ocaml-webui.0.1.0/opam` を取り下げ、
  `packages/typed-webview/typed-webview.0.1.1/opam` を新しいリリースから生成する。
  [申請手順](opam-submission.ja.md)の旧名・版を読み替え、新 URL と実物の SHA-256 / SHA-512 を設定する。
- [ ] `opam lint` と依存解決を確認し、公式 master との比較が新名のファイル1件の追加だけになることを確認する。
  既存ブランチへ通常の push を行い、PR の差分と公式 CI を再確認する。
- [ ] **本人が** PR タイトル・本文を新名と版に合わせ、旧名の例外申請文を外してメンテナーに返信する。
  [公式ポリシー第14項](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md)
  に従い、機械生成のコメントにはその旨を明記する。
- [ ] マージ・掲載後に pin のない switch で `opam update`、`opam install typed-webview`
  と外部アプリの起動を確認し、日英ガイドを更新する。

---

## 実施記録（2026-12-21）

| Step | 結果 |
|---|---|
| Step 0 | TypedWebView / typed-webview / v0.1.1 で確定。`Webui_*` モジュール・FFI シンボル `ocaml-webui.raw.window.v1`・JS グローバル `__ocaml_webui_invoke`・protocol v1 は維持 |
| Step 1 | Linux 依存修正を `4d15969`（conf-gtk3-webkit/conf-pkg-config、fork `bf5827cd` と同方針）、docs を `280c7b9` として先行コミット。`rename-typed-webview` ブランチで作業 |
| Step 2 | `4c6825a` — dune-project/opam/9 lib public_name/command-gen/CI/dist script/README・getting-started・runtime-layers・commands-manifest・dependencies・CHANGELOG を新名へ。`ocaml-webui` 残存は履歴docs・FFI シンボル・JS グローバル・移行説明のみ（意図的） |
| Step 3 ビルド | Windows: `dune build @all` / `runtest --force`（worker_test 含む全件）/ `@phase3_ts_check @phase3_ts_test @typed_hello_ts_check` / `opam lint` / `git diff --check` 全て green |
| Step 3 archive | `dist/typed-webview-v0.1.0-3-g4c6825a.tar.gz`（328 files、SHA-256 `d90a5a9f42692d40c0d780efa92456871b5c13d3682f83d447ed1f8d7353547e`）。`v0.1.1` タグ後は `typed-webview-v0.1.1.tar.gz` 名になる |
| Step 3 install | Windows `twv-verify-win`・WSL `/home/aiue/twv-verify` で空 dir 展開→`opam install .`成功、`typed-webview.command-gen` 稼働、`share/typed-webview/` に LICENSE 3件、`dune runtest --force` 両 OS green |
| Step 3 ext-app | `D:/work/webui-ext-app` を新名へ更新（`typed-webview.command-gen`、`typed-webview.*` deps）。Windows `logs/win-twv-run.log`・WSL `logs/wsl-twv-run.log` とも `EXTAPP: ALL_PASS`（7/7 PASS） |
| Step 3b | `D:/work/ai-usage-monitor` ブランチ `rename-typed-webview` `2c44657` — opam 依存・bin/dune・commands.ml・providers/dune・CI（clone URL `iwabuchi404/typed-webview` + pin 新名）を更新。ローカル pin `typed-webview → D:/work/ocaml-webui#rename-typed-webview` で `dune build @all` green、実起動（provider fetch）確認。master へのマージは GitHub 改名後 |
| Step 4 | GitHub 改名完了（旧URLはリダイレクト）。remote更新後 `rename-typed-webview` を push、main を `9e83e28` にFF、同一SHAの CI green（windows 12m45s・linux 6m44s、run 50435449484）。タグ `v0.1.1` 作成、[リリース](https://github.com/iwabuchi404/typed-webview/releases/tag/v0.1.1) に `typed-webview-v0.1.1.tar.gz`（328 files、SHA-256 `901e2d03…b553a`）+ `.sha256` 添付。公開URLから再取得・hash照合・両OS install 再確認済み。ai-usage-monitor は `2c44657` を master へマージ済み |
| Step 5 | opam fork `eb850af5` — `packages/ocaml-webui/ocaml-webui.0.1.0` 削除、`packages/typed-webview/typed-webview.0.1.1/opam` をリリース物から生成（実物 SHA-256/512、conf-gtk3-webkit 依存を含む）、lint pass、同ブランチ push。PR #31487 の差分は新名1ファイルのみ。**残り本人作業**: PR タイトルを "New package typed-webview.0.1.1" へ、本文を新名へ書き換えてメンテナーへ返信、マージ後に pin なし `opam install typed-webview` 確認 |

**検証環境**: Windows x86_64 OCaml 5.4.1（switch `ocaml-webui-dist/pkg`）、Ubuntu WSL2 OCaml 5.5.0（switch `dist-test/pkg`）。macOS は未検証（Experimental 継続）。
