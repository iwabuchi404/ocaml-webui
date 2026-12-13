# Webui_raw 実装状況

> **注意: この記録は 2026-07-20 時点のもの。** async/trace/worker/
> resource/exec 各層と command-gen 導入前のスナップショット。
> 現行の利用ガイドは [getting-started.ja.md](getting-started.ja.md)、
> 索引は [README.ja.md](README.ja.md) を参照。

更新日: 2026-07-20

## 現在地

7段階計画の Step 1〜7 をWindowsで実装した。`Webui_raw` は `owebview` のOCaml
bindingを経由せず、固定した upstream `webview` を直接呼び出す。公開APIはWindows版の
freeze候補であり、cross-platform契約のfreezeはLinux検証後に行う。

| Step | 状況 | 主な成果 |
|---|---|---|
| 1. Repository/依存基盤 | 完了 | direct upstream pin、root build、opam metadata、依存出所 |
| 2. API/state machine | 完了 | typed error、Window/Call state、40 transition test |
| 3. Window lifecycle | 完了 | create/config/run/close/destroy、owner-thread検査 |
| 4. Dispatch queue | 完了 | Window単位queue、single wakeup、root/cancel/例外diagnostics |
| 5. Binding/Call token | 完了 | registry、request copy、one-shot response、close cancel |
| 6. Shutdown stress | 完了 | close、multi-Window/Domain/GC、pending Call、異常系cleanup |
| 7. Spike移行/API freeze | Windows完了 | 3 spike移行、意味論確定、WM_CLOSE/資源安全性gate |

## 実装済みAPI

- `Window.create`, `run`, `request_close`, `destroy`, `with_window`
- `set_title`, `set_size`, `navigate`, `set_html`, `init`, `eval`
- worker Domain/threadから利用できる `Window.dispatch`
- `Binding.create/remove` とcopy済みrequest JSONを持つ `Call.t`
- Domain-safeな `Call.resolve_json/reject_json/cancel`
  - responseの`Queued`はowner-thread queueへの受理でありJS到達保証ではない
  - enqueue失敗は`Enqueue_failed Error.t`、close競合は`Window_closing`
  - cancel成功はresponse送信と区別した`Cancelled`
- lifecycle、root、queue、enqueue/execute/cancel、callback例外、native response失敗を返す
  `Diagnostics.snapshot`
- 明示destroyなしでfinalizeされたWindowの累積値を返す
  `Diagnostics.leaked_windows`
- upstream native errorを例外ではなく `Error.t result` へ変換

native contextはowner thread、lifecycle state、WebView handle、mutex、dispatch
queue、root数とdiagnosticsを所有する。WebViewのdestroyはowner thread上の明示操作だけで
実行し、GC finalizerからnative APIは呼ばない。

## 実ランタイム検証

Windows + OCaml 5.4.1 + MinGW-w64 + WebView2で次を確認した。

- lifecycle probeを5回連続実行: 全回成功
- dispatch probeを10回連続実行: 全回成功
- binding probeを修正後30回連続実行: 全回成功
- 1回のdispatch probeで126件enqueue、101件execute、25件close時cancel
- callback内の意図的な例外を1件捕捉し、C境界を越えないことを確認
- close開始後の新規dispatchを `Invalid_state` で拒否
- run終了後とdestroy後のdispatch root/queueが0
- double destroyとdestroy後の設定操作を検証
- Domainからのresponse、duplicate response、handler例外rejectを検証
- close時に未完了Callをcancelし、binding/pending/dispatch rootが0になることを確認
- fault injectionでnative dispatch enqueue失敗時のCall/root rollbackを確認
- randomized closeを同一process内で100回実行: 全回成功
  - enqueue 344件 = execute 45件 + cancel 299件
  - close後のdispatch 3656件を拒否
- 2つのWindowを別々のUI Domainで同時実行するstressを10サイクル実行: 全回成功
  - 同じ名前のbindingがWindowごとに分離されることを確認
  - 2つのCPU-bound producer Domainから合計800件をdispatchし、全件実行
  - 16〜23 KiBのデータを各closureに保持した状態でallocationとmajor GCを反復
  - run終了時のdispatch queue/pending Callが0、destroy後の全rootが0
- 48件のpending Callをshuffle順でresolve/reject/cancelし、closeと競合させるstressを
  10サイクル実行: 全回成功
  - 合計480 Callのうち30件がclose前にresponse/cancelを受理
  - close側のcancelが先行した447件は `Already_completed`、競合中3件は
    `Window_closing`
  - 全480件の二重完了を `Already_completed` で拒否
  - run終了時・destroy後ともpending Call/dispatch root/queueは0
