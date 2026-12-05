#!/bin/bash
# ssh-key-rotate.sh - check the ssh keys on this (Cygwin) laptop and move to a new, passphrase-protected ED25519 key.
#
#   ./ssh-key-rotate.sh inventory
#   ./ssh-key-rotate.sh newkey
#   ./ssh-key-rotate.sh deploy USER@HOST [-t]
#   ./ssh-key-rotate.sh test   USER@HOST [--interactive]
#
# Read README.txt first.  What it never does: remove or overwrite a key, copy a PRIVATE key anywhere, show a passphrase.
#   inventory  read-only: keys in the ssh folder(s) with type, size, fingerprint and whether the private key has a passphrase,
#              the Host names in ~/.ssh/config, the ssh-agent state.  Saves a report (no secrets) as ~/ssh-inventory-DATE.txt.
#   newkey     makes $SSH_DIR/$NAME (default ~/.ssh/id_ed25519).  YOU type the passphrase; a key without one is deleted again.
#   deploy     adds the new PUBLIC key to ~/.ssh/authorized_keys on a Linux/Unix host (backs the file up first, keeps every
#              existing line).  You log in the way you do today (old key, password or code).  -t gives ssh a terminal: use it when
#              the host asks for a one-time code / token at login (the webhost does).
#   test       logs in with ONLY the new key and prints NEW-KEY-OK.  --interactive allows prompts (password, code, passphrase).
# Settings (environment):  NAME=id_ed25519   SSH_DIR=$HOME/.ssh   SSH=ssh (the ssh command)
set -u
NAME=${NAME:-id_ed25519}
SSH_DIR=${SSH_DIR:-$HOME/.ssh}
SSH=${SSH:-ssh}

die() { echo "STOP: $*" >&2; exit 1; }
need() { for c in "$@"; do command -v "$c" >/dev/null 2>&1 || die "$c not found (Cygwin setup: package openssh)"; done; }

# is the private key protected by a passphrase?  yes / no / unknown.  "no" when it opens with an empty one; "yes" only when ssh-keygen
# says the passphrase is wrong; anything else (bad permissions, not a key) is "unknown", never a guess.
protected() {
    local out rc
    out=$(ssh-keygen -y -P "" -f "$1" 2>&1); rc=$?
    if [ $rc -eq 0 ]; then echo no
    elif printf '%s' "$out" | grep -qi 'passphrase'; then echo yes
    else echo unknown; fi
}

# fingerprint line of a public key file: "256 SHA256:... comment (ED25519)"
keyline() { ssh-keygen -l -f "$1" 2>/dev/null | head -1; }

verdict() {   # $1 key line, $2 protected yes/no/n-a
    local type bits note=""
    type=$(printf '%s' "$1" | sed -n 's/.*(\([A-Za-z0-9-]*\))$/\1/p'); bits=${1%% *}
    case $type in
        DSA)     note="REPLACE: DSA is obsolete and no longer accepted by current OpenSSH" ;;
        RSA)     [ "$bits" -lt 3072 ] 2>/dev/null && note="REPLACE: RSA $bits bits is old" || note="ok (RSA $bits)" ;;
        ECDSA)   note="ok (ECDSA; ED25519 is preferred)" ;;
        ED25519) note="ok" ;;
        *)       note="type $type" ;;
    esac
    [ "$2" = no ] && note="$note; NO PASSPHRASE on the private key"
    [ "$2" = unknown ] && note="$note; passphrase: could not tell (file permissions? chmod 600)"
    printf '%s' "$note"
}

