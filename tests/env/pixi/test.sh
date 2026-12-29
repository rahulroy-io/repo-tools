set -eu
root=$(pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
project="$tmp/project with spaces"
mkdir -p "$project/tools/pixi" "$tmp/outside"
cp "$root/env/pixi/activate-pixi.sh" "$project/activate-pixi.sh"
case $(uname -m) in x86_64) cpu=x86_64;; arm64|aarch64) cpu=aarch64;; *) exit 1;; esac
case $(uname -s) in Linux) target=unknown-linux-musl;; Darwin) target=apple-darwin;; *) exit 1;; esac
cat > "$project/tools/pixi/pixi" <<'EOF'
#!/bin/sh
if [ "$1" = --version ]; then echo 'pixi 0.87.0'; exit; fi
printf '%s\n' "$@" > "$TEST_ARGS"
printf '%s\n' "$PATH" "$PIXI_HOME" "$PIXI_CACHE_DIR" > "$TEST_ENV"
command -v pixi > "$TEST_COMMAND"
exit "${TEST_EXIT:-0}"
EOF
chmod +x "$project/tools/pixi/pixi"
if command -v sha256sum >/dev/null; then hash=$(sha256sum < "$project/tools/pixi/pixi"); else hash=$(shasum -a 256 < "$project/tools/pixi/pixi"); fi
hash=$(printf '%s' "$hash" | awk '{print toupper($1)}')
printf 'pixi-%s-%s 0.87.0 %s\n' "$cpu" "$target" "$hash" > "$project/tools/pixi/pixi.sha256"
export TEST_ARGS="$tmp/args" TEST_ENV="$tmp/env" TEST_COMMAND="$tmp/command"
export PIXI_HOME=original-home PIXI_CACHE_DIR=original-cache
original=$PATH
cd "$tmp/outside"
source "$project/activate-pixi.sh" --version v0.87.0
printf 'shell\n--manifest-path\n%s\n--environment\ndefault\n' "$project" > "$tmp/expected"
cmp "$tmp/expected" "$TEST_ARGS"
printf '%s\n%s\n%s\n' "$project/tools/pixi:$original" "$project/tools/pixi/.pixi-home" "$project/tools/pixi/.pixi-cache" > "$tmp/expected-env"
cmp "$tmp/expected-env" "$TEST_ENV"
[ "$(cat "$TEST_COMMAND")" = "$project/tools/pixi/pixi" ]
[ "$PATH" = "$original" ] && [ "$PIXI_HOME" = original-home ] && [ "$PIXI_CACHE_DIR" = original-cache ]
export TEST_EXIT=9
if source "$project/activate-pixi.sh"; then exit 1; fi
[ "$PATH" = "$original" ] && [ "$PIXI_HOME" = original-home ] && [ "$PIXI_CACHE_DIR" = original-cache ]
unset PIXI_HOME PIXI_CACHE_DIR TEST_EXIT
source "$project/activate-pixi.sh"
[ "${PIXI_HOME+x}" != x ] && [ "${PIXI_CACHE_DIR+x}" != x ] && [ "$PATH" = "$original" ]
echo 'Unix bootstrap tests passed'