- abnormal cleanup probeを10 process連続実行: 全30異常ケース成功
  - injected run failureはtyped `Run/Unspecified`を返して`Stopped`へ遷移
  - injected native response failureはCallを`Failed`にし、pending rootを解放
  - injected close dispatch failureはtyped `Request_close/Unspecified`を返し、
    `Running`へ完全rollbackしてpending Callとqueued dispatchを維持
  - close失敗後の再close、destroy、全root/queue 0を確認
- 実native HWNDへ`WM_CLOSE`をpostするprobeで、run return、pending Call cancel、
  destroy後root 0を確認
- `Window.with_window`の正常・例外経路でdestroyを確認
- 意図的なdestroy忘れを別processでfinalizeし、native APIをfinalizerから呼ばず
  `leaked_windows=1`として検出
- Step 7移行後の3スパイクをWebView2実機で再実行し、全て成功
  - threading: callback約3011 ms、Promise約3039 ms、最大frame gap 33.4 ms
  - Domain success: callback 14.6 ms、Promise約3061 ms、最大frame gap 21.8 ms
  - WM_CLOSE: close postからrun returnまで55.7 ms、pending response cancel、root 0

## 実装中に判明した点

### upstream 0.12.0 releaseの初期化停止

公式tag `0.12.0` のWindows実装ではWebView2 environment作成のretryが短く、ローカル
環境で `webview_create` が戻らなかった。upstreamの後続修正 `922a796` はretryを
60回、200 ms間隔へ変更している。現在はその修正を含むcommit
`cbbdee44afff22867de9fd88a9fc8350d9bdd399`を直接pinした。

APIが返すversion文字列は引き続き `0.12.0` であるため、再現性はversion文字列ではなく
commit hashで管理する。

### Windowsのbackground close

upstream API commentは `webview_terminate` をbackground threadから安全としているが、
Win32 backendは呼出threadに作用する `PostQuitMessage(0)` を使う。そのため
`Webui_raw.request_close` はworkerから直接terminateせず、`webview_dispatch`でUI
threadへ移してからterminateする。

### dispatchのaccept/schedule/destroy競合

queueへのaccept後、native wakeupをscheduleする前にclose/destroyが進むとstale handleを
使う余地がある。Windowsの `webview_dispatch` は短い非同期scheduleなので、queue mutex
内でacceptとscheduleを直列化し、OCaml callback実行時にはmutexを保持しない構成にした。

### binding変更時のnested event loop

binding handlerの実行中に同じbindingを直接removeすると、upstreamのcallback処理内で
停止した。さらにhandler return後へremoveをdispatchしただけでも、upstreamの
`webview_unbind`がWebView2 startup scriptを置換するためにnested Windows event loopを
pumpし、その間に別binding callbackが入るとdeadlockした。

`Webui_raw` はbind/unbindのupstream call中だけcontext mutexとOCaml runtimeを解放し、
nested callbackが両方を取得できるようにした。同時binding mutationは拒否する。また
active callback中、およびそのbindingにpending Callがある間のremoveを `Invalid_state`
で拒否する。Callをresponse/cancelした後に `Window.dispatch` したremoveは成功する。この
順序と、誤った順序の拒否をbinding probeで検証した。

### 異常終了の収束規則

Step 6ではnative異常を決定的に再現するone-shot fault injectionを`For_testing`へ追加した。

- `webview_run`がエラーを返しても、queueとpending Callをcancelして`Stopped`へ収束する。
- `webview_return`失敗時はCallを`Failed`へ移し、native pending registryから除去する。
- close scheduling失敗時はWindowを`Running`へ戻し、pending Callとqueued dispatchの
  所有権・diagnosticsもclose開始前へ完全rollbackする。成功時だけcancelする。
- close scheduling faultはone-shotであり、その後の`request_close`で終了を再試行できる。

### Step 7のfreeze候補で確定した意味論

- native closeの再現はnative handleを公開せず、
  `For_testing.Native_window.request_close`だけで行う。Windowsでは実際の`WM_CLOSE`を
  postし、LinuxではUI thread上の`gtk_window_close`へ対応させる。
- response APIはdelivery保証を名乗らず、`Queued`とresponse失敗diagnosticsを分ける。
- handler例外のfallback rejectは`{"code":"binding_callback_raised"}`に固定する。
- 明示destroyが基本契約で、`Window.with_window`を推奨経路とする。finalizerは検出だけで
  native destroyを行わない。
