#!/bin/bash
# Removes your personal accounts, credentials, and data from a Mac before you
# hand it back. Company-managed things stay as they are: MDM profiles, system
# logs, and work apps that aren't listed below.
#
#   ./uninstall.sh           dry run: the disconnect checklist, backup checks, and
#                            everything that would be removed (changes nothing)
#   ./uninstall.sh --remove  same, then asks about each checklist item, then
#                            removes group by group after asking (the default) or
#                            everything listed after one typed confirmation
#
# Your data is moved or backed up first; the backup checks say what isn't yet.

# Homebrew casks with personal data. brew uninstall --zap removes the app and the
# data folders Homebrew knows about. Only installed ones are listed or removed.
# Each list can be overridden from the environment (set it to "" to skip).
MESSAGING_CASKS=${MESSAGING_CASKS-"pulse-sms signal slack discord whatsapp telegram zoom"}
KEYBASE_CASKS=${KEYBASE_CASKS-"keybase"}
BROWSER_CASKS=${BROWSER_CASKS-"firefox google-chrome brave-browser arc"}
PERSONAL_CASKS=${PERSONAL_CASKS-"spotify calibre yacreader obsidian cursor claude plex plexamp pocket-casts todoist-app evernote thunderbird dbeaver-community jumpcut flux-app"}
ONEPASSWORD_CASKS=${ONEPASSWORD_CASKS-"1password 1password-cli"}
# Apps installed outside Homebrew, removed with their data by bundle ID
PERSONAL_APPS=${PERSONAL_APPS-"Scribe"}
# Electron apps keep the key to their local data in the login keychain as
# "<name> Safe Storage", which zap leaves behind. Work apps aren't listed.
SAFE_STORAGE_APPS=${SAFE_STORAGE_APPS-"Slack Signal discord Zoom Chrome obsidian Todoist Claude Cursor"}
# Hand-made credential and config files that logging in again doesn't recreate.
# The backup check flags any that SITE_FILES doesn't create from 1Password.
SITE_FILE_CANDIDATES=${SITE_FILE_CANDIDATES-"$HOME/.netrc $HOME/.npmrc $HOME/.m2/settings.xml $HOME/.aws/config $HOME/.databrickscfg $HOME/.mark.toml"}

MODE=dry-run
[ "$1" = --remove ] && MODE=remove
# With --remove: empty asks before each group, "preview" lists everything that
# will be removed, and "yes" removes it without asking
AUTO=
REMOVED=()
# Every path already listed in a group, so later groups skip it
LISTED=()
# The step 1 lines shown, for asking about each one
CHECKS=()

if [ "$(uname -s)" != Darwin ]; then
  echo "This script is for macOS."
  exit 1
fi

bold() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }
# Paths print with ~ in place of $HOME. The ~ is a variable because bash 5
# tilde-expands a literal one in the replacement, which puts $HOME back.
short() {
  local tilde='~'
  printf '%s' "${1/#$HOME/$tilde}"
}

# Asks before something destructive; the default is no
confirm() {
  local reply
  read -r -p "  $1 [y/N] " reply
  [[ $reply =~ ^[Yy]$ ]]
}

site_var() {
  zsh -c "source ~/.site 2>/dev/null; print -r -- \$$1" 2>/dev/null
}

# --- Groups ----------------------------------------------------------------
# group "<name>" "<hint>", then add_* calls, then end_group lists the group and,
# with --remove, removes it after you confirm.

group() { GROUP=$1; GROUP_HINT=$2; PATHS=(); CASKS=(); KEYCHAIN=(); }

