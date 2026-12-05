#!/bin/bash
# setup-auth.sh - a LOCAL-ONLY "auth" store on this Cygwin laptop, the same kind the webhost has.  No administrator rights needed.
#
#   ./setup-auth.sh                       # both tiers (see README.txt)
#   ./setup-auth.sh --tiers service       # only the passphrase-less tier, for scripts
#   ./setup-auth.sh --tiers master        # only the passphrase-protected tier, for you
#   ./setup-auth.sh --auth-file PATH      # no download: use a copy of auth you carried over
#   Options: --ref REF (branch/tag/commit of chrispollitt/POSIX, default main)   --install-dir DIR (default ~/local/usr/bin)
#
# `auth` is the small Python tool from https://github.com/chrispollitt/POSIX (net-utils/auth) that keeps passwords in a GnuPG-encrypted
# file.  Nothing leaves this laptop: the file ~/.config/auth/local tells auth to use its own files here instead of asking another
# machine over ssh (at home it asks the vault on the home server; from work that is not reachable, so this laptop gets its own, as the webhost has).
#
# Each step is skipped when already done, so it is safe to run again.  It never prints a stored secret, never puts one on a command
# line, and never removes a key or an existing store.
#   1. needs python3 (3.7+) and gpg (Cygwin packages python3, gnupg2; pinentry for the passphrase prompt).  Installs nothing.
#   2. gets auth (public repo, https) or copies --auth-file, checks it parses, backs up an older copy (3 newest kept)
#   3. installs it to ~/local/usr/bin/auth
#   4. makes ~/.config/auth/local
#   5. SERVICE tier: auth init-service -> GnuPG key "auth-service" WITHOUT a passphrase + empty ~/.local/share/auth/service.gpg.
#      For scripts that must run unattended (instead of plain-text credential files).  Protected only by your Windows account.
#   6. MASTER tier:  auth init -> GnuPG key "auth-vault" WITH a passphrase (you type it) + empty vault.gpg.  Asked on every first read.
#   7. self-test on the service tier with a made-up record that is removed again
set -u
tiers=both; auth_file=""; ref=main; install_dir="$HOME/local/usr/bin"
while [ $# -gt 0 ]; do
    case $1 in
        --tiers)       tiers=${2:-}; shift 2 ;;
        --auth-file)   auth_file=${2:-}; shift 2 ;;
        --ref)         ref=${2:-}; shift 2 ;;
        --install-dir) install_dir=${2:-}; shift 2 ;;
        -h|--help)     sed -n '2,8p' "$0"; exit 0 ;;
        *)             echo "unknown option $1 (see --help)" >&2; exit 2 ;;
    esac
done
case $tiers in both|master|service) ;; *) echo "--tiers both|master|service" >&2; exit 2 ;; esac

die() { echo "STOP: $*" >&2; exit 1; }
step() { echo; echo "== $*"; }

# ---- 1. prerequisites
step "1. python3 and gpg"
missing=""
command -v python3 >/dev/null 2>&1 || missing="$missing python3"
command -v gpg >/dev/null 2>&1     || missing="$missing gnupg2"
if [ -n "$missing" ]; then
    die "missing Cygwin package(s):$missing.  Run Cygwin's setup program AS YOURSELF (no administrator needed for a 'Just Me' install), add them, run this again.  If your Cygwin was installed for All Users and setup asks for administrator rights, you need IT (or ask for 'Just Me' Cygwin in your home folder)."
fi
python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)' || die "python3 is older than 3.7"
command -v pinentry >/dev/null 2>&1 || echo "NOTE: no pinentry found; the passphrase prompt of the master tier needs the Cygwin package 'pinentry' (only matters for --tiers master/both)."
echo "python3 $(python3 -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])')   $(gpg --version | head -1)"

# ---- 2. get auth
step "2. the auth tool"
stage=$(mktemp)
if [ -n "$auth_file" ]; then
    [ -f "$auth_file" ] || die "$auth_file not found"
    cp "$auth_file" "$stage"; echo "using $auth_file"
else
    url="https://raw.githubusercontent.com/chrispollitt/POSIX/$ref/net-utils/auth"
    # python3 does the download (not curl: on a Cygwin without its own curl, "curl" is Windows' curl.exe, which writes to a Windows
    # path, exits 0 and leaves this file empty)
    python3 -c 'import sys, urllib.request; urllib.request.urlretrieve(sys.argv[1], sys.argv[2])' "$url" "$stage" \
        || die "could not download $url.  Behind a proxy or firewall?  Get that file some other way and run again with --auth-file PATH."
    echo "downloaded $url"