- native close hookとthread identityは不安定な`For_testing`に隔離し、application向け
  cross-platform公開契約へ含めない。

### ストレステストの同期修正

Step 7回帰中、close側がproducer/dispatcherの開始より先に進むと、ライブラリの不変条件
ではなく「最低1件はclose前に処理する」というtest前提だけが破れる競合を確認した。
`window_close_stress`はdispatcherが`Running`を観測してからcloseを開始し、
`pending_call_stress`は初回completion後にcloseを競合させる。修正後は標準20 close反復、
multi-Window 10 cycle、pending Call 10 cycle/480 Callが完走した。100 close反復は約4分を
超えるため通常回帰から長時間soak枠へ移す。

## 次の実装

1. 手書きbridge baselineと将来のATD版で比較する定型コード量・変更箇所を記録する。
2. ATD schemaで同じ `text.analyze` Commandを表現し、OCaml/TypeScript生成物を比較する。
3. Linux/macOS実機が用意できた時点でraw runtime gateを再開する。
4. CIにWindows compile/testとLinux compile/state-machine/bridge contract gateを追加する。

## 追記: Linux portability着手（2026-07-19）

WSL2 Ubuntu 24.04.2 LTSとWSLg（X11/Wayland）の存在、repositoryを`/mnt/d`から参照
できること、GTK 3 / WebKitGTK 4.1 development packageがaptで提供されることを確認した。

### Windows上で実装・検証済み

- DuneのC++/link flagを`lib/raw/discover.ml`でhost別に生成
- Windowsは従来のWebView2/Win32 flags、Linuxは`pkg-config`の
  `gtk+-3.0 webkit2gtk-4.1`と`dl`を選択
- owner thread identityを`DWORD`から`std::thread::id`へ変更
- test-only native closeを`For_testing.Native_window.request_close`へ一般化
  - Windows: 実`PostMessageW(WM_CLOSE)`
  - Linux: UI threadへdispatchした`gtk_window_close`
- thread identityをplatform-neutralな`For_testing.current_thread_id`へ移動
- 変更後のWindows `dune build @all`、state machine、lifecycle、dispatch、binding、
  native close、abnormal cleanup probeは成功

### 現在のブロッカー

Ubuntuにはまだopam/C++/GTK/WebKitGTKを導入していない。導入前の確認中にWSL VMが
単純な`id`にも応答しない状態となり、通常の`wsl --shutdown` / `--terminate Ubuntu`も
timeoutした。管理者権限なしでは`WslService`を再起動できないため、Linux compile/runtime
gateはWSLサービス再起動後に再開する。source変更は未コミットのまま保持する。

## 追記: WSL2/WSLg Linux gate完了（2026-07-20）

PC再起動後にWSL2が復旧した。Ubuntu 24.04、OCaml 5.4.1、Dune 3.24.0、
GTK 3.24.41、WebKitGTK 2.52.3を用い、repositoryをWSL ext4上へ同期して検証した。
直前の「WSL復旧待ち」ブロッカーは解消済みである。

### 検証結果

- `dune build @all` 成功
- state machine: Window 20 + Call 20 transition成功
- lifecycle、dispatch、binding、native close、abnormal cleanup、resource safety成功
- pending Call stress: 10 cycle / 480 Call成功
  - `sent=95`, `already=385`, duplicate完了480件をすべて拒否
- window close stress: 20 iteration成功
  - `enqueued=240`, `executed=163`, `cancelled=77`, close後reject 560
- Linux guard: 同時2つ目のWindowとworker Domainからのcreateを
  `Create/Invalid_state`で拒否し、destroy後の順次再createに成功
- 3つのPhase 1 spike成功
  - threading: 約3秒のblocking callbackとUI dispatch遅延を観測
  - Domain dispatch: success/failureの両responseをUI threadへ戻し、重複完了を抑止
  - native close: 実`gtk_window_close`後にrun return、pending response cancel、
    Domain join、destroy後root 0を確認

WSLgは各GUI processでEGL/Zinkのdriver fallback warningを出すが、exit statusと
検証不変条件には影響しなかった。GTK critical warningとは分けて扱う。

### Linuxで判明した制約と修正

GTK/WebKitGTKをWindowsと同じ「Windowごとに別UI Domain」で同時初期化すると、
`webview_create`中のWebKitGTK `g_object_new`からabort/segmentation faultとなった。
このため現段階のLinux契約を次に限定した。

