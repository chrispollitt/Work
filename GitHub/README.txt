A new GitHub key for the WORK laptop (Windows + Cygwin, no administrator rights)
================================================================================

Why: the key this laptop uses for GitHub is old and may have no passphrase.  Anyone who copies that one file can write to every
repository you can write to.  This gives the laptop its OWN key: ED25519, protected by a passphrase, loaded once per session.
The home machines are done; this is the same job by hand, because the work laptop cannot be reached from home.

Everything runs as YOU in a Cygwin terminal.  No administrator rights, no Windows service, no sudo.  If your company policy limits
GitHub use or ssh keys on this laptop, check that making and using your own key is allowed.

The script is github-key.sh in this folder:

    cd /cygdrive/c/.../Work/GitHub        # wherever this repo is checked out
    ./github-key.sh check [DIR ...]
    ./github-key.sh newkey
    ./github-key.sh config
    ./github-key.sh show
    ./github-key.sh test [--interactive]

THE RULE: ADD the new key, TEST it, and only then DELETE the old one.  The script never removes or overwrites anything, never copies
a private key anywhere and never talks to your GitHub account: you add and delete keys yourself, on the GitHub website.

Cygwin packages used: openssh, git, keychain (optional; it keeps the passphrase for the session).  Missing ones can be added with
Cygwin's setup program as yourself ("Just Me" needs no administrator).

TWO SSH FOLDERS: Cygwin's ssh uses ~/.ssh (inside the Cygwin folder); "Git for Windows" and Windows' own ssh use C:\Users\NAME\.ssh.
They can hold different keys.  Rotate the one your git really uses (see step 1).  To do the Windows folder, set it for the script:
    SSH_DIR=/cygdrive/c/Users/NAME/.ssh ./github-key.sh newkey     (and the same SSH_DIR for config, show, test)
and use Git for Windows' own terminal for step 5 if that is the git you use.

STEP 1  Look first (changes nothing)
    ./github-key.sh check ~/some-folder-with-your-repos
  Shows every private key (type, fingerprint, passphrase yes/no), your Host github.com block, and WHICH key GitHub accepts from this
  laptop today ("Server accepts key ... SHA256:..."): that is the OLD key.  Write its fingerprint down.  The DIR arguments make it list
  the git repositories below them with their remote URL: ssh remotes (git@github.com:...) use a key; https remotes use a password,
  token or Windows credential manager and are NOT changed by this job (leave them or switch them later:
  git remote set-url origin git@github.com:OWNER/REPO.git).

STEP 2  Make the new key
    ./github-key.sh newkey
  ssh-keygen asks for a passphrase twice: TYPE ONE.  Pressing Enter gives a key anyone can use; the script notices and deletes such a
  key again.  The key is ~/.ssh/id_ed25519_github (its .pub file is the public half and safe to share).  If that name exists the
  script stops; it never overwrites.

STEP 3  Tell ssh to use it for GitHub
    ./github-key.sh config
  Adds a "Host github.com" block with this key and IdentitiesOnly (after backing up ~/.ssh/config into ~/.ssh/BAK, 3 kept).  If a
  block exists already, it only tells you what to check.

STEP 4  Load it once per session (no administrator needed)
  Add this line to the END of ~/.bash_profile (once; if you already have a keychain line from the SSH rotation, just add the key name):
      if [[ $- == *i* ]] && type keychain >/dev/null 2>&1; then eval "$(keychain --eval --quiet --agents ssh id_ed25519 id_ed25519_github)"; fi
  Open a NEW Cygwin terminal and type the passphrase(s) when asked.  Check with:  ssh-add -l
  (Do not use the Windows "ssh-agent" service: it needs administrator rights to switch on.)

STEP 5  Put the PUBLIC key on GitHub  (on the website, by you)
    ./github-key.sh show
  Copy the one public-key line, sign in to GitHub in a browser, open  https://github.com/settings/ssh/new , give it a title (this
  laptop's name and the year), key type "Authentication Key", paste the line, save (GitHub may ask for your password or 2FA code).
  Use the website.  Do NOT use "gh ssh-key add": keys added through the gh command line tool are deleted by GitHub if its OAuth
  authorization is ever revoked, which silently locks every machine out of git.

STEP 6  Test
    ./github-key.sh test
  PASS means GitHub accepted the new key.  Then do a real thing: git pull in one of your repositories and, if you can, a harmless push.
  If it says "Host key verification failed", this laptop has never seen github.com: run  ./github-key.sh test --interactive  and,
  when ssh asks, compare the fingerprint with the ones GitHub publishes before typing yes.

STEP 7  Retire the OLD key (only after step 6 worked)
  1. On GitHub: https://github.com/settings/keys .  Find the entry whose fingerprint matches the OLD key from step 1 (the list shows
     SHA256 fingerprints; there may be an entry named after this laptop) and click Delete.  Keep every other entry (other machines).
  2. Run  ./github-key.sh test  once more, and a git pull.
  3. On this laptop: do not delete the old private key file yet; rename it (for example add .old to its name) for a week, and if
     nothing broke, delete it.  Remove any Host or IdentityFile line that still points to it.
  If something breaks, the old key is the way back: add its public half again on the website (step 5 style) and tell the person who
  maintains your setup what the screen said.

OTHER THINGS TO CHECK at work (the script does not touch them):
  * the gh command line tool, if installed: "gh auth status" shows its token and scopes.  Log it out (gh auth logout) if you do not
    use it.  Do NOT revoke it on GitHub's website without reading the warning in step 5 first.
  * saved GitHub passwords or tokens in Windows Credential Manager (for https remotes), and PuTTY/Pageant keys (.ppk files).
  * on GitHub (https://github.com/settings/security): two-factor authentication on, and the security log has nothing you do not
    recognize.

NEVER put keys, host names, reports or passphrases into this (public) repository.
