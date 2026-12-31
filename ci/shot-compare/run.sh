#!/bin/bash
set -u
here="$PWD/ci/shot-compare"
app="$PWD/../app"
out="$RUNNER_TEMP/shot"
mkdir -p "$out/swift/shot" "$out/rust/shot" "$out/swift/bench" "$out/rust/bench" "$out/log" "$out/prof-root"
tar xzf "$here/profile.tgz" -C "$out/prof-root"
prof="$out/prof-root/prof"
tools="$PWD/target-desktop/release/loom-tools"
while read -r page; do
    file="packages/${page%%/*}/Sources/${page%%/*}/Loom/${page#*/}.loom"
    name="${page#*/}"
    CMP_ROOT="$app" CMP_PAGE="$file" CMP_OUT="$out/swift/shot" CMP_PROF="$prof" \
        perl -e 'alarm 600; exec @ARGV' swift test --skip-build --filter ShotProbeTests >"$out/log/$name.swift" 2>&1 \
        || { echo "$name: swift failed"; grep -E "error|Fatal" "$out/log/$name.swift" | head -3; }
    for theme in light dark; do
        flag=""; [ "$theme" = dark ] && flag=--dark
        "$tools" shot "$app/$file" "$out/rust/shot/$name-$theme.png" $flag --repo "$app" --profile "$prof" >"$out/log/$name-$theme.rust" 2>&1 \
            || { echo "$name $theme: rust failed"; tail -3 "$out/log/$name-$theme.rust"; }
    done
    "$tools" bench "$app/$file" --runs 1 --snapshots "$out/rust/bench" --output "$out/rust/bench/$name.json" --repo "$app" --profile "$prof" >"$out/log/$name.bench" 2>&1 \
        || { echo "$name: rust bench failed"; tail -3 "$out/log/$name.bench"; }
    for pair in light:day dark:night; do
        [ -f "$out/swift/shot/$name-${pair%:*}.png" ] && cp "$out/swift/shot/$name-${pair%:*}.png" "$out/swift/bench/$name-${pair#*:}.png"
    done
done < "$here/pages.txt"
python3 -I "$here/compare.py" "$out"