- `Window.create`はprocess initial threadだけで許可する
- 同時にliveなWindowは1つだけ許可する
- 違反はnative toolkitへ入る前にtyped `Create/Invalid_state`として返す
- 明示destroy成功後は次のWindowを順次createできる
- destroy忘れは従来どおりnative APIをfinalizerから呼ばず、leakとして検出するため、
  そのprocessでは新しいLinux Windowも作らせない

またupstream GTK backendはconstructorでdefault-size処理をidle callbackへ積む。
`run`前のCreated状態でdestroyすると、WebKit widget解放後にcallbackが動いてGTK critical
warningになっていた。create直後、bindingを登録する前にpending GLib main-context eventを
消化することで、callbackを有効なWindow上で完了させた。resource safetyと順次Window
guardの再実行でGTK critical warningが消えたことを確認した。

### Windows再回帰

Linux制約とtest capability追加後、Windowsで`dune build @all`、state machine、
lifecycle、dispatch、binding、native close、abnormal cleanup、resource safety、
multi-Window 3 cycle / 6 Window / 240 dispatchを再実行し、すべて成功した。

### 残課題（2026-12-13の追記で解消）

- WSLgではないUbuntu実機またはVMで、同一gateとGUI native closeを再検証する
- Linux single-live-Windowを初期公開制約としてfreezeするか判断する
- WSLgのEGL warningをCI失敗条件に含めず、GTK criticalを失敗条件にするログ基準を整備する

## 追記: Phase 2 手書きbridge baseline完了（2026-07-20）

実機待ちと独立して進められるロードマップ手順2として、意図的に手書きの
`Webui_bridge_baseline`と `text.analyze` mini-appを実装した。これは完成版APIではなく、
次段のATD生成版が削減すべき定型実装を測る比較対象である。

### 実装範囲

- native bindingを `__ocaml_webui_invoke` 1本へ集約
- Protocol v1 envelopeをYojsonで手動decode/encode
- `requestId`、`traceId`、Command名をsuccess/errorへ伝播
- structured error: code、message、retryable、category、optional details
- `Responder`でraw `Call.t`を隠し、success/error envelopeを統一
- unknown Command、validation error、handler例外のsanitized `internal_error`
- 手書きJavaScript client `globalThis.ocamlWebui.invoke`
- async handlerは標準Domainを直接spawnし、applicationが明示join
- Window close時のpending Call cancelとlate response拒否はraw層へ委譲

### contract/E2E結果

- pure protocol test成功
  - valid request、malformed JSON、protocol mismatch、必須field欠落
  - success/errorのrequest ID・trace ID伝播
- Windows/WebView2とWSL2/WSLgの両方で自動E2E成功
  - `text.analyze` success
  - validation error
  - unknown Command
  - handler例外をnative logへ残しWebViewへはsanitized error
  - duplicate responseを `Already_completed`で拒否
  - pending中close後のlate responseを `Already_completed`で拒否
  - destroy後pending Call / binding root / dispatch root 0
- Linuxでは2つの検証Windowを順次create/destroyし、single-live-Window契約を維持

### 現在地

ロードマップ手順2は実装・両環境検証まで完了した。次はこの手書き版の変更箇所と
boilerplateを基準値として記録し、ロードマップ手順3のATD（atdgen + atdts）で同じ
CommandをSSOT化する。Eio/Lwt、Capability、Worker、full Traceは引き続き対象外とする。

## 追記: 非WSL Ubuntu VM gate完了とLinux初期公開制約（2026-12-13）

WSLgではないUbuntu 22.04.5 LTS VM（kernel `6.8.0-1060-aws`、`DISPLAY=:0`、
Wayland sessionなし、WSL kernel署名なし）で、raw runtime gateを
`tool/run-linux-raw-gate.sh`として再実行した。環境はOCaml 5.4.1、Dune 3.25.0、
GTK 3.24.33、WebKitGTK 2.50.4。通常のX displayに加え、CI相当の`xvfb-run -a`でも
同じgateが成功した。

### 非WSL VMでの検証結果

- `dune build @all`、headless test、state machine成功
- lifecycle、dispatch、binding、native close、abnormal cleanup、resource safety成功
- window close stress: 20 iteration成功
  - `enqueued=254`, `executed=251`, `cancelled=3`, close後reject 546
- pending Call stress: 10 cycle / 480 Call成功
  - `sent=97`, `already=383`, duplicate完了480件をすべて拒否
- Linux guard: 同時2つ目のWindowとworker Domainからのcreateを
  `Create/Invalid_state`で拒否し、destroy後の順次再createに成功
- 3つのPhase 1 spike成功
  - threadingとDomain dispatchは`browser.metrics`完了markerを確認
  - native closeは`probe.passed`、pending response cancel、destroy後root 0を確認