add_path() {
  [ -e "$1" ] || [ -L "$1" ] || return 0
  local p
  for p in "${LISTED[@]}"; do
    [ "$p" = "$1" ] && return 0
    [[ $1 == "$p"/* ]] && return 0
  done
  PATHS+=("$1")
  LISTED+=("$1")
}

add_casks() {
  local c
  for c in "$@"; do
    brew list --cask "$c" > /dev/null 2>&1 && CASKS+=("$c")
  done
}

# An app installed outside Homebrew, and its data by name and bundle ID
add_app() {
  local app="/Applications/$1.app" bid p
  [ -d "$app" ] || return 0
  bid=$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null)
  add_path "$app"
  add_path ~/Library/Application\ Support/"$1"
  [ -n "$bid" ] || return 0
  for p in ~/Library/{Application\ Support,Caches,Containers,HTTPStorages,WebKit,Logs}/"$bid" \
    ~/Library/Preferences/"$bid".plist ~/Library/Saved\ Application\ State/"$bid".savedState; do
    add_path "$p"
  done
}

# Data a cask's zap misses, by bundle ID prefix: updater (ShipIt) caches, helper
# and per-host preferences
add_bundle_leftovers() {
  local p
  for p in ~/Library/{Caches,HTTPStorages,WebKit}/"$1"* ~/Library/Preferences/"$1"*.plist \
    ~/Library/Preferences/ByHost/"$1"*.plist; do
    add_path "$p"
  done
}

# A login keychain item, by service name
add_keychain() {
  security find-generic-password -s "$1" > /dev/null 2>&1 && KEYCHAIN+=("$1")
}

end_group() {
  local p c k size
  [ ${#PATHS[@]} -eq 0 ] && [ ${#CASKS[@]} -eq 0 ] && [ ${#KEYCHAIN[@]} -eq 0 ] && return 0
  bold "$GROUP"
  [ -n "$GROUP_HINT" ] && note "$GROUP_HINT"
  for c in "${CASKS[@]}"; do note "brew uninstall --zap $c   (app and its data)"; done
  for k in "${KEYCHAIN[@]}"; do note "keychain	$k"; done
  for p in "${PATHS[@]}"; do
    size=$(du -sh "$p" 2>/dev/null | cut -f1)
    if [ -n "$size" ]; then
      note "$size	$(short "$p")"
    else
      note "?	$(short "$p")   (protected by macOS; may need Full Disk Access)"
    fi
  done
  [ "$MODE" = remove ] || return 0
  if [ "$AUTO" != yes ]; then
    confirm "Remove $GROUP?" || { note "Kept."; return 0; }
  fi
  for c in "${CASKS[@]}"; do
    brew uninstall --cask --zap --force "$c" || note "brew could not remove $c"
  done
  for p in "${PATHS[@]}"; do
    command rm -rf "$p" 2>/dev/null || note "Could not remove $(short "$p") (Full Disk Access or admin rights may be needed)"
  done
  # An app can have more than one item with the same name
  for k in "${KEYCHAIN[@]}"; do
    while security delete-generic-password -s "$k" > /dev/null 2>&1; do :; done
  done
  REMOVED+=("$GROUP")
}

# --- 1. Disconnect this Mac ------------------------------------------------
# Server-side, so deleting files isn't enough: each service lists this Mac as a
# device until it's removed there. These stay manual.

# A checklist line, shown only when the app is installed (always, with app "")
item() {
  local app=$1
  shift
  [ -z "$app" ] || [ -d "/Applications/$app.app" ] || return 0
  note "[ ] $*"
  CHECKS+=("$*")
}

# With --remove, asks about each step 1 line in turn; stops at the first one not done
walk_checklist() {
  local i
  bold "Step 1, one item at a time"
  for i in "${!CHECKS[@]}"; do
    note "$((i + 1))/${#CHECKS[@]}  ${CHECKS[$i]}"
    confirm "Done?" || return 1
  done
}

checklist() {
  local kb
  bold "1. Disconnect this Mac (by hand, before removing anything)"
  note "For each linked device, check from another device that this Mac is gone, not just signed out here."
  item "" "Apple ID: System Settings > your name > Sign Out (also turns off Find My and Activation Lock); when asked, don't keep a copy of iCloud data on this Mac"
  item "" "Internet Accounts: remove personal accounts (calendar, mail, contacts); verify on each account's security page (Google: Security > Your devices) that this Mac is gone"
  item "" "Mail: revoke any app passwords created for this Mac (for Google: myaccount.google.com/apppasswords)"
  kb=$(keybase status -j 2>/dev/null | jq -r '.Device.name // empty' 2>/dev/null)
  item Keybase "Keybase: keybase deprovision revokes this device${kb:+ ($kb)} and deletes its keys; verify with keybase device list on another device"
  item Signal "Signal: on your phone, Settings > Linked devices > remove this Mac; verify it's no longer listed"
  item "Pulse SMS" "Pulse SMS: on your phone, remove this Mac from the paired devices; verify it's no longer listed"
  item Discord "Discord: User Settings > Devices > log out this Mac; verify from your phone that it's gone from Devices"
  item Slack "Slack: sign out of each personal workspace; on slack.com, Account settings > Sign out all other sessions"
  item Todoist "Todoist: sign out; changing your password from another device ends every other session"
  item "Google Chrome" "Chrome: sign out; Google Account > Security > Your devices > sign out of this Mac"
  item "Visual Studio Code" "VS Code: Accounts menu > turn off Settings Sync, then sign out of your personal GitHub account"
  item Firefox "Firefox: sign out of Sync; accounts.firefox.com > Connected services > disconnect this Mac"
  item Scribe "Scribe: sign out of any account it uses"
  item DBeaver "DBeaver: saved connection passwords stay local, so change any shared database password it held"
  item "" "Tailscale: tailscale logout, then remove the machine in the admin console"
  item "" "VPNs: remove personal Tunnelblick, WireGuard, and NordVPN profiles"
  item "" "CLI logins: gh auth logout; gcloud auth revoke --all; aws sso logout; docker logout <registry>"
  item "" "Keychain Access: delete personal items in the login keychain (website passwords, home Wi-Fi)"
  item "" "System Settings: delete your Touch ID fingerprints, personal Bluetooth devices, and Wi-Fi networks"
  item "" "Messages: Settings > iMessage > Sign Out"
  item "" "Safari: History > Clear History (all history); its data needs Full Disk Access to delete"
  item "" "1Password: sign out and remove your accounts last, after the backup checks below pass"
}

# --- 2. Backup checks ------------------------------------------------------
# Read-only. Each line says whether something is safe to remove or what to do first.

ssh_private_keys() {
  local f
  for f in ~/.ssh/*; do
    [ -f "$f" ] || continue
    case "$f" in *.pub|*/known_hosts*|*/config*|*/authorized_keys) continue ;; esac
    grep -q -- '-----BEGIN' "$f" 2>/dev/null && printf '%s\n' "$f"
  done
}

# True when SITE_FILES creates $1 from 1Password
in_site_files() {
  local entry dest
  for entry in $(site_var SITE_FILES); do
    dest=${entry#*:}
    [ "${dest/#\~/$HOME}" = "$1" ] && return 0
  done
  return 1
}

# 1Password holds a key when its agent offers it or SITE_FILES creates it
ssh_key_backed_up() {
  local key=$1 fp
  fp=$(ssh-keygen -lf "$key.pub" 2>/dev/null || ssh-keygen -lf "$key" 2>/dev/null)
  fp=$(awk '{print $2}' <<< "$fp")
  if [ -n "$fp" ] && [ -S ~/.1password/agent.sock ] \
    && SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -l 2>/dev/null | grep -qF "$fp"; then
    return 0
  fi
  in_site_files "$key"
}

backup_checks() {
  local key f repo vault n why reasons vm cfg changed

  bold "2. Backup checks"

  echo "  SSH keys"
  while read -r key; do
    [ -n "$key" ] || continue
    if ssh_key_backed_up "$key"; then
      note "  ok       $(short "$key") is in 1Password"
    else
      note "  BACKUP   $(short "$key"): op document create $(short "$key") --title <name> --vault <vault>"
    fi
  done < <(ssh_private_keys)

  echo "  Credential and config files"
  n=0
  for f in $SITE_FILE_CANDIDATES; do
    [ -f "$f" ] || continue
    n=$((n + 1))
    if in_site_files "$f"; then
      note "  ok       $(short "$f") is created from 1Password (SITE_FILES)"
    else
      note "  BACKUP   $(short "$f"): replace its secrets with op:// references, op document create it, and add it to SITE_FILES"
    fi
  done
  [ $n -eq 0 ] && note "  ok       none found"

  echo "  GPG"
  n=$(gpg --list-secret-keys --with-colons 2>/dev/null | grep -c '^sec')
  if [ "${n:-0}" -gt 0 ]; then
    note "  BACKUP   $n secret key(s). Export to 1Password, then import on the new Mac:"
    note "           gpg --export-secret-keys --armor | op document create - --title gpg_secret_keys --file-name secret.asc --vault <vault>"
    note "           gpg --export-ownertrust | op document create - --title gpg_ownertrust --file-name ownertrust.txt --vault <vault>"
    note "           new Mac: op document get gpg_secret_keys | gpg --import; op document get gpg_ownertrust | gpg --import-ownertrust"
  else
    note "  ok       no secret keys"
  fi

  echo "  Obsidian"
  vault=$(site_var OBSIDIAN_VAULT)
  vault=${vault/#\~/$HOME}
  if [ -z "$vault" ] || [ ! -d "$vault" ]; then
    note "  ok       no vault found (OBSIDIAN_VAULT in ~/.site)"
  elif git -C "$vault" rev-parse --git-dir > /dev/null 2>&1; then
    if [ -n "$(git -C "$vault" status --porcelain)" ] || [ -n "$(git -C "$vault" log --branches --not --remotes --oneline)" ]; then
      note "  BACKUP   $(short "$vault") has uncommitted or unpushed changes"
    else
      note "  ok       $(short "$vault") is committed and pushed"
    fi
  else
    note "  CHECK    $(short "$vault"): open Obsidian and confirm Sync shows everything synced"
  fi

  echo "  Git repos with work that exists only on this Mac"
  n=0
  while read -r repo; do
    repo=${repo%/.git}
    why=()
    if [ -z "$(git -C "$repo" remote 2>/dev/null)" ]; then
      why+=("no remote")
    else
      [ -n "$(git -C "$repo" log --branches --not --remotes --oneline 2>/dev/null | head -1)" ] && why+=("unpushed commits")
    fi
    [ -n "$(git -C "$repo" status --porcelain 2>/dev/null | head -1)" ] && why+=("uncommitted changes")
    [ -n "$(git -C "$repo" stash list 2>/dev/null | head -1)" ] && why+=("stashes")
    if [ ${#why[@]} -gt 0 ]; then
      reasons=$(printf '%s, ' "${why[@]}")
      note "  BACKUP   $(short "$repo"): ${reasons%, }"
      n=$((n + 1))
    fi
  done < <(find ~/src ~/dotfiles -maxdepth 4 -name .git -type d -prune 2>/dev/null)
  [ $n -eq 0 ] && note "  ok       everything is committed and pushed"

  if command -v VBoxManage > /dev/null; then
    echo "  VirtualBox VMs"
    n=0
    while read -r vm; do
      [ -n "$vm" ] || continue
      cfg=$(VBoxManage showvminfo "$vm" --machinereadable 2>/dev/null | sed -n 's/^CfgFile="\(.*\)"$/\1/p')
      changed=$(stat -f %Sm -t %Y-%m-%d "$(dirname "$cfg")" 2>/dev/null)
      note "  CHECK    $vm (last changed ${changed:-unknown}): copy off anything you still need"
      n=$((n + 1))
    done < <(VBoxManage list vms 2>/dev/null | sed -n 's/^"\(.*\)" {.*}$/\1/p')
    [ $n -eq 0 ] && note "  ok       no VMs"
  fi

  echo "  Personal files"
  for d in ~/Downloads ~/Desktop ~/Documents ~/Pictures; do
    [ -d "$d" ] || continue
    n=$(find "$d" -mindepth 1 -maxdepth 1 ! -name '.*' 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" -gt 0 ] && note "  MOVE     $(short "$d"): $n item(s); move anything personal to your own storage"
  done

  echo "  Claude"
  [ -d ~/.claude ] && note "  CHECK    ~/.claude holds session transcripts and memory; save anything worth keeping to Obsidian"
}

# --- 3. Removal ------------------------------------------------------------

removal() {
  local key entry dest

  local how
  case "$MODE/$AUTO" in
    remove/yes) how='removing everything listed' ;;
    */preview) how='everything below will be removed' ;;
    remove/*) how='asks before each group' ;;
    *) how='dry run; run with --remove to remove' ;;
  esac
  bold "3. Removal ($how)"

  group "Messaging apps" "Unlink them on your phone first (step 1)"
  read -ra casks <<< "$MESSAGING_CASKS"; add_casks "${casks[@]}"
  add_path ~/Library/Messages
  for bid in org.whispersystems.signal-desktop com.hnc.Discord com.tinyspeck.slackmacgap xyz.klinker.messenger; do
    add_bundle_leftovers "$bid"
  done
  add_path ~/Library/Application%20Support/discord
  add_path ~/Library/Logs/Pulse\ SMS
  end_group

  group "Keybase" "Run keybase deprovision first (step 1)"
  read -ra casks <<< "$KEYBASE_CASKS"; add_casks "${casks[@]}"
  add_path ~/Library/Application\ Support/Keybase
  add_path ~/Library/Caches/Keybase
  add_path ~/Library/Group\ Containers/keybase
  for p in ~/Library/Logs/keybase.*; do add_path "$p"; done
  end_group

  group "Browsers" "All profiles: history, cookies, saved logins, extensions"
  read -ra casks <<< "$BROWSER_CASKS"; add_casks "${casks[@]}"
  add_path ~/Library/Application\ Support/Firefox
  add_path ~/Library/Caches/Firefox
  add_path ~/Library/Application\ Support/Google/Chrome
  add_path ~/Library/Caches/Google/Chrome
  add_path ~/Library/Safari
  # Google's updater and usage reporting outlive Chrome's zap
  add_bundle_leftovers com.google.GoogleUpdater
  add_bundle_leftovers com.google.gmp.measurement
  add_path ~/Library/LaunchAgents/com.google.GoogleUpdater.wake.plist
  add_path ~/Library/Application\ Support/google-heartbeat-storage
  end_group

  group "Personal apps"
  read -ra casks <<< "$PERSONAL_CASKS"; add_casks "${casks[@]}"
  for app in $PERSONAL_APPS; do add_app "$app"; done
  add_path ~/Calibre\ Library
  add_bundle_leftovers com.todoist.mac.Todoist
  add_path ~/Library/Caches/todoist-updater
  # Jumpcut's clipboard history; its zap removes only the preferences
  add_path ~/Library/Application\ Support/Jumpcut
  end_group

  group "Apple Mail" "Remove the accounts in Internet Accounts first (step 1)"
  for p in ~/Library/Mail ~/Library/Containers/com.apple.mail ~/Library/Containers/com.apple.MailServiceAgent \
    ~/Library/Group\ Containers/group.com.apple.mail; do
    add_path "$p"
  done
  end_group

  group "Apple apps" "What's stored on this Mac only: journal entries, voice memos, notes, reminders, shortcuts, contacts, calendars"
  for p in ~/Library/Group\ Containers/group.com.apple.journal ~/Library/Containers/com.apple.journal \
    ~/Library/Containers/com.apple.Journal ~/Library/Group\ Containers/group.com.apple.VoiceMemos.shared \
    ~/Library/Containers/com.apple.VoiceMemos ~/Library/Group\ Containers/group.com.apple.notes \
    ~/Library/Containers/com.apple.Notes ~/Library/Group\ Containers/group.com.apple.reminders ~/Library/Reminders \
    ~/Library/Shortcuts ~/Library/Group\ Containers/group.com.apple.shortcuts \
    ~/Library/Application\ Support/AddressBook ~/Library/Calendars ~/Library/Containers/com.apple.iCal; do
    add_path "$p"
  done
  end_group

  local vault
  vault=$(site_var OBSIDIAN_VAULT)
  vault=${vault/#\~/$HOME}
  group "Obsidian vault" "Only after the backup check shows it synced or pushed"
  [ -n "$vault" ] && add_path "$vault"
  end_group

  group "SSH keys in 1Password, and per-site ssh config" "Public keys, known_hosts, and the dotfiles ssh config stay"
  while read -r key; do
    [ -n "$key" ] && ssh_key_backed_up "$key" && add_path "$key"
  done < <(ssh_private_keys)
  add_path ~/.ssh/config.d
  add_path ~/.ssh/config.user
  add_path ~/.ssh/config.user.bak
  end_group

  group "SSH keys NOT in 1Password" "Back these up first if you need them (step 2)"
  while read -r key; do
    [ -n "$key" ] && ! ssh_key_backed_up "$key" && add_path "$key"
  done < <(ssh_private_keys)
  add_path ~/.ssh/old
  end_group

  group "GPG" "Export your secret keys first if step 2 lists any"
  add_path ~/.gnupg
  end_group

  group "Credentials and site files" "Cloud logins, tokens, and the files created from 1Password"
  for p in ~/.aws ~/.config/gcloud ~/.kube ~/.azure ~/.config/gh ~/.netrc ~/.npmrc \
    ~/.docker/config.json ~/.config/op ~/.gitconfig.user ~/.git-credentials ~/.config/1Password \
    $SITE_FILE_CANDIDATES; do
    add_path "$p"
  done
  for entry in $(site_var SITE_FILES); do
    dest=${entry#*:}
    add_path "${dest/#\~/$HOME}"
  done
  add_path ~/.site
  end_group

  group "Source code in ~/src" "Only after step 2 shows nothing exists only here; ~/dotfiles is public and can stay"
  add_path ~/src
  end_group

  group "Claude and AI tools" "Transcripts, memory, settings, logins, and local models"
  for p in ~/.claude ~/.claude.json ~/.claude.json.backup ~/.cursor ~/.codex \
    ~/Library/Application\ Support/Claude ~/Library/Application\ Support/Cursor; do
    add_path "$p"
  done
  # Ollama: models, its ollama.com account key, and the app; the launch agent is
  # left from a Homebrew install
  add_app Ollama
  add_path ~/.ollama
  add_path ~/Library/LaunchAgents/homebrew.mxcl.ollama.plist
  # Claude desktop's updater cache and per-host preferences
  add_bundle_leftovers com.anthropic.claudefordesktop
  end_group

  group "Shell and tool history"
  for p in ~/.zsh_history ~/.bash_history ~/.zsh_sessions ~/.bash_sessions ~/.viminfo \
    ~/.python_history ~/.psql_history ~/.mysql_history ~/.lesshst ~/.node_repl_history \
    ~/.local/share/nvim/shada ~/.wget-hsts; do
    add_path "$p"
  done
  end_group

  for d in ~/Downloads ~/Desktop ~/Documents ~/Pictures; do
    group "Contents of $(short "$d")" "Move anything personal elsewhere first (step 2)"
    while IFS= read -r -d '' p; do add_path "$p"; done \
      < <(find "$d" -mindepth 1 -maxdepth 1 ! -name '.localized' -print0 2>/dev/null)
    end_group
  done

  group "Keychain items" "Keys to the local data of the apps above; work apps' items stay"
  for app in $SAFE_STORAGE_APPS; do add_keychain "$app Safe Storage"; done
  end_group

  group "1Password" "Last: sign out and remove your accounts in the app first (step 1)"
  read -ra casks <<< "$ONEPASSWORD_CASKS"; add_casks "${casks[@]}"
  add_path ~/Library/Group\ Containers/2BUA8C4S2C.com.1password
  add_path ~/.1password
  end_group

  # Last, since this script lives in ~/dotfiles. The links into it go too, so the
  # shell, git, and ssh fall back to their defaults instead of following them to
  # nothing; ssh won't start with a dangling ~/.ssh/config.
  group "Dotfiles" "Last: push anything step 2 flagged in ~/dotfiles first"
  while IFS= read -r -d '' p; do add_path "$p"; done \
    < <(find ~ -maxdepth 4 -type l -lname "$HOME/dotfiles/*" -not -path "$HOME/dotfiles/*" -not -path "$HOME/Library/*" -print0 2>/dev/null)
  add_path ~/dotfiles
  end_group
}

# Asks whether to remove group by group (the default) or everything at once. For
# everything at once, lists it all first and needs "remove" typed to go ahead.
choose_mode() {
  local reply
  bold "How to remove"
  read -r -p "  Ask before each group (i), or remove everything listed without asking (a)? [I/a] " reply
  [[ $reply =~ ^[Aa]$ ]] || return 0
  MODE=dry-run
  AUTO=preview
  removal
  MODE=remove
  echo
  read -r -p "  Type remove to remove everything listed above: " reply
  if [ "$reply" != remove ]; then
    note "Nothing removed."
    exit 0
  fi
  AUTO=yes
  LISTED=()
}

checklist
backup_checks

# Some disconnects happen inside the app, so they have to come before removal
if [ "$MODE" = remove ]; then
  if ! walk_checklist; then
    note "Nothing removed. Finish step 1, then run ./uninstall.sh --remove again."
    exit 0
  fi
  choose_mode
fi

removal

if [ "$MODE" = remove ]; then
  bold "Removed"
  if [ ${#REMOVED[@]} -eq 0 ]; then note "Nothing."; fi
  for g in "${REMOVED[@]}"; do note "$g"; done
  note "Finish the step 1 items that are still open, then empty the Trash."
fi
