#!/usr/bin/env bash
set -euo pipefail
output="$PWD/wayland-cpu-results"
binary="$PWD/Devkit/desktop/dist/LoomDesktop/LoomDesktop"
mkdir -p "$output"
test -x "$binary"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET
export LIBGL_ALWAYS_SOFTWARE=1 XDG_RUNTIME_DIR
XDG_RUNTIME_DIR=$(mktemp -d)
pid=
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  rm -rf "$XDG_RUNTIME_DIR"
}
trap cleanup EXIT
printf 'xwayland disable\noutput HEADLESS-1 resolution 1440x1440\nfont monospace 8\n' > "$XDG_RUNTIME_DIR/sway.conf"
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman sway -c "$XDG_RUNTIME_DIR/sway.conf" > "$output/sway.log" 2>&1 &
pid=$!
for _ in {1..100}; do
  for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
    if [[ -S "$socket" ]]; then export WAYLAND_DISPLAY="${socket##*/}"; break 2; fi
  done
  kill -0 "$pid" || break
  sleep 0.1
done
if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then cat "$output/sway.log" >&2; exit 1; fi
cd "$(dirname "$binary")"
for scenario in push-while-streaming sticker-grid-fling; do
  run=0
  for renderer in wgpu cpu cpu wgpu; do
    run=$((run + 1))
    prefix="$output/$scenario-$run-$renderer"
    GPUI_RENDERER="$renderer" /usr/bin/time -f 'rss_kib=%M user_s=%U sys_s=%S elapsed_s=%e' -o "$prefix.time" \
      timeout 160 "$binary" --bench "$scenario" --frames 240 --json "$prefix.json" > "$prefix.log" 2>&1
    test -s "$prefix.json"
    printf '%s: ' "$(basename "$prefix")"
    cat "$prefix.time"
  done
done
