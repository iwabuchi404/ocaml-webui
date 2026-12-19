# Getting started — consuming typed-webview as a library

This walks through the intended path for a new app: an OCaml declaration
file (`commands.ml`) → generated `.atd` schema + codecs + OCaml
registration + generated TypeScript client. It mirrors
`examples/typed-hello`, which you can read alongside this.

> Prototype status: `commands.ml` declarations are the recommended
> input for new apps (implemented as a Phase 2 proof-of-concept). The
> JSON manifest (`--manifest commands.json`, see
> [commands-manifest.md](commands-manifest.md)) remains as the
> underlying intermediate form. Both may change before the API is frozen.

## 1. Install

```bash
git clone --recurse-submodules https://github.com/iwabuchi404/typed-webview.git
cd typed-webview
opam switch create . 5.4.1
opam pin add typed-webview .
opam install typed-webview
```

The plain `git+https` pin does not fetch the `vendor/webview` submodule —
use the local-path pin above.

Or install from a release archive (no git checkout needed; verified on
Windows + Linux with OCaml 5.4.1). The tarball extracts to a directory
with the same name as the archive minus `.tar.gz` — substitute the
archive you downloaded:

```bash
dist=typed-webview-v0.1.1   # archive file name without .tar.gz
tar -xzf "$dist.tar.gz" && cd "$dist"
opam switch create . 5.4.1   # fresh switch, or reuse an existing one
opam install .               # native prerequisites apply; no Node.js needed
```

`opam exec -- typed-webview.command-gen` then works anywhere in the
switch. Node.js (esbuild + typescript) is needed only by the app-side
dune rules that bundle the generated TypeScript — not by the library
install itself.

For the consumer build, run `opam install atdml atdts` in the same switch.
The example generates OCaml `app_ping` and TS `appPing` from `app.ping`.

## 2. Layout

```
myapp/
  schema/
    dune               # copy generated .atd, atdml + atdts rules, schema library
  bin/
    dune               # command-gen + emit-client + esbuild + embed rules
    commands.ml        # Command + payload-type declarations (SSOT, parsed not compiled)
    main.ml            # window + handlers record (the only code you write)
    gen_bundle_embed.ml
  web/
    package.json       # esbuild + typescript
    esbuild-wrapper.mjs
    main.ts            # imports generated client + descriptors
```

## 3. Declarations (`bin/commands.ml`)

Type declarations use a restricted OCaml syntax (records, plain variants,
aliases, `int`/`float`/`string`/`bool`, `list`, `option`, named type
references); `let x = command ...` applications declare Commands. The
file is parsed by `command-gen` — it is *not* compiled by your app.

```ocaml
[@@@schema_module "Myapp_schema.Myapp"]
[@@@ts_module "./myapp.js"]

type ping_request = { message : string }
type ping_response = { echoed : string ; length : int }
type ping_error = {
  code : string;
  message : string;
  retryable : bool;
  category : string;
}

let ping = command "app.ping" ~mode:"sync"
  ~input:ping_request ~output:ping_response ~error:ping_error
```

- `~input`/`~output`/`~error` take **type identifiers**, not strings.
- Wire names are derived automatically: record fields `snake_case` →
  `camelCase`, variant constructors `CamelCase` → `snake_case`. Override
  per field/constructor with `[@json "wireName"]`.
- File-level `[@@@schema_module]`/`[@@@ts_module]` set defaults;
  `~schema_module`/`~ts_module` override per command.
- `~kind:"raw_json"` (with `~ts_output_type`/`~ts_type_decls`) declares a
  schema-free passthrough Command.
- Unsupported syntax (function types, polymorphic variants, GADTs,
  undeclared references, side-effecting expressions…) is rejected with
  `file:line:col: error: reason`.

The generated `.atd` feeds `atdml`/`atdts` as usual — `atdml` produces
`ping_request_of_yojson` / `yojson_of_ping_response` /
`yojson_of_ping_error`; `atdts` produces the TypeScript counterparts.
Field names are OCaml `snake_case` on both language sides; wire JSON is
whatever `<json name="...">` says.

## 4. Dune rules

```lisp
;; bin/dune — generate .atd + registration + descriptors in one pass
(rule
 (targets myapp.atd commands_gen.ml commands_gen.ts)
 (deps commands.ml)
 (action
  (run typed-webview.command-gen --decl commands.ml --atd myapp.atd
   --ocaml commands_gen.ml --ts commands_gen.ts)))

;; canonical runtime client (do not edit the emitted file)
(rule (targets client.ts)
  (action (run typed-webview.command-gen --emit-client client.ts)))

;; TS codec from the schema library
(rule (targets myapp.ts)
  (deps ../schema/myapp.ts)
  (action (copy ../schema/myapp.ts myapp.ts)))

(executable
 (name main)
 (modules main commands_gen)
 (libraries myapp_schema typed-webview.raw typed-webview.bridge-atd typed-webview.trace))
```

