#!/bin/bash
# github-key.sh - give this (Cygwin) laptop its OWN passphrase-protected ED25519 key for GitHub.
#
#   ./github-key.sh check [DIR ...]
#   ./github-key.sh newkey
#   ./github-key.sh config
#   ./github-key.sh show
#   ./github-key.sh test [--interactive]
#
# Read README.txt first.  What it never does: remove or overwrite a key, copy a PRIVATE key anywhere, show a passphrase,
# talk to GitHub's account settings (you add the public key on the GitHub website yourself).
#   check    read-only: the keys in the ssh folder (type, size, fingerprint, passphrase yes/no), the Host github.com block of
#            ~/.ssh/config, which key GitHub accepts from this laptop today, and (for each DIR you name) the git repositories
#            under it with their remote URL (ssh or https).  Nothing is saved, nothing is changed.
#   newkey   makes $SSH_DIR/$NAME (default ~/.ssh/id_ed25519_github).  YOU type the passphrase; a key without one is deleted again.
#   config   adds a "Host github.com" block (this key only) to the ssh config, after backing the file up.  Does nothing if a block exists.
#   show     prints the PUBLIC key and its fingerprint, to paste at https://github.com/settings/ssh/new
#   test     asks GitHub whether it accepts the new key and prints PASS or FAIL.  --interactive lets ssh ask for the passphrase.
# Settings (environment):  NAME=id_ed25519_github   SSH_DIR=$HOME/.ssh   SSH=ssh (the ssh command)
set -u
NAME=${NAME:-id_ed25519_github}
SSH_DIR=${SSH_DIR:-$HOME/.ssh}
SSH=${SSH:-ssh}
key=$SSH_DIR/$NAME

die() { echo "STOP: $*" >&2; exit 1; }
need() { for c in "$@"; do command -v "$c" >/dev/null 2>&1 || die "$c not found (Cygwin setup: package openssh)"; done; }

# is the private key protected by a passphrase?  yes / no / unknown ("unknown" for bad permissions or a non-key, never a guess)
protected() {
    local out rc
    out=$(ssh-keygen -y -P "" -f "$1" 2>&1); rc=$?
    if [ $rc -eq 0 ]; then echo no
    elif printf '%s' "$out" | grep -qi 'passphrase'; then echo yes
    else echo unknown; fi
}

check() {
    need ssh ssh-keygen
    echo "github key check  $(date '+%Y-%m-%d %H:%M')"
    echo "client: $($SSH -V 2>&1)"
    echo "SSH_DIR=$SSH_DIR"
    echo
    echo "== private keys in $SSH_DIR"
    local f n=0 p
    for f in "$SSH_DIR"/id_* ; do
        [ -f "$f" ] || continue
        case $f in *.pub|*.ppk) continue ;; esac
        n=$((n+1)); p=$(protected "$f")
        printf '  %s\n      %s\n      passphrase: %s\n' "$f" "$(ssh-keygen -l -f "$f.pub" 2>/dev/null || echo 'no .pub file next to it')" "$p"
        [ "$p" = no ] && echo "      ^ NO PASSPHRASE: anyone who copies this file can use it"
        [ "$p" = unknown ] && echo "      ^ could not tell (file permissions too open?  chmod 600 the file)"
    done
    [ $n -eq 0 ] && echo "  (none)"
    echo
    echo "== Host github.com in $SSH_DIR/config"
    if [ -f "$SSH_DIR/config" ] && grep -qi '^Host[[:space:]].*github\.com' "$SSH_DIR/config"; then
        awk 'BEGIN{IGNORECASE=1} /^Host[ \t]/{show=($0 ~ /github\.com/)} show' "$SSH_DIR/config" | sed 's/^/  /'
    else
        echo "  (no Host github.com block)"
    fi
    echo
    echo "== which key does GitHub accept from this laptop today?  (ssh -v, no prompts)"
    $SSH -v -T -o BatchMode=yes -o ConnectTimeout=15 git@github.com 2>&1 \
        | grep -E "Server accepts key|successfully authenticated|Permission denied|Could not resolve|timed out" | sed 's/^debug1: /  /; s/^/  /'
    echo "  (the SHA256 fingerprint after 'accepts key' is the key to look for in the list at https://github.com/settings/keys)"
    echo
    if [ $# -gt 0 ]; then
        echo "== git repositories under: $*"
        local d g r
        for d in "$@"; do
            for g in "$d"/.git "$d"/*/.git "$d"/*/*/.git "$d"/*/*/*/.git; do
                [ -e "$g" ] || continue
                r=$(git -C "${g%/.git}" remote get-url origin 2>/dev/null) || r="(no origin)"
                case $r in
                    git@github.com:*|ssh://git@github.com/*) t="ssh (uses a key)" ;;
                    https://*) t="https (a saved login, not an ssh key)" ;;
                    *) t="" ;;
                esac
                printf '  %s\n      %s   %s\n' "${g%/.git}" "$r" "$t"
            done
        done
    fi
}

