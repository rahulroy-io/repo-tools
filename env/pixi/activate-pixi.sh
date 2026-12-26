# shellcheck shell=bash
# Source this file in Bash or Zsh.
_px_install() (
    local dir=$1 pin=$2 cpu target asset exe endpoint info version url expected tmp a v h
    case $(uname -m) in x86_64) cpu=x86_64;; arm64|aarch64) cpu=aarch64;; *) exit 1;; esac
    case $(uname -s) in Linux) target=unknown-linux-musl;; Darwin) target=apple-darwin;; *) exit 1;; esac
    asset=pixi-$cpu-$target
    exe=$dir/pixi
    export PIXI_HOME="$dir/.pixi-home" PIXI_CACHE_DIR="$dir/.pixi-cache"
    mkdir -p "$PIXI_HOME" "$PIXI_CACHE_DIR" || exit 1
    _px_hash() {
        if command -v sha256sum >/dev/null; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi | awk '{print toupper($1)}'
    }
    if [ -x "$exe" ] && [ -f "$exe.sha256" ]; then
        read -r a v h < "$exe.sha256" || :
        if [ "$a" = "$asset" ] && [ "${pin:-$v}" = "$v" ] &&
            [[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ -n "$h" ] && [ "$h" = "$(_px_hash "$exe")" ] &&
            version=$("$exe" --version) && [ "$version" = "pixi $v" ]; then
            echo "$version"; exit 0
        fi
    fi
    endpoint=latest
    if [ -n "$pin" ]; then endpoint=tags/v$pin; fi
    info=$(curl -fsSL --proto '=https' --max-time 45 "https://api.github.com/repos/prefix-dev/pixi/releases/$endpoint") || exit 1
    version=$(printf '%s' "$info" | jq -er '.tag_name') || exit 1
    [[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
    v=${version#v}
    [ "${pin:-$v}" = "$v" ] || exit 1
    url=https://github.com/prefix-dev/pixi/releases/download/$version/$asset
    expected=$(printf '%s' "$info" | jq -er --arg a "$asset" --arg u "$url" '.assets[] | select(.name==$a and .browser_download_url==$u) | .digest | select(test("^sha256:[a-f0-9]{64}$")) | .[7:] | ascii_upcase') || exit 1
    tmp=$(mktemp -d "$dir/px.XXXXXXXX") || exit 1
    trap 'rm -rf "$tmp"' EXIT
    curl -fsSL --proto '=https' --max-time 600 "$url" -o "$tmp/pixi" || exit 1
    [ "$expected" = "$(_px_hash "$tmp/pixi")" ] || { echo 'SHA-256 mismatch' >&2; exit 1; }
    chmod 755 "$tmp/pixi" || exit 1
    version=$("$tmp/pixi" --version) && [ "$version" = "pixi $v" ] || exit 1
    printf '%s %s %s\n' "$asset" "$v" "$expected" > "$tmp/note" || exit 1
    [ ! -d "$exe" ] && [ ! -d "$exe.sha256" ] || exit 1
    if [ -f "$exe" ]; then cp -p "$exe" "$tmp/old" || exit 1; fi
    mv -f "$tmp/pixi" "$exe" || exit 1
    if ! mv -f "$tmp/note" "$exe.sha256"; then
        if [ -f "$tmp/old" ]; then mv -f "$tmp/old" "$exe"; else rm -f "$exe"; fi
        exit 1
    fi
    echo "$version"
)
_px_activate() {
    local script=$1 dir pin
    shift
    if [ "${1-}" = --version ]; then shift; [ $# = 1 ] || return 1; fi
    pin=${1-}
    [ $# -le 1 ] || return 1
    if [ $# = 1 ]; then [[ $pin =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] || return 1; fi
    dir=$(CDPATH='' cd -- "$(dirname -- "$script")" && pwd -P) || return 1
    dir=$dir/tools/pixi
    case $dir in *:*) return 1;; esac
    if alias pixi >/dev/null 2>&1 || typeset -f pixi >/dev/null; then return 1; fi
    if [ -z "${_px_active-}" ] && command -v deactivate-pixi >/dev/null; then return 1; fi
    _px_install "$dir" "${pin#v}" || return 1
    if [ -z "${_px_active-}" ]; then
        _px_active=1 _px_path=$PATH _px_prompt=${PS1-} _px_ps_set=${PS1+x}
        _px_home=${PIXI_HOME-} _px_home_set=${PIXI_HOME+x}
        _px_cache=${PIXI_CACHE_DIR-} _px_cache_set=${PIXI_CACHE_DIR+x}
    fi
    export PATH="$dir:$_px_path" PIXI_HOME="$dir/.pixi-home" PIXI_CACHE_DIR="$dir/.pixi-cache"
    if [ -n "${ZSH_VERSION-}" ]; then
        PS1="%F{green}(px)%f $_px_prompt"
    else
        PS1='\[\033[32m\](px)\[\033[0m\] '"$_px_prompt"
    fi
    deactivate-pixi() {
        export PATH="$_px_path"
        if [ -n "$_px_home_set" ]; then export PIXI_HOME="$_px_home"; else unset PIXI_HOME; fi
        if [ -n "$_px_cache_set" ]; then export PIXI_CACHE_DIR="$_px_cache"; else unset PIXI_CACHE_DIR; fi
        if [ -n "$_px_ps_set" ]; then PS1=$_px_prompt; else unset PS1; fi
        unset _px_active _px_path _px_prompt _px_ps_set _px_home _px_home_set _px_cache _px_cache_set
        unset -f deactivate-pixi
    }
}
if [ -n "${ZSH_VERSION-}" ]; then
    eval '_px_script=${(%):-%x}'
else
    _px_script=${BASH_SOURCE[0]}
fi
if _px_activate "$_px_script" "$@"; then
    unset _px_script; unset -f _px_activate _px_install
else
    unset _px_script; unset -f _px_activate _px_install
    return 1
fi