この非WSL VMではWSLg固有のEGL/Zink fallback warningは出なかった。minimal GUI
sessionのAT-SPI bus不在による`dbind-WARNING`は出るが、criticalではなくexit status・
検証不変条件へ影響しなかった。GTK critical、fatal、segfault、uncaught JavaScript
errorは出なかった。

### Linux single-live-Windowのfreeze判断

Linuxの`Window.create`制約を初期公開制約としてfreezeする。

- `Window.create`はprocess initial threadだけで許可する
- 同時にliveなWindowは1つだけ許可する
- 違反はnative toolkitへ入る前にtyped `Create/Invalid_state`として返す
- 明示destroy成功後は次のWindowを順次createできる

判断理由は、GTK/WebKitGTKをWindowsと同じ複数UI Domain構成で初期化するとnative
abort/segmentation faultになり得ることが既に確認されており、guard付きの順次Window
modelはWSLgと非WSL Ubuntu VMで検証できたためである。Windowsでは従来どおり複数Window
回帰を維持する。将来upstream
backendまたはこのruntimeの所有者構成で安全な複数Windowが確認できた場合は、公開契約の
拡張として別途versioningする。初期公開契約をmulti-windowへ拡大しない限り、利用者は
Linuxでも順次create/destroyへ依存できる。

### GUIログ判定基準

`tool/check-linux-gui-log.sh`と`tool/run-linux-raw-gate.sh`で判定基準を固定した。

失敗扱い:

- probe/probe scriptのnon-zero exitまたはtimeout
- GTK/GLib/WebKit系を含む`-CRITICAL`、`CRITICAL **`
- `FATAL`、segmentation fault、uncaught JavaScript error
- 自動probeの完了marker欠落（`browser.metrics` / `probe.passed`）

失敗扱いにしない既知warning:

- WSLg固有のEGL/Zink fallback warning
- AT-SPI bus不在の`dbind-WARNING`など、criticalを伴わない環境warning

GitHub ActionsのLinux jobでも`xvfb-run -a tool/run-linux-raw-gate.sh`を実行し、
失敗時は`linux-raw-gate-logs/`をartifactとして保存する。これによりWSLg固有warningを
CI失敗条件に含めず、GTK criticalと自動probe中断をCIで検出できる。

## 追記: macOS Cocoa/WebKit gate完了（2026-12-13）

macOS 26.6.2 arm64（Darwin 25.6.0、Apple clang 21.0.0、OCaml 5.4.1、Dune 3.25.0、
Python 3.9.6）の対話GUI sessionで、Cocoa/WebKit backendを有効化し、
`tool/run-macos-raw-gate.sh`の全工程が成功した。

### macOSで必要だった修正

- `lib/raw/discover.ml`がDarwinを拒否していたため、Cocoa/WebKit向けのlink flagを追加
  - `-lc++`, `-lobjc`, `-framework WebKit`, `-framework Cocoa`
  - pkg-configと外部WebView runtimeは不要
- Cocoa/WebKitもprocess main threadとprocess-global app event loopを使うため、
  Linuxと同じsingle-live-Window guardを適用
  - `Window.create`はprocess initial threadのみ
  - live Windowは同時1つだけ
  - 違反はnative toolkitへ入る前に`Create/Invalid_state`
  - 明示destroy後の順次createは許可
- test-only native close hookにmacOS経路を追加
  - Windows: `WM_CLOSE`
  - Linux: `gtk_window_close`
  - macOS: UI threadへdispatchした`NSWindow close`

### macOS gateの検証範囲

- `dune build @all`、headless test、TypeScript check、state machine成功
- lifecycle、dispatch、binding、native close、abnormal cleanup、resource safety成功
- window close stress: 20 iteration成功
- pending Call stress: 10 cycle / 480 Call成功
- single-window guard: 同時2つ目とworker Domainからのcreateを拒否し、
  明示destroy後の順次createに成功
- bridge install、手書きbridge、ATD bridge、async Command probe成功
- 3つのPhase 1 spike成功
- `examples/typed-hello`のautoclose smoke成功

`tool/check-macos-gui-log.sh`はcritical、fatal、segmentation fault、uncaught
JavaScript error、uncaught Cocoa exception、assertion failure、`EXC_BAD_ACCESS`を
失敗扱いにする。今回のgateではこれらのcritical markerは出なかった。macOS gateは
WindowServerへ接続する必要があるため、headless CIではなく対話GUI login sessionで
実行する。