newkey() {
    need ssh-keygen
    [ -e "$key" ] && die "$key already exists: not overwriting it. Pick another name:  NAME=id_ed25519_github2 ./github-key.sh newkey"
    mkdir -p "$SSH_DIR" && chmod 700 "$SSH_DIR" 2>/dev/null
    echo "ssh-keygen will ask for a passphrase twice: TYPE ONE (do not press Enter)."
    ssh-keygen -t ed25519 -a 100 -C "$(id -un)@$(hostname -s) github $(date +%Y-%m)" -f "$key" || die "ssh-keygen failed"
    if [ "$(protected "$key")" = no ]; then
        rm -f "$key" "$key.pub"
        die "the key had NO passphrase (you pressed Enter), so I deleted it again. Run newkey again and type a passphrase."
    fi
    chmod 600 "$key"
    echo "OK: $key made, protected by your passphrase."
    echo "Next: ./github-key.sh config   then   ./github-key.sh show"
}

config() {
    local cfg=$SSH_DIR/config
    [ -f "$key" ] || die "no $key yet: run  ./github-key.sh newkey  first"
    if [ -f "$cfg" ] && grep -qi '^Host[[:space:]].*github\.com' "$cfg"; then
        echo "$cfg already has a Host github.com block (shown by 'check'): not touching it."
        echo "Make sure it names  IdentityFile $key  and  IdentitiesOnly yes  (edit it by hand if not)."
        return 0
    fi
    mkdir -p "$SSH_DIR/BAK"
    if [ -f "$cfg" ]; then
        cp -p "$cfg" "$SSH_DIR/BAK/config.bak-$(date +%Y%m%d-%H%M%S)"
        ls -t "$SSH_DIR"/BAK/config.bak-* 2>/dev/null | tail -n +4 | while read -r old; do rm -f "$old"; done
    fi
    {
        [ -s "$cfg" ] && echo
        echo "Host github.com"
        echo "  HostName github.com"
        echo "  User git"
        echo "  IdentityFile $key"
        echo "  IdentitiesOnly yes"
    } >> "$cfg"
    chmod 600 "$cfg" 2>/dev/null
    echo "Added a Host github.com block to $cfg (old copy in $SSH_DIR/BAK)."
}

show() {
    [ -f "$key.pub" ] || die "no $key.pub yet: run  ./github-key.sh newkey  first"
    echo "Fingerprint: $(ssh-keygen -l -f "$key.pub")"
    echo
    echo "Public key (one line; safe to share):"
    cat "$key.pub"
    echo
    echo "Add it on the WEBSITE:  https://github.com/settings/ssh/new"
    echo "  Title: this laptop's name and the year;  Key type: Authentication Key;  Key: the whole line above."
    echo "  Do NOT add it with 'gh ssh-key add': keys added through the gh tool are deleted when its OAuth authorization is revoked."
}

test_key() {
    need ssh
    [ -f "$key" ] || die "no $key"
    local batch="-o BatchMode=yes" out
    [ "${1:-}" = "--interactive" ] && batch=""
    out=$($SSH -F /dev/null -T $batch -o IdentitiesOnly=yes -o ConnectTimeout=15 -i "$key" git@github.com 2>&1)
    echo "  $out"
    if printf '%s' "$out" | grep -q "successfully authenticated"; then
        echo "PASS - GitHub accepts $key."
    else
        echo "FAIL: GitHub did not accept the key."
        echo "  - Is the public key added at https://github.com/settings/keys ?  (./github-key.sh show)"
        echo "  - Is the key loaded in the agent (type its passphrase)?  ssh-add -l  ;  ssh-add $key"
        echo "  - No agent running?  Try:  ./github-key.sh test --interactive"
        echo "  - 'Host key verification failed' = this laptop has never seen github.com: run  ./github-key.sh test --interactive  and, when ssh"
        echo "    asks, compare the fingerprint it shows with the ones GitHub publishes (search: GitHub's SSH key fingerprints) before typing yes."
        exit 1
    fi
}

action=${1:-}; [ $# -gt 0 ] && shift
case $action in
    check)  check "$@" ;;
    newkey) newkey ;;
    config) config ;;
    show)   show ;;
    test)   test_key "$@" ;;
    *) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
