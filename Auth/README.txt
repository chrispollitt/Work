A local-only "auth" password store for the WORK laptop (Cygwin, no administrator rights)
=========================================================================================

What it is: `auth` is a small Python tool (chrispollitt/POSIX, net-utils/auth) that keeps passwords in a GnuPG-encrypted file and
hands them to scripts: `auth get https HOST LOGIN` prints one.  At home it asks a vault on another machine over ssh.  The work laptop
cannot reach that, so it gets its OWN store on the laptop, the same way the webhost has one.  Nothing is sent anywhere.

Run (Cygwin terminal, as yourself):
    cd /cygdrive/c/.../Work/Auth
    ./setup-auth.sh                       # both tiers
    ./setup-auth.sh --tiers service       # only the tier for scripts
    ./setup-auth.sh --auth-file PATH      # if the laptop cannot download from GitHub: carry a copy of net-utils/auth over and name it
It is safe to run again.  It installs auth to ~/local/usr/bin (a folder of yours), makes ~/.config/auth/local (the "own store" marker),
~/.local/share/auth/*.gpg (the stores) and GnuPG keys under ~/.gnupg.  It installs no software, changes no Windows setting and
needs no administrator rights.  Needs the Cygwin packages python3 and gnupg2 (and pinentry for the passphrase prompt); add missing ones
with Cygwin's setup as yourself ("Just Me" install), or ask IT.

The two tiers
  SERVICE   no passphrase.  For scripts that run unattended (for example the Workshops scripts, instead of a plain-text ~/.wp_creds).
            Protected only by your Windows account and disk encryption: put in it only what a script really needs.
  MASTER    passphrase (you choose it during setup).  For secrets only you should open.  Reading asks the passphrase; after that the
            gpg-agent remembers it for a while.
The self-test at the end of setup stores a made-up record in the service tier, reads it back and removes it again.

Everyday use (open a new terminal first, or use ~/local/usr/bin/auth; to type just `auth`, add to the end of ~/.bash_profile:
    export PATH="$HOME/local/usr/bin:$PATH" )
    auth set --service https@HOST LOGIN        asks for the secret twice, not shown       (service tier)
    auth set https@HOST LOGIN                  the same in the master tier
    auth get https HOST LOGIN                  prints the password; looks in the service tier first, then the master tier
    auth list                                  records without passwords (master)         auth list --service   (service)
    auth remove https@HOST LOGIN               auth remove https@HOST LOGIN --service
    auth --help                                the full list
  From a script:  pw=$(auth get https HOST LOGIN)   or, in PowerShell:  $pw = & "$env:USERPROFILE\local\usr\bin\auth" get https HOST LOGIN
  Secrets never go on a command line: set asks for them (or reads one line on stdin with --stdin).

BACK UP THE KEYS.  The stores are encrypted to the GnuPG keys in ~/.gnupg; if the laptop is reimaged or the folder is lost, the stores
cannot be read again.  Export once, and keep the files somewhere safe that is NOT a plain folder on this laptop (the secure
notes of a secrets manager, or an encrypted drive):
    gpg --export-secret-keys --armor auth-vault   > auth-vault.secret.asc        (master key: protected by its passphrase)
    gpg --export-secret-keys --armor auth-service > auth-service.secret.asc       (service key: NO passphrase, so guard this file)
(Check your work's rules before putting any of this on a personal device or service.)

No passphrase  If setup's step 6 listed the vault WITHOUT asking for a passphrase, the master key was made without one.  Fix: delete
  the empty vault and its key, then run setup again and type a passphrase:
    gpg --delete-secret-and-public-key auth-vault
    mv ~/.local/share/auth/vault.gpg ~/.local/share/auth/vault.gpg.nopass    (it is empty; remove it later)
  Do this only while the vault is still empty.

Troubleshooting
  "missing Cygwin package(s)"        add them with Cygwin's setup (see above).
  could not download                 the laptop may sit behind a proxy: get net-utils/auth another way and use --auth-file.
  gpg asks for a passphrase on the terminal garbled / "Inappropriate ioctl"   in that terminal:  export GPG_TTY=$(tty)   and try again.
  auth says "vault is locked"        that is the master tier: run  auth unlock  (type the passphrase), or use the service tier for scripts.
  This folder is in a PUBLIC repo: never put a stored password, a key or an exported key file in it.
