# ocaml-webui 0.1.0 の opam 掲載準備

2026-12-15。公開中の [rc.1](https://github.com/iwabuchi404/ocaml-webui/releases/tag/v0.1.0-rc.1)
を基準にした正式版向けの準備記録。正式版の公開、公式への PR、採用は未実施。

## 申請前の判断

- [公式ポリシー §5–7、§14](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md)
  では、新規名の `ocaml-` 接頭辞を避けることを推奨している。例外は個別判断。
  `ocaml-webui` と `webui` は調査時に公式の packages 配下に同名ディレクトリがなかった。
  既存の Dune 公開名と CLI を使うアプリがあるため、最初の提案は `ocaml-webui` の維持。
  名前の受理は未確定。変更する場合は Dune の package 名、public_name、
  サンプル、外部アプリの移行を先に検討する。
- GitHub のタグは `v0.1.0`、opam のバージョンは `0.1.0`。
  [掲載条件](https://github.com/ocaml/opam-repository/blob/master/governance/policies/archiving.md)
  と照らし、保守対象は既存の `x-maintenance-intent: ["(latest)"]` を維持する。
- [公式 CI の連絡先チェック](https://github.com/ocurrent/opam-repo-ci/blob/master/opam-ci-check/lint/opam_ci_check_lint.ml)
  は `bug-reports` があれば通る。GitHub Issues の公開 URL を維持する。
  [公式ポリシー第14項](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md#14-package-contributors-accounts-should-have-a-human-behind-them)
  では Bot からの新規申請も認めている。人間の連絡先をタグ付けし、機械生成のコメントには
  その旨を明記する。長い自動回答や自動解析ログの投稿は避け、レビュアーからの質問・
  助言には人間が回答する。下の本文案を使う場合も AI 支援の明記を残す。
- Windows は x86_64 MinGW-w64 を想定。Linux は GTK 3 と WebKitGTK 4.1、
  macOS は Cocoa/WebKit が必要。macOS arm64 は Experimental。
  Linux の depexts は Debian 系、Fedora、Arch 系を記載。Ubuntu 以外、
  Windows MSVC、Intel Mac の動作実績は今回の検証に含めない。
- [依存関係とライセンス](dependencies.md)を参照。プロジェクト本体の MIT を維持。
  webview と WebView2 SDK の通知をインストール対象に追加した。
  rc.1 に含まれた参考用 owebview の D3 7.9.0 は、
  [利用許諾文](https://github.com/d3/d3/blob/v7.9.0/LICENSE)の同梱を確認できなかった。
  公開済み tarball を差し替えず、rc.1 の説明または追加添付で通知を補うことを推奨する。
  rc.1 後に参考用の `vendor/owebview` を submodule ごと削除した。
  現行のビルドと配布物に D3 は含まれない。

## ローカル検証

| 項目 | 確認結果 |
|---|---|
| Windows x86_64、OCaml 5.4.1 | 試作 tarball から `dune build -p ocaml-webui @install @runtest` と別 prefix へのインストールに成功 |
| Ubuntu WSL2、OCaml 5.5.0 | 従来の生成器で `Ptype_external` による警告8のエラーを再現。修正後に開発ビルド、`opam install . --with-test`、`dune runtest --force`、client 出力が成功 |
| 配布内容 | 参考用ツリーなし、tool のシェルスクリプトは LF。両 OS で `share/ocaml-webui/` にライセンス2件と依存関係文書あり |
| Getting Started | 日英の宣言、Dune rule、handler を別ディレクトリでビルド。生成された TS descriptor は `appPing` |
| opam | 生成ファイルと試作用 URL・SHA-256/512 を付けたメタデータの lint 成功。Windows で試作メタデータの dry-run 成功。公式 CI は未実施 |

5.5.0 の検証を受けて OCaml の予防的上限を削除した。下限 5.4 は従来のサポート範囲を維持。
上記は正式版の配布 URL からの検証ではない。ローカル試作品のチェックサムを申請に転用しない。

## 正式版公開後に作るファイル

[公式投稿手順](https://github.com/ocaml/opam-repository/blob/master/CONTRIBUTING.md)
に従い、opam-repository の作業ブランチで以下を実行する。正式版に添付した
独自 tarball を使う。GitHub 自動生成のソースには submodule の実体がない。
この例は Git Bash または Linux 用。事前に添付物の SHA-256 をリリース時の控えと照合する。

```bash
set -euo pipefail
version=0.1.0
dist=ocaml-webui-v$version
url="https://github.com/iwabuchi404/ocaml-webui/releases/download/v$version/$dist.tar.gz"
tmp=$(mktemp -d)
curl -fL "$url" -o "$tmp/$dist.tar.gz"
curl -fL "$url.sha256" -o "$tmp/$dist.tar.gz.sha256"
(cd "$tmp" && sha256sum -c "$dist.tar.gz.sha256")
dest="packages/ocaml-webui/ocaml-webui.$version"
test ! -e "$dest"
mkdir -p "$dest"
tar -xOzf "$tmp/$dist.tar.gz" "$dist/ocaml-webui.opam" > "$dest/opam"
sha256=$(sha256sum "$tmp/$dist.tar.gz" | cut -d ' ' -f 1)
sha512=$(sha512sum "$tmp/$dist.tar.gz" | cut -d ' ' -f 1)
cat >> "$dest/opam" <<EOF

url {
  src: "$url"
  checksum: [ "sha256=$sha256" "sha512=$sha512" ]
}
EOF
opam lint "$dest/opam"
```

- [ ] 正式版で日英ガイドのファイル名と CHANGELOG を更新し、配布前のクリーンビルドを再実施する。
- [ ] 取得した正式版と生成した opam を照合する。既存 pin がない環境で導入、外部アプリの生成とビルドを確認する。
- [ ] PR の差分は `packages/ocaml-webui/ocaml-webui.0.1.0/opam` のみとし、公開承認後に提出する。
- [ ] 公式 CI の失敗を確認し、掲載後に新規 switch で `opam update` と `opam install ocaml-webui` を再確認する。

## PR 本文案

**Title** — New package ocaml-webui.0.1.0

ocaml-webui provides a native WebView binding and generates typed OCaml
handlers and TypeScript command descriptors for desktop applications.

The release asset bundles pinned webview headers. The library builds without
Node.js. Windows uses x86_64 MinGW-w64, Linux uses GTK 3 and WebKitGTK 4.1,
and macOS support is experimental.

We request the existing name because consumers already use the
`ocaml-webui.*` Dune libraries and the `ocaml-webui.command-gen` executable.
Maintainer contact: @iwabuchi404.

This submission was prepared with AI assistance.