```lisp
;; schema/dune — atdml/atdts write next to their input, so copy the
;; generated .atd into this directory first
(rule (targets myapp.atd)
  (deps ../bin/myapp.atd)
  (action (copy ../bin/myapp.atd myapp.atd)))

(rule (targets myapp.ml myapp.mli)
  (deps myapp.atd)
  (action (run atdml myapp.atd)))

(rule (target myapp.ts)
  (deps myapp.atd)
  (action (run atdts %{deps})))

(library (name myapp_schema) (libraries yojson) (modules myapp))
```

Run `opam exec -- dune build bin/main.exe bin/client.ts bin/myapp.ts bin/commands_gen.ts`.
The files appear in `_build/default/bin/`. For bundling, copy the UI source
next to them with a Dune rule as in [typed-hello](../examples/typed-hello/bin/dune).

## 5. Handlers (`bin/main.ml`)

`commands_gen.ml` exposes a `handlers` record — every declared Command is
a required field, so omitting one is a compile error. Write each handler
and install:

```ocaml
module Bridge = Webui_bridge_atd
module Schema = Myapp_schema.Myapp

let ping_handler _context (request : Schema.ping_request) responder =
  ignore
    (Bridge.responder_resolve responder
       { Schema.echoed = request.message;
         length = String.length request.message })

let trace_sink, _ = Webui_trace.ring_buffer ~capacity:256

let () =
  let window =
    match Webui_raw.Window.create { debug = false } with
    | Ok w -> w | Error e -> failwith (Webui_raw.Error.to_string e)
  in
  (match Bridge.install ~trace:trace_sink window
           ~commands:(Commands_gen.commands { Commands_gen.app_ping = ping_handler })
   with Ok _ -> () | Error _ -> assert false);
  (* set_html with the esbuild bundle, then Window.run / destroy *)
  ()
```

- sync (`~mode:"sync"`) handler: `context -> input -> responder -> unit`
- async (`~mode:"async"`) handler: `context -> input -> responder ->
  cancellation_token -> unit` — runs on a worker domain; poll the token
  at checkpoints. Returning with an outstanding response triggers
  `handler_returned_without_response`. JS cancellation uses `cancelled` and the watchdog uses `timeout`.

## 6. TypeScript (`web/main.ts`)

```ts
import { invokeCommand, cancelCommand,
         ProtocolError, ApplicationError } from "./client.js";
import { appPing } from "./commands_gen.js";

const result = await invokeCommand(appPing, { message: "hi" });
// typed result: PingResponse
// typed error:  catch ApplicationError -> e.typedError: PingError
// protocol:     catch ProtocolError -> e.code / e.category / e.retryable
```

`cancelCommand(requestId, traceId)` sends the v1 cancel envelope for an
in-flight async request. `invokeCommand` returns only `Promise<O>`, so
to cancel you must generate and keep the ids yourself via
`InvokeOptions`:

```ts
// examples/typed-hello (separate async example)
import { invokeCommand, cancelCommand } from "./client.js";
import { workCount } from "./commands_gen.js";
const opts = { requestId: "request-1", traceId: "trace-1" };
const p = invokeCommand(workCount, { target: 100, delay_ms: 50 }, opts);
cancelCommand(opts.requestId, opts.traceId); // e.g. on a Cancel button
await p; // rejects with ProtocolError [cancelled]
```

`traceId`/`requestId` appear unchanged in the unified trace on the
OCaml side — that's the point of the runtime.

Two details verified against a real external app:

- **TS codec field names keep the OCaml spelling** (`observed_trace_id`,
  not `observedTraceId`). The `<json name>` annotation controls only the
  wire format; read/write functions map between them.
- If several error types share the same record shape (e.g. two
  `{ code; message; retryable; category }` types), annotate the record
  literal in the handler (`(... ) : Schema.ping_error`) — OCaml cannot
  pick the intended type by itself. Using a variant for `code`, like the
  typed-hello example, avoids this entirely.

## 7. What is still manual / known limits

- `commands.ml` is parsed only — it is not typechecked by the OCaml
  compiler, and there is no editor/Merlin support for the `command`
  form (pending:
  [command-decl-compile-consideration.ja.md](command-decl-compile-consideration.ja.md)).
- No JS→OCaml event push yet — Commands only.
- The unified trace records OCaml-side events only: `traceId`/`requestId`
  are minted on the JS side and passed through, but JS-side events are
  not recorded.
- Linux backend initial public contract: one live Window at a time, create on the initial thread.
- macOS arm64 is **Experimental** in v0.1.0 — launch/response/close verified
  in-repo only; archive install and external-app runs are unverified, and
  WebView reference retention after a native close is uninvestigated.
  Windows x86_64 and Ubuntu are the verified platforms.
- `commands_gen.ts` imports `./client.js` — keep the emitted client named
  `client.ts` in the same output directory.
- Generated `commands_gen.ml` module name is `Commands_gen`; make sure it
  is in your executable's `modules`.