inventory() {
    need ssh ssh-keygen
    local report; report=$(mktemp)
    {
    echo "ssh key inventory  $(date '+%Y-%m-%d %H:%M')  $(hostname -s)\\$(id -un)"
    echo "client: $($SSH -V 2>&1)"
    echo "HOME=$HOME"
    # Cygwin and Windows can have two separate ssh folders (it happened at home): look at both
    local dirs=("$SSH_DIR") winhome=""
    if command -v cygpath >/dev/null 2>&1 && [ -n "${USERPROFILE:-}" ]; then winhome=$(cygpath -u "$USERPROFILE")/.ssh; fi
    if [ -n "$winhome" ] && [ -d "$winhome" ] && [ "$(cd "$winhome" && pwd -P)" != "$(cd "$SSH_DIR" 2>/dev/null && pwd -P)" ]; then
        dirs+=("$winhome"); echo "NOTE: a second ssh folder exists: $winhome (Windows OpenSSH and PuTTY-style tools use it; Cygwin ssh uses $SSH_DIR)"
    fi
    local d p priv line prot
    for d in "${dirs[@]}"; do
        echo; echo "== keys in $d"
        [ -d "$d" ] || { echo "(no such folder)"; continue; }
        for p in "$d"/*.pub; do
            [ -e "$p" ] || { echo "(no .pub files)"; break; }
            priv=${p%.pub}; line=$(keyline "$p")
            [ -n "$line" ] || { echo "$(basename "$p"): not a readable public key"; continue; }
            if [ -f "$priv" ]; then prot=$(protected "$priv"); else prot=n/a; fi
            echo "$(basename "$p"): $line   private key here: $([ -f "$priv" ] && echo yes || echo no)   passphrase: $prot"
            [ -f "$priv" ] && echo "    -> $(verdict "$line" "$prot")"
            echo "    created: $(date -r "$p" +%Y-%m-%d)"
        done
        for p in "$d"/*; do   # private keys without a .pub next to them
            [ -f "$p" ] || continue
            case $(basename "$p") in *.pub|*.ppk|config|known_hosts*|authorized_keys*|*.log|*.txt) continue ;; esac
            [ -e "$p.pub" ] && continue
            head -1 "$p" 2>/dev/null | grep -q 'PRIVATE KEY' && echo "$(basename "$p"): private key with no .pub file; passphrase: $(protected "$p")"
        done
        ls "$d"/*.ppk >/dev/null 2>&1 && echo "PuTTY keys (.ppk): $(cd "$d" && ls *.ppk | tr '\n' ' ') (PuTTY/Pageant keep their own copy: check them too)"
        if [ -f "$d/config" ]; then
            echo "-- $d/config (host names only)"
            grep -iE '^[[:space:]]*Host[[:space:]]' "$d/config" | sed 's/^[[:space:]]*//'
            grep -iE '^[[:space:]]*IdentityFile[[:space:]]' "$d/config" | sed 's/^[[:space:]]*//' | sort -u
        fi
        [ -f "$d/known_hosts" ] && echo "known_hosts: $(grep -c . "$d/known_hosts") entries"
    done
    echo; echo "== ssh-agent"
    echo "SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-(unset)}"
    echo "ssh-add -l: $(ssh-add -l 2>&1 | tr '\n' '|')"
    echo "keychain: $(command -v keychain || echo 'not installed')   in ~/.bash_profile: $(grep -c keychain "$HOME/.bash_profile" 2>/dev/null || echo 0) line(s)"
    } | tee "$report"
    local out="$HOME/ssh-inventory-$(date +%Y%m%d).txt"
    cp "$report" "$out" && rm -f "$report"
    chmod 600 "$out"
    echo; echo "Report saved: $out  (no keys or passphrases in it; it does list your ssh Host names)"
}

newkey() {
    need ssh-keygen
    local key="$SSH_DIR/$NAME"
    mkdir -p "$SSH_DIR" && chmod 700 "$SSH_DIR"
    [ -e "$key" ] || [ -e "$key.pub" ] && die "$key already exists. Nothing was changed. Pick another with NAME=..., or move the old one aside yourself."
    echo "Making $key  (ssh-keygen asks for a passphrase twice: choose one, do NOT press Enter)"
    ssh-keygen -t ed25519 -a 100 -C "$(id -un)@$(hostname -s)-$(date +%Y-%m)" -f "$key" || die "ssh-keygen did not finish; no key was made."
    if [ "$(protected "$key")" != yes ]; then
        rm -f "$key" "$key.pub"
        die "that key had NO passphrase, so it was deleted again. Run newkey again and type a passphrase."
    fi
    echo; echo "OK: $key is passphrase-protected."
    echo "Fingerprint: $(keyline "$key.pub")"
    echo "Public key (safe to share; this is what goes on the servers):"; cat "$key.pub"
    echo
    echo "ssh-agent: to type the passphrase once per session, not at every login, add this to the END of ~/.bash_profile (once):"
    echo '    if [[ $- == *i* ]] && type keychain >/dev/null 2>&1; then eval "$(keychain --eval --quiet --agents ssh id_ed25519)"; fi'
    echo "(keychain is a Cygwin package; start a new terminal afterwards and type the passphrase once.)"
    echo "Next: ./ssh-key-rotate.sh deploy USER@HOST for each server, then test.  The old key is NOT touched."
}

