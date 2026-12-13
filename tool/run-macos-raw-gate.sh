#!/usr/bin/env bash
# Run the macOS raw runtime gate in an interactive GUI session and classify
# native backend log output. The gate intentionally continues after a failing
# step so all evidence is kept.

set -u

cd "$(dirname "$0")/.." || exit 2

log_root="${1:-macos-raw-gate-logs}"
timestamp=$(date +%Y%m%d-%H%M%S)
log_dir="$log_root/$timestamp"
mkdir -p "$log_dir"

opam_cmd=(opam exec)
if [ -n "${OPAM_SWITCH:-}" ]; then
  opam_cmd+=(--switch="$OPAM_SWITCH")
fi
opam_cmd+=(--)

with_timeout() {
  local seconds="$1"
  shift
  python3 - "$seconds" "$@" <<'PY'
import os
import signal
import subprocess
import sys

seconds = float(sys.argv[1])
command = sys.argv[2:]
process = subprocess.Popen(command, start_new_session=True)
try:
    sys.exit(process.wait(timeout=seconds))
except subprocess.TimeoutExpired:
    print(f"timeout after {seconds:g}s: {' '.join(command)}", file=sys.stderr)
    os.killpg(process.pid, signal.SIGTERM)
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)
        process.wait()
    sys.exit(124)
PY
}

probe_timeout=(with_timeout 90)
stress_timeout=(with_timeout 180)

{
  echo "macos=$(sw_vers -productVersion 2>&1)"
  echo "kernel=$(uname -srm)"
  echo "arch=$(uname -m)"
  echo "xcode_select=$(xcode-select -p 2>&1)"
  echo "clangxx=$(clang++ --version 2>&1 | head -1)"
  echo "python3=$(python3 --version 2>&1)"
  echo "ocaml=$("${opam_cmd[@]}" ocamlc -version 2>&1)"
  echo "dune=$("${opam_cmd[@]}" dune --version 2>&1)"
} >"$log_dir/environment.log"

failed=0

run_step() {
  local name="$1"
  shift
  local log="$log_dir/$name.log"
  local rc

  echo "==> $name: $*"
  if "$@" >"$log" 2>&1; then
    rc=0
    echo "PASS $name (exit 0)"
  else
    rc=$?
    echo "FAIL $name (exit $rc)"
    failed=1
  fi

  if tool/check-macos-gui-log.sh "$log" >"$log.check" 2>&1; then
    echo "PASS $name log-check"
  else
    echo "FAIL $name log-check"
    sed 's/^/  /' "$log.check"
    failed=1
  fi
}

require_marker() {
  local name="$1"
  local marker="$2"

  if grep -Fq -- "$marker" "$log_dir/$name.log"; then
    echo "PASS $name completion-marker"
  else
    echo "FAIL $name completion-marker: missing $marker"
    failed=1
  fi
}

run_step build "${opam_cmd[@]}" dune build @all
run_step headless-tests "${opam_cmd[@]}" dune runtest
run_step typescript-checks "${opam_cmd[@]}" dune build @phase3_ts_check @phase3_ts_test @typed_hello_ts_check
run_step state-machine "${opam_cmd[@]}" dune exec test/raw/state_machine_test.exe
run_step lifecycle-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/lifecycle_probe.exe
run_step dispatch-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/dispatch_probe.exe
run_step binding-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/binding_probe.exe
run_step native-close-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/native_close_probe.exe
run_step abnormal-cleanup-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/abnormal_cleanup_probe.exe
run_step resource-safety-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/resource_safety_probe.exe
run_step window-close-stress "${stress_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/window_close_stress.exe -- --iterations 20
run_step pending-call-stress "${stress_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/pending_call_stress.exe -- --cycles 10 --calls 48
run_step multi-window-guard "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/raw/multi_window_stress.exe
run_step bridge-install-probe "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec test/bridge_atd/install_probe.exe
run_step phase1-threading "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-threading/main.exe -- --auto
require_marker phase1-threading '"event":"browser.metrics"'
run_step phase1-domain-dispatch "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-domain-dispatch/main.exe -- --auto
require_marker phase1-domain-dispatch '"event":"browser.metrics"'
run_step phase1-native-close "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-window-close/main.exe
require_marker phase1-native-close '"event":"probe.passed"'
run_step phase2-bridge "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase2-handwritten-bridge/main.exe
require_marker phase2-bridge 'handwritten_bridge: passed'
run_step phase3-atd-bridge "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase3-atd-command/main.exe
require_marker phase3-atd-bridge 'atd_bridge: passed'
run_step async-command "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/async-command/main.exe
require_marker async-command 'async_bridge: passed'
run_step typed-hello-smoke "${probe_timeout[@]}" env OCAML_WEBUI_EXAMPLE_AUTOCLOSE_MS=1500 "${opam_cmd[@]}" dune exec examples/typed-hello/bin/main.exe

{
  echo "macOS raw gate log directory: $log_dir"
  echo "environment:"
  sed 's/^/  /' "$log_dir/environment.log"
  if [ "$failed" -eq 0 ]; then
    echo "result=pass"
  else
    echo "result=fail"
  fi
} | tee "$log_dir/summary.txt"

if [ "$failed" -eq 0 ]; then
  exit 0
fi
exit 1