fi
[ -s "$stage" ] || die "the downloaded file is empty; nothing installed.  (Run again with --auth-file PATH.)"
head -1 "$stage" | grep -q '^#!.*python' || die "that file is not the auth script (first line is not a python shebang); nothing installed."
python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' "$stage" || die "auth does not parse with this python3; nothing installed."
sha=$(sha256sum "$stage" | cut -d' ' -f1)
echo "auth: $(wc -c < "$stage") bytes, sha256 $sha"

# ---- 3. install
step "3. install to $install_dir"
mkdir -p "$install_dir"
AUTH="$install_dir/auth"
if [ -f "$AUTH" ] && [ "$(sha256sum "$AUTH" | cut -d' ' -f1)" = "$sha" ]; then
    echo "the installed auth is the same: keeping it."
else
    if [ -f "$AUTH" ]; then
        mkdir -p "$install_dir/BAK"
        cp -p "$AUTH" "$install_dir/BAK/auth.bak-$(date +%Y%m%d-%H%M%S)"
        ls -t "$install_dir"/BAK/auth.bak-* | tail -n +4 | xargs -r rm -f
        echo "old auth kept in $install_dir/BAK (3 newest)."
    fi
    install -m 755 "$stage" "$AUTH" && echo "installed $AUTH"
fi
rm -f "$stage"
case ":$PATH:" in
    *":$install_dir:"*) echo "$install_dir is on your PATH." ;;
    *) echo "To type just 'auth', add this line to the end of ~/.bash_profile (once) and open a new terminal:"
       echo "    export PATH=\"$install_dir:\$PATH\"" ;;
esac

# ---- 4. the "this machine has its own store" marker
step "4. local-only marker"
marker="$HOME/.config/auth/local"
if [ -e "$marker" ]; then echo "$marker exists"; else
    mkdir -p "$(dirname "$marker")" && echo "local store: auth uses the files on this laptop and never asks another machine" > "$marker" && echo "made $marker"
fi

# gpg needs to know the terminal for its passphrase prompt
if tty -s 2>/dev/null; then GPG_TTY=$(tty); export GPG_TTY; fi

# ---- 5. service tier
if [ "$tiers" != master ]; then
    step "5. service tier (no passphrase: for scripts)"
    "$AUTH" init-service || die "auth init-service failed"
fi

# ---- 6. master tier
if [ "$tiers" != service ]; then
    step "6. master tier (passphrase)"
    echo 'You will be asked to CHOOSE a passphrase for the key "auth-vault". Choose a long one; do NOT leave it empty.'
    "$AUTH" init || die "auth init failed"
    gpgconf --kill gpg-agent 2>/dev/null   # forget the passphrase just typed, so the next command has to ask for it
    echo "Now proving the passphrase: the next command must ASK for it (type it)."
    echo "If it lists the (empty) vault WITHOUT asking, the key has NO passphrase: see README.txt, 'No passphrase'."
    "$AUTH" list || echo "auth list exit $? (a wrong or cancelled passphrase looks like this)"
fi

# ---- 7. self-test on the service tier
if [ "$tiers" != master ]; then
    step "7. self-test (made-up record, removed again)"
    ok=1
    printf '%s\n' selftest-not-a-secret | "$AUTH" set https@auth-selftest.invalid zz-selftest --stdin --service >/dev/null || { ok=0; echo "FAIL: set"; }
    got=$("$AUTH" get https auth-selftest.invalid zz-selftest 2>/dev/null | head -1)
    [ "$got" = selftest-not-a-secret ] || { ok=0; echo "FAIL: get did not return the stored value"; }
    "$AUTH" remove https@auth-selftest.invalid zz-selftest --service >/dev/null
    if "$AUTH" list --service 2>/dev/null | grep -q zz-selftest; then
        ok=0; echo "FAIL: the test record is still there: auth remove https@auth-selftest.invalid zz-selftest --service"
    fi
    [ "$ok" = 1 ] && echo "PASS: set, get and remove work on the service tier." || exit 1
fi

step "Done"
echo "Store folder : $HOME/.local/share/auth"
echo "GnuPG folder : ${GNUPGHOME:-$HOME/.gnupg}   (the keys; BACK THEM UP, see README.txt: without them the stores cannot be read)"
echo "Use it:  auth set https@HOST LOGIN   |   auth get https HOST LOGIN   |   auth list      (README.txt)"