check_target() {
    printf '%s' "${1:-}" | grep -Eq '^[A-Za-z0-9._-]+@[A-Za-z0-9._:-]+$' || die "give USER@HOST (letters, digits, . _ - only)"
}

remote_command() {   # $1 = the public key line; prints the command for the server
    cat <<'EOF' | sed "s|@KEY@|$1|g"
umask 077; mkdir -p ~/.ssh && cd ~/.ssh && touch authorized_keys && mkdir -p BAK && cp -p authorized_keys BAK/authorized_keys.bak-$(date +%Y%m%d-%H%M%S); ls -t BAK/authorized_keys.bak-* 2>/dev/null | tail -n +4 | xargs rm -f; tail -c1 authorized_keys | od -An -tx1 | grep -q 0a || echo >> authorized_keys; if grep -qxF -- '@KEY@' authorized_keys; then echo new-key-already-there; else echo '@KEY@' >> authorized_keys && echo new-key-added; fi; ssh-keygen -l -f authorized_keys
EOF
}

deploy() {
    need ssh ssh-keygen
    local target=${1:-}; shift || true
    check_target "$target"
    local tty=()
    for a in "$@"; do [ "$a" = -t ] && tty=(-t); done
    local pubfile="$SSH_DIR/$NAME.pub"
    [ -r "$pubfile" ] || die "$pubfile not found: run newkey first."
    local pub; pub=$(head -1 "$pubfile" | tr -d '\r')
    printf '%s' "$pub" | grep -Eq '^ssh-ed25519 [A-Za-z0-9+/=]+( [A-Za-z0-9@._ -]*)?$' || die "$pubfile does not look like a plain ssh-ed25519 public key line; not sending it."
    echo "Adding $pubfile to $target (nothing is removed; the old authorized_keys is backed up in ~/.ssh/BAK there) ..."
    echo "You may be asked for your old key passphrase, password or code, as when you log in today."
    "$SSH" "${tty[@]}" "$target" "$(remote_command "$pub")" || die "ssh to $target failed. Nothing was changed here. If it is a Windows server, add the key by hand (README.txt)."
    echo; echo "Next: ./ssh-key-rotate.sh test $target"
}

test_login() {
    need ssh
    local target=${1:-}; shift || true
    check_target "$target"
    local key="$SSH_DIR/$NAME" a
    local opts=(-o IdentitiesOnly=yes -o PreferredAuthentications=publickey -i "$key")
    [ -f "$key" ] || die "$key not found: run newkey first."
    local inter=0
    for a in "$@"; do [ "$a" = --interactive ] && inter=1; done
    [ "$inter" = 1 ] || opts=(-o BatchMode=yes "${opts[@]}")
    echo "Logging in to $target with ONLY $NAME ..."
    if "$SSH" "${opts[@]}" "$target" 'echo NEW-KEY-OK'; then
        echo "PASS: the new key works on $target. Only now is it safe to retire the old key there (README.txt, step 5)."
    else
        echo "FAIL: the new key did not get you in. Do NOT remove the old key. If the key is not in ssh-agent, or the host asks for a password or code, try:  ./ssh-key-rotate.sh test $target --interactive" >&2
        exit 1
    fi
}

case ${1:-help} in
    inventory) inventory ;;
    newkey)    newkey ;;
    deploy)    shift; deploy "$@" ;;
    test)      shift; test_login "$@" ;;
    *)         sed -n '2,7p' "$0" ;;
esac
