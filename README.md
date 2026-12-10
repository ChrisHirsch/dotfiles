# My dotfiles

## Requirements

* MacOS or Ubuntu
* Git
* root access

## Installation

Walk through to install and configure a new MacOS or Linux box

These scripts are idempotent, meaning they can be run again and won't break anything. So if you encounter an error, please fix, it and re-run the install. Once you have it working, feel free to submit a PR.

### Install Brew

Browse to https://brew.sh/ and install brew or 

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Run the eval command to get brew in your path

```bash
eval "$(/opt/homebrew/bin/brew shellenv)"
```

The installer also installs Brew, but install Ghostty first and run the installer from it, so the prompt and fonts are set up in the terminal you'll use.

### Install Ghostty

```bash
brew install --cask ghostty
```

### Install script

Run the install script from Ghostty

```bash
# Clone this repo into your home directory
cd ~
git clone https://github.com/chrishirsch/dotfiles.git
# Run the install script
cd dotfiles/install
./install.sh
```

The install script links the powerlevel10k config from this repo. To change the prompt, open a new terminal and run `p10k configure`.

Each run is logged to `~/dotfiles-install-<date>.log`. Read it with `less -R`.

### Moving to a new Mac

Some files hold settings for one machine and stay out of this repo. Before running the install script:

