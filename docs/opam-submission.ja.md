# typed-webview 0.1.1 の opam 掲載準備

2026-12-15 に `ocaml-webui 0.1.0` 向けに作成。[PR #31487](https://github.com/ocaml/opam-repository/pull/31487)
のレビューで命名規定第7項に沿った改名が求められ、**TypedWebView** への
改名を決定した（[改名手順書](rename-plan.ja.md)）。以下は新名
`typed-webview`・新版 `0.1.1` を前提に読み替え済み。正式版の公開、
PR 更新、採用は未実施。

## 申請前の判断

- [公式ポリシー §5–7、§14](https://github.com/ocaml/opam-repository/blob/master/governance/policies/README.md)
  では、新規名の `ocaml-` 接頭辞を避けることを推奨している。例外は個別判断。
  `ocaml-webui` の維持を相談したが、レビューで `webui` の曖昧さと
  `ocaml-` 接頭辞の両方が指摘され、`typed-webview` に改名した。
  `typed-webview` は調査時に公式の packages 配下に同名ディレクトリがない。
- GitHub のタグは `v0.1.1`、opam のバージョンは `0.1.1`。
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
  [PR #31487](https://github.com/ocaml/opam-repository/pull/31487) では Linux の依存を
  `conf-pkg-config` と `conf-gtk3-webkit` 経由に変更した。公開済みの 0.1.0
  アーカイブ内には変更前の depexts が残る。申請ファイルを再生成する場合はこの差分を維持する。Ubuntu 以外、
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
| Windows x86_64、OCaml 5.4.1 | 試作 tarball から `dune build -p typed-webview @install @runtest` と別 prefix へのインストールに成功 |
| Ubuntu WSL2、OCaml 5.5.0 | 従来の生成器で `Ptype_external` による警告8のエラーを再現。修正後に開発ビルド、`opam install . --with-test`、`dune runtest --force`、client 出力が成功 |
| 配布内容 | 参考用ツリーなし、tool のシェルスクリプトは LF。両 OS で `share/typed-webview/` にライセンス2件と依存関係文書あり |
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
version=0.1.1
dist=typed-webview-v$version
url="https://github.com/iwabuchi404/typed-webview/releases/download/v$version/$dist.tar.gz"
tmp=$(mktemp -d)
curl -fL "$url" -o "$tmp/$dist.tar.gz"
curl -fL "$url.sha256" -o "$tmp/$dist.tar.gz.sha256"
(cd "$tmp" && sha256sum -c "$dist.tar.gz.sha256")
dest="packages/typed-webview/typed-webview.$version"
test ! -e "$dest"
mkdir -p "$dest"
tar -xOzf "$tmp/$dist.tar.gz" "$dist/typed-webview.opam" > "$dest/opam"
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
- [ ] PR の差分は `packages/typed-webview/typed-webview.0.1.1/opam` のみとする。本文はメンテナー本人が最終確認・編集し、本人が提出する。
- [ ] 公式 CI の失敗を確認し、掲載後に新規 switch で `opam update` と `opam install typed-webview` を再確認する。

## PR 本文案

**Title** — New package typed-webview.0.1.1

[英語の本文案を編集する](opam-pr-draft.md)

PR #31487 のレビューに従い、旧名 `ocaml-webui` から命名規定第7項に
沿う `typed-webview` へ改名して再提出する。`webui` では
[webui-dev/webui](https://github.com/webui-dev/webui) のバインディングと
混同され得る。実際の依存先は [webview/webview](https://github.com/webview/webview)。
