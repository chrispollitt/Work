SSH key rotation for the WORK laptop (Windows + Cygwin, no administrator rights)
================================================================================

Why: the same very old ssh keys (2048-bit RSA, some from the 2010s, some with NO passphrase) are still in use.  Each machine should have
its OWN key: ED25519, with a passphrase.  The home machines and the webhost are done.  This is the same job for this laptop,
by hand, because the work laptop cannot be reached from home.

Everything here runs as YOU in a Cygwin terminal.  Nothing needs administrator rights: no Windows service, no sudo, no system folder.
(The Windows "ssh-agent" service needs administrator rights to switch on, so do not use it: Cygwin's keychain below does the job.)

The script is ssh-key-rotate.sh in this folder (bash, Cygwin's ssh):

    cd /cygdrive/c/.../Work/SSH        # wherever this repo is checked out
    ./ssh-key-rotate.sh inventory
    ./ssh-key-rotate.sh newkey
    ./ssh-key-rotate.sh deploy USER@HOST [-t]
    ./ssh-key-rotate.sh test   USER@HOST [--interactive]

Cygwin packages used: openssh (ssh, ssh-keygen), keychain (optional, for the agent).  Add missing ones with Cygwin's setup program,
run as yourself; a "Just Me" Cygwin needs no administrator.  If your Cygwin was installed for All Users, ask IT for the packages.
If your company policy restricts ssh keys or tools, check that making and using your own key is allowed.

THE RULE: ADD the new key, TEST it, and only then REMOVE the old one.  Never remove an old key from a server until test has passed
for the new key on that server.  The script never removes or overwrites anything.

TWO SSH FOLDERS: Cygwin's ssh uses ~/.ssh (inside the Cygwin folder), Windows' own ssh and PuTTY-style tools use C:\Users\NAME\.ssh.
They can hold DIFFERENT copies of the same old keys (it happened at home).  inventory shows both.  Decide which ssh you really use at
work and rotate that one; if you use both, do both.

STEP 1  Look first (changes nothing)
    ./ssh-key-rotate.sh inventory
  Lists every key (type, size, fingerprint, whether its private key has a passphrase and a verdict), the Host names in your ssh config
  and the ssh-agent state.  Saves a report as ~/ssh-inventory-YYYYMMDD.txt (no keys or passphrases in it; it lists your Host names).
  Keep it: the fingerprints tell which old key is on which server.  Also check by hand: PuTTY/Pageant keys (.ppk files, saved
  sessions) and keys used for GitHub, GitLab or other Git hosts.  "unknown" for the passphrase usually means the key file permissions
  are too open: chmod 600 the file and run it again.

STEP 2  Make the new key
    ./ssh-key-rotate.sh newkey
  ssh-keygen asks for a passphrase twice: TYPE ONE.  Pressing Enter gives a key anyone who copies the file can use; the script checks
  this and deletes such a key again.  The key is ~/.ssh/id_ed25519 (the .pub file is the public half and safe to share).  Never copy
  the private key to another machine: each machine gets its own key.
  So that you type the passphrase once per session, not at every login, add this line to the END of ~/.bash_profile (once):
      if [[ $- == *i* ]] && type keychain >/dev/null 2>&1; then eval "$(keychain --eval --quiet --agents ssh id_ed25519)"; fi
  then open a new Cygwin terminal and type the passphrase when asked.  (The agent lives in Cygwin, needs no rights, and is gone at logout.)

STEP 3  Put the new PUBLIC key on each server
    ./ssh-key-rotate.sh deploy USER@HOST
  You log in the way you do today (old key, password, or code).  The script backs up the server's ~/.ssh/authorized_keys into
  ~/.ssh/BAK there (3 newest kept), adds the new line, and leaves every existing line alone.  Run it again any time: it never adds a
  second copy.  It is for Linux/Unix servers.
  * THE WEBHOST (your web hosting account: its login name @ its host name) asks for a one-time token as you log in.  Add -t so ssh has a
    terminal for the prompt:
        ./ssh-key-rotate.sh deploy WEBHOST-LOGIN@WEBHOST-NAME -t
    If that does not work, do it by hand: log in as you do today, then run on the webhost
        cd ~/.ssh && mkdir -p BAK && cp -p authorized_keys BAK/authorized_keys.bak-$(date +%Y%m%d-%H%M%S)
        echo 'PASTE THE ONE LINE FROM id_ed25519.pub HERE' >> authorized_keys
    (cat ~/.ssh/id_ed25519.pub on the laptop shows the line).  Do NOT delete any other line there: see step 5.
  * A Windows server (OpenSSH for Windows) keeps keys elsewhere (C:\Users\NAME\.ssh\authorized_keys, or for administrators
    C:\ProgramData\ssh\administrators_authorized_keys): add the line by hand.
  * Appliances, network gear, cloud consoles, GitHub/GitLab: add the .pub line on their own "SSH keys" page.

STEP 4  Test, server by server
    ./ssh-key-rotate.sh test USER@HOST
  It logs in with ONLY the new key and prints NEW-KEY-OK, then PASS.  If the host asks for a password or code, or the key is not in the
  agent, add --interactive.  FAIL means: leave the old key where it is, and find out why (ssh -v).
  Then try your normal way in (ssh HOST) once.

STEP 5  Retire the old key on a server (only after step 4 passed on that server, and only that server)
  Find the old key's fingerprint: ssh-keygen -l -f ~/.ssh/id_rsa.pub   (inventory shows it too).  On the server:
      cd ~/.ssh && cp -p authorized_keys BAK/authorized_keys.bak-$(date +%Y%m%d-%H%M%S)
      ssh-keygen -l -f authorized_keys        (every line with its fingerprint: find the old one)
  then delete that ONE line with an editor (nano/vi), keeping the new one, and run test again from a NEW window before closing the one
  you are logged in on.
  * THE WEBHOST is shared with the home machines.  Its authorized_keys also holds keys that are NOT this laptop's (the home laptop's own
    old key, a key put there by the hosting provider, an old DSA key).  Remove nothing there that you cannot match to THIS laptop by
    fingerprint (compare with the inventory report); when in doubt leave it and ask.

STEP 6  Last
  Move (do not delete yet) the old private key into ~/.ssh/OLD and keep it a few weeks in case a forgotten server still needs it.  Do the
  same for old .ppk files in PuTTY/Pageant.  Delete only when nothing complained.

Passphrases: use a long one that you use nowhere else (a secrets manager is fine).  Nothing in this folder stores one.
The ssh folder, the report and the keys stay on the work laptop.  This repo is PUBLIC: never put a key, a host list or a report in it.

Troubleshooting
  "Permissions ... are too open" / passphrase "unknown"   chmod 600 ~/.ssh/KEYFILE (and chmod 700 ~/.ssh).
  test says FAIL but deploy said added   the key may not be in the agent (ssh-add ~/.ssh/id_ed25519), or the server's sshd looks elsewhere
                                          for keys, or the account has a forced command / token step: use --interactive.
  ssh: Could not open a connection to your authentication agent   no agent yet: open a NEW Cygwin terminal after editing ~/.bash_profile.
  The webhost closes the connection   too many stuck sessions from this IP (close old windows first), or the provider blocked the IP.  The
                                          provider's Unban Center (client area; own login, CAPTCHA and code) says whether the IP is banned.
                                          A stuck Cygwin process that kill cannot stop: use pskill (Sysinternals) if you have it, or end it in Task Manager.
