#!/usr/bin/env bash
# Run the Linux raw runtime gate and classify native backend log output.
# The gate intentionally continues after a failing step so all evidence is kept.

set -u

cd "$(dirname "$0")/.." || exit 2

log_root="${1:-_build/linux-raw-gate-logs}"
timestamp=$(date +%Y%m%d-%H%M%S)
log_dir="$log_root/$timestamp"
mkdir -p "$log_dir"

opam_cmd=(opam exec)
if [ -n "${OPAM_SWITCH:-}" ]; then
  opam_cmd+=(--switch="$OPAM_SWITCH")
fi
opam_cmd+=(--)

probe_timeout=(timeout --kill-after=5s 90s)
stress_timeout=(timeout --kill-after=5s 180s)

{
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    echo "os=${PRETTY_NAME:-unknown}"
  fi
  echo "kernel=$(uname -srmo)"
  echo "display=${DISPLAY:-}"
  echo "wayland_display=${WAYLAND_DISPLAY:-}"
  echo "xdg_session_type=${XDG_SESSION_TYPE:-}"
  echo "wsl_kernel_release=$(uname -r | grep -i microsoft || true)"
  echo "ocaml=$("${opam_cmd[@]}" ocamlc -version 2>&1)"
  echo "dune=$("${opam_cmd[@]}" dune --version 2>&1)"
  echo "gtk=$(pkg-config --modversion gtk+-3.0 2>&1)"
  echo "webkitgtk=$(pkg-config --modversion webkit2gtk-4.1 2>&1)"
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

  if tool/check-linux-gui-log.sh "$log" >"$log.check" 2>&1; then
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
run_step phase1-threading "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-threading/main.exe -- --auto
require_marker phase1-threading '"event":"browser.metrics"'
run_step phase1-domain-dispatch "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-domain-dispatch/main.exe -- --auto
require_marker phase1-domain-dispatch '"event":"browser.metrics"'
run_step phase1-native-close "${probe_timeout[@]}" "${opam_cmd[@]}" dune exec spikes/phase1-window-close/main.exe
require_marker phase1-native-close '"event":"probe.passed"'

{
  echo "linux raw gate log directory: $log_dir"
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