1. Make sure the machine's site document exists in 1Password (see [Site settings](#site-settings-site)). The install script creates `~/.site` and the site's other files from it.
2. Clone the private Claude config repo, and list it in `CLAUDE_EXTRA_DIRS` in the site document (see [Claude Code](#claude-code)).

During the install script:

* after `brew bundle`, the script signs in to 1Password if needed (Touch ID with the app's CLI integration, or your password for an account added with `op account add`), then asks which site document to use
* the macOS step applies the system preferences in `macos/defaults.sh` (hidden files and extensions in Finder, fast key repeat with no accent menu, reversed scrolling, dark mode, no smart quotes or autocorrect, screenshots to `~/Downloads`, a 24 hour clock), rebuilds the Dock, fixes the Mission Control settings that would otherwise reorder spaces or stack windows by app, and sets the system keyboard shortcuts
* the keyboard shortcuts step waits while you add 9 desktops in Mission Control, sets Cmd-1..9 to switch between them, and stages `rectangle/RectangleConfig.json` for Rectangle to import on its next launch

Log out and back in afterwards so every setting takes effect.

### Handing a Mac back

`install/uninstall.sh` removes your personal accounts, credentials, and data before you return a Mac. Company-managed things stay as they are: MDM profiles, system logs, and work apps it doesn't list.

```bash
~/dotfiles/install/uninstall.sh            # dry run: changes nothing
~/dotfiles/install/uninstall.sh --remove   # removes, after the questions below
```

It runs in three steps:

1. A checklist of what to disconnect by hand, since deleting files doesn't take this Mac off a service's device list: Apple ID, Internet Accounts, and each installed app such as Keybase, Signal, Slack, and Chrome, with how to verify it's gone, then 1Password last. With `--remove`, the script then asks about each item and stops at the first one that isn't done.
2. Backup checks, which change nothing:
   * SSH keys that aren't in 1Password
   * GPG secret keys, with the commands to export them to 1Password
   * an Obsidian vault with unpushed changes
   * git repos with work that exists only on this Mac
   * personal files in Downloads, Desktop, Documents, and Pictures
3. Removal, in groups: messaging apps, Keybase, browsers, personal apps, Mail and other Apple apps' local data, the Obsidian vault, SSH keys, GPG, credentials and site files, `~/src`, Claude and other AI tools, shell history, your folders, keychain keys of removed apps, 1Password, and last `~/dotfiles` with every link into it. Homebrew apps are removed with `brew uninstall --zap`, plus what their zap leaves behind. With `--remove`, it asks whether to confirm each group (the default) or remove everything listed after you type `remove`. Every yes/no prompt defaults to no.

Re-running is safe: each run lists only what's still there. The app lists are at the top of the script. Mail, Messages, Safari, Apple apps' data, and 1Password's data are protected by macOS, so removing them needs Full Disk Access for your terminal.

### Ghostty

The config is `ghostty/config`, linked to `~/.config/ghostty/config`. Ghostty includes the Nerd Font symbols p10k uses, so no font install is needed.

* Run `p10k configure` (if not already prompted)
* If things don't look right, re-run install.sh and/or `p10k configure`

### OBS

`obs/` holds the OBS scene collections and profiles. After changing them in OBS, quit OBS, run `obs-save`, and commit what it changed. It stores paths under your home folder as `@HOME@`, and leaves out each profile's `service.json`, which holds the stream key.

The `obs_settings` step of the install script copies them into `~/Library/Application Support/obs-studio/basic/`, skipping any collection or profile OBS already has. Run the install script before opening OBS for the first time; otherwise move OBS's default `Untitled` collection and profile aside and re-run it.

Not restored, so redo these by hand:

* Pick the camera again in the video capture source; OBS stores it by device ID.
* Install the background removal plugin (`obs-backgroundremoval`) from its releases page.
* Set the obs-websocket password, if something connects to OBS (Tools > WebSocket Server Settings).

### ohmyzsh

If you see
` zsh compinit: insecure directories, run compaudit for list.
Ignore insecure directories and continue [y] or abort compinit [n]?`

You will need to run compaudit and note that there is a directory with incorrect permissions. Fix this by:

```bash
compaudit | xargs chmod g-w
```

and validate its working again by opening a new Ghostty window with no errors.

## Setting up Visual Studio Code

### Repeating Keys on OSX

The macOS step of the install script turns off press-and-hold accents (`ApplePressAndHoldEnabled`) in `macos/defaults.sh`, so held keys repeat in vi mode.

### Settings

`vscode/settings.json` and `vscode/keybindings.json` are linked into VS Code's user folder (`~/Library/Application Support/Code/User` on macOS, `~/.config/Code/User` on Linux), so changes made in VS Code show up as git diffs here. The repo is public: keep work-specific settings, such as Snyk folders or per-project env vars, in that project's `.vscode/settings.json`.

If you use VS Code's built-in Settings Sync, turn off Settings and Keybindings in it so it doesn't fight the links.

### Extensions

Extensions are `vscode` entries in the `Brewfile`, so `brew bundle` installs them. List the current ones with `code --list-extensions`. To retire one everywhere, remove it from the `Brewfile` and add it to the uninstall list in the `editors` step of `install/install.sh`; the next install run removes it.

### Git

For the most part, git is ready to go from the installer. Settings for one site, like your work email, credential helpers, and commit signing, go in `~/.gitconfig.user`. Keep it in 1Password and list it in the site's `SITE_FILES` (for example `acme_gitconfig:~/.gitconfig.user`) so the installer creates it; without one, the installer asks for your email and writes a minimal file. For example:

```bash
[user]
        name = Chris Hirsch
        email = chris.hirsch@somerandomcompany.com

[credential]
        helper = cache --timeout 2592000
        helper =
        helper = /usr/local/share/gcm-core/git-credential-manager
        guiPrompt = false

[commit]
        gpgSign = true

[credential "https://dev.azure.com"]
        useHttpPath = true
```

This will override any more general config in ~/.gitconfig 

### Obsidian inbox

The vault's note templates file each note themselves, through `Templates/data/data_dirs.json`, which maps a note type to a folder with `<JOB>` standing in for the client. A machine that syncs only part of the vault has no folder to write to, so the template leaves the note in `INBOX/` instead of creating a folder that syncs nowhere. Nothing about the other clients appears on that machine.

`bin/vault-inbox` files those notes once they reach a machine with the whole vault, using the same map:

```bash
vault-inbox           # what would move, and what cannot be routed
vault-inbox --move    # move them
vault-inbox --move --force   # overwrite a note of the same name at the destination
```

It reads each note's frontmatter: the job from `job:`, the note type from `type:` or the first tag that names one. A dated type goes under `YYYY/MM` taken from the note's own `date:`, so a note filed late lands in the month it was written. Anything it cannot route stays in `INBOX/` and is listed with the reason, and it refuses to overwrite without `--force`.

Run it yourself rather than on a timer: nothing moves while a note is still being written, and a note can only be filed on a machine that holds the folder it belongs in. `OBSIDIAN_VAULT` sets the vault, defaulting to `~/Second Brain`.

### PR tracking

`bin/pr-state-record` and `bin/pr-status` keep track of the pull requests you open, grouped by ticket.

* `pr-state-record <pr-url> [--ticket ABC-1234] [--title "Ticket title"] [--desc "Row description"]` records a PR in `~/.local/state/pr/<TICKET>.md`, one file per ticket and one table row per PR. Re-running it for the same PR updates the row.
* `pr-status` shows the review and merge status of every open PR, from one GitHub GraphQL query. Open PRs carry badges for draft, merge conflicts, behind base, CI failing or pending, and unresolved review threads. `--comments` lists each unresolved thread under its PR. `pr-status --all` includes merged and closed PRs, and `--since YYYY-MM-DD` includes those merged or closed on or after the date. `--markdown` prints "Merged / closed" and "Open" sections without colors, with the unresolved threads, for pasting into notes such as a standup; ticket keys matching `PR_TICKET_PATTERN` become Obsidian `[[wikilinks]]`. Each run refreshes the state files and moves a ticket's file to `~/.local/state/pr/archive/` once all its PRs are merged or closed and the newest one closed more than `PR_EXPIRE_DAYS` (default 14) days ago.

The ticket settings live in `~/.site` (see [Site settings](#site-settings-site)). Without `PR_TICKET_PATTERN`, PRs go to the `housekeeping` ticket unless you pass `--ticket`.

### Managed Macs

`bin/mdm-report` prints what the management and security agents on a Mac are doing and what they cost. It is read-only: it runs status and listing commands, reads the managed preference files, and prints what it finds. It changes no setting, writes no file, and sends nothing anywhere.

```bash
mdm-report            # everything
mdm-report --cost     # just the CPU and memory table
mdm-report --scan     # just what a scanner covers, and the paths it does not skip
sudo -v && mdm-report # include the configuration profiles, which need admin rights
```

It covers five things:

* **Management** — DEP and MDM enrollment, the configuration profiles installed, and which apps the MDM configures.
* **System extensions and filters** — an endpoint security extension is called on every process start and file open; a socket filter on every connection. This is where an agent's cost comes from.
* **Cost** — CPU minutes burned per hour of uptime, totalled per vendor, with memory and process counts. 60 CPU-min/hr is one core busy the whole time. Agents the MDM installed are listed separately from the ones built into macOS, so the two can be compared.
* **What a scanner covers** — for Microsoft Defender, its real-time protection and DLP status and the exclusions the MDM has set. Then, for any vendor, the build caches, dependency trees, and VM disk images on the Mac, largest first: the paths to ask to have excluded, since scanning them is the usual cause of slow builds.
* **Right now** — the top processes by current CPU, for context.

Add a vendor by editing `AGENT_PATTERNS` at the top of the script. Each line is `<tier>|<vendor>|<fragment>`, where the fragment is matched case-insensitively against the program's file name.

### Claude Code

The `claude_config` step of the install script sets up `~/.claude`:

* `~/.claude/CLAUDE.md` is a local file on each machine. The installer adds an import of the shared rules in `ai/claude/CLAUDE.md`, plus one import for each private repo. Notes for one machine only can go directly in this file.
* Each skill in `ai/skills/` is linked into `~/.claude/skills/`, alongside any skills already there.
* Private config (the Obsidian vault map, company-specific workflows, private skills) lives in a private repo such as `ai-private`. List its path in `CLAUDE_EXTRA_DIRS`; the installer imports the repo's `claude/CLAUDE.md` and links its `skills/`, `commands/`, and `agents/`. It warns when `CLAUDE_EXTRA_DIRS` is unset; set it to `""` on a machine without private config.
* The shared rules keep project plans, notes, and proofs in the Obsidian vault at `$OBSIDIAN_VAULT`, and working files in a `tmp/` folder at the project root, which `git/gitignore_global` ignores in every repo.

### Site settings (`~/.site`)

`zshrc` sources `~/.site` for settings that differ between machines:

```bash
export PR_TICKET_PATTERN='ABC-[0-9]+'                # ticket keys to detect in branch, title, and body
export PR_JIRA_URL='https://example.atlassian.net'   # adds a Jira link to each ticket file
export OBSIDIAN_VAULT="$HOME/obsidian/Second Brain"  # Obsidian vault for Claude project notes
export CLAUDE_EXTRA_DIRS="$HOME/src/github/ai-private" # space-separated private Claude config repos
export SITE_FILES="acme_npmrc:~/.npmrc"              # other files to create from 1Password, see below
```

#### Site documents in 1Password

Each kind of machine has a site document in the `Clients` vault of 1Password, named owner first: `chris_site_macbook`, `chris_site_framework`, `acme_site`. Secrets are separate 1Password items named the same way (`acme_jfrog`), and documents refer to them with secret references instead of holding the values:

```bash
export GOPROXY="https://user:{{ op://Clients/acme_jfrog/credential }}@acme.jfrog.io/artifactory/api/go/go,direct"
```

To get a reference, open the item in the 1Password app and choose **Copy Secret Reference** from the field's menu.

The `site_settings` step of the install script:

1. Creates `~/.site` from the site document you choose (default `chris_site_macbook`), with each secret reference replaced by its value.
2. Creates each file in the site's `SITE_FILES` the same way. Entries are `document:path`, separated by spaces, so document names can't contain spaces.

It never overwrites an existing file; it warns and skips it. To refresh a file from 1Password, move it aside and re-run the script. Files are created with mode `600`. If `op` can't reach the vault or a reference doesn't resolve, the script stops; fix the problem and re-run it. `SITE_OP_VAULT` and `SITE_OP_DOCUMENT` override the vault and the default document.

To create a document from a local file, replace its secrets with references, then:

```bash
op document create ~/site.tpl --title acme_site --vault Clients
op document get acme_site --vault Clients | op inject > /dev/null && echo ok   # check the references resolve
command rm ~/site.tpl
```

To change one: `op document get acme_site --vault Clients > ~/site.tpl`, edit the file, run `op document edit acme_site ~/site.tpl --vault Clients`, and delete the local copy.

### SSH

SSH keys live in 1Password as SSH Key items, named owner first (`acme_id_ed25519`), and the 1Password SSH agent offers them; private keys aren't kept in `~/.ssh`. Turn the agent on in the app under **Settings > Developer > Use the SSH agent**.

`ssh/config` points `IdentityAgent` at `~/.1password/agent.sock` when that socket exists. That is the agent's socket on Linux; on macOS the `ssh` step of the install script links it to the app's socket. Agent forwarding is off; turn it on per host where it's needed.

Each site adds its own pieces through `SITE_FILES`:

* `~/.config/1Password/ssh/agent.toml` lists the keys the agent offers on that machine. Without it, the agent offers only keys in the Personal (Private) vault. Missing items are skipped silently.

  ```toml
  [[ssh-keys]]
  item = "acme_id_ed25519"
  vault = "Clients"
  ```

* Files in `~/.ssh/config.d/` hold host entries, one file per site (`acme_ssh_config:~/.ssh/config.d/acme`). `ssh/config` includes them all, so the public config holds no hosts.

Check what the agent offers with `SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -l`, and which agent a host uses with `ssh -G <host> | grep identityagent`.
