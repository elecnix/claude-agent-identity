#!/usr/bin/env bash
# Tests for hooks/hooks.json and scripts/mint-agent-handle.sh. Run: tests/test-hook.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
hook="$root/scripts/mint-agent-handle.sh"
fail=0

check() { # description, command...
  local desc=$1; shift
  if "$@"; then echo "ok   $desc"; else echo "FAIL $desc"; fail=1; fi
}

run_hook() { # session_id source; reads $window, default 5
  jq -n --arg s "$1" --arg src "$2" '{session_id: $s, source: $src}' |
    CLAUDE_AGENT_IDENTITY_DIR="$dir" CLAUDE_AGENT_IDENTITY_WINDOW="${window:-5}" "$hook"
}

context() { jq -r '.hookSpecificOutput.additionalContext' <<<"$1"; }

new_dir() { dir=$(mktemp -d); }

# Invoked indirectly through check's "$@", so shellcheck cannot see the call.
# shellcheck disable=SC2329
matcher_covers() { # source
  local m
  m=$(jq -r '.hooks.SessionStart[0].matcher' "$root/hooks/hooks.json")
  [[ "$1" =~ ^($m)$ ]]
}

for src in startup resume clear compact; do
  check "matcher registers the hook for $src" matcher_covers "$src"
done

for src in startup resume clear compact; do
  new_dir
  out=$(run_hook "sid-$src" "$src")
  check "$src writes the handle file" test -s "$dir/sid-$src"
  handle=$(cat "$dir/sid-$src" 2>/dev/null)
  check "$src handle has the cc-<adj>-<noun>-<nn> shape" \
    grep -Eqx 'cc-[a-z]+-[a-z]+-[0-9]{2}' "$dir/sid-$src"
  check "$src puts the handle in additionalContext" \
    test "$(context "$out")" = "Your agent handle is $handle."
  rm -rf "$dir"
done

new_dir
run_hook sid-keep startup >/dev/null
handle=$(cat "$dir/sid-keep")
for src in resume compact; do
  out=$(run_hook sid-keep "$src")
  check "$src keeps the existing handle" test "$(cat "$dir/sid-keep")" = "$handle"
  check "$src reports the existing handle" \
    test "$(context "$out")" = "Your agent handle is $handle."
done
rm -rf "$dir"

new_dir
window=1000   # two copies of one event land inside one window
run_hook sid-dup resume >/dev/null
second=$(run_hook sid-dup resume)
check "second copy of the hook in one event exits silent" test -z "$second"
other=$(run_hook sid-dup compact)
check "another source for the same session still prints" test -n "$other"
rm -rf "$dir"

new_dir
window=1      # a 1.1 s gap crosses into the next window, like a later event
out1=$(run_hook sid-compact compact)
sleep 1.1
out2=$(run_hook sid-compact compact)
handle=$(cat "$dir/sid-compact")
check "first compaction reports the handle" \
  test "$(context "$out1")" = "Your agent handle is $handle."
check "second compaction reports the handle again" \
  test "$(context "$out2")" = "Your agent handle is $handle."
rm -rf "$dir"

new_dir
mkdir -p "$dir/.announced/oldsid.startup.1" "$dir/oldsid.startup.announced"
touch -t 202401010000 "$dir/.announced/oldsid.startup.1" "$dir/oldsid.startup.announced"
run_hook sid-clean startup >/dev/null
check "an old marker is removed" test ! -e "$dir/.announced/oldsid.startup.1"
check "an old flat marker is removed" test ! -e "$dir/oldsid.startup.announced"
check "the run keeps its handle file" test -s "$dir/sid-clean"
check "the run leaves its own marker" \
  test -n "$(find "$dir/.announced" -mindepth 1 -maxdepth 1 -type d -name 'sid-clean.startup.*')"
rm -rf "$dir"

exit "$fail"
