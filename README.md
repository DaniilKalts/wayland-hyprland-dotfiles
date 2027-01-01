<h1 align="left">📘 About</h1>

</br>

- **OS**: [**`Arch Linux`**](https://archlinux.org/)
- **WM**: [**`Hyprland`**](https://wiki.hypr.land/)
- **Bar**: [**`Waybar`**](https://waybar.org/)
- **Terminal**: [**`Kitty`**](https://github.com/kovidgoyal/kitty)
- **App Launcher**: [**`Wofi`**](https://github.com/SimplyCEO/wofi)
- **Notify Daemon**: [**`Dunst`**](https://github.com/dunst-project/dunst)
- **Shell**: [**`Zsh`**](https://github.com/ohmyzsh/ohmyzsh)
- **Text Editor**: [**`Neovim`**](https://neovim.io/)
- **File Manager**: [**`Thunar`**](https://github.com/xfce/thunar)
- **Browser**: [**`Firefox Developer Edition`**](https://www.mozilla.org/en-US/firefox/developer/)
- **Screenshot Editor**: [**`Satty`**](https://github.com/Satty-org/Satty)
- **Wallpaper Selector**: [**`Waypaper`**](https://anufrievroman.gitbook.io/waypaper)
- **Terminal Multiplexer**: [**`Tmux`**](https://github.com/tmux/tmux)
- **Terminal File Manager**: [**`Yazi`**](https://yazi-rs.github.io/)
- **Symlink Manager**: [**`Stow`**](https://www.gnu.org/software/stow/manual/stow.html)
- **Font Family**: [**`JetBrainsMono Nerd Font`**](https://www.jetbrains.com/lp/mono/)
- **Theme**: [**`Dracula`**](https://draculatheme.com/)

</br>

## 🖼️ Gallery

### Dracula Github
![Dracula Github](./demonstrations/arch-rice-dracula-github.png)

### Preview
![Preview](./demonstrations/arch-rice-preview.png)

### Wallpaper Selector
![Wallpaper Selector](./demonstrations/arch-rice-wallpaper-selector.png)

### System Monitor
![System Monitor](./demonstrations/arch-rice-system-monitor.png)

### Program Launcher
![Program Launcher](./demonstrations/arch-rice-program-launcher.png)

### Ai Menu
![Ai Menu](./demonstrations/arch-rice-ai-menu.png)

### Dracula Chatgpt
![Dracula Chatgpt](./demonstrations/arch-rice-dracula-chatgpt.png)

### Dracula Gemini
![Dracula Gemini](./demonstrations/arch-rice-dracula-gemini.png)

### Gemini Cli
![Gemini Cli](./demonstrations/arch-rice-gemini-cli.png)

### Claude Cli
![Claude Cli](./demonstrations/arch-rice-claude-cli.png)

### Neovim
![Neovim](./demonstrations/arch-rice-neovim.png)

### File Listing
![File Listing](./demonstrations/arch-rice-file-listing.png)

### Screenshot Edit
![Screenshot Edit](./demonstrations/arch-rice-screenshot-edit.png)

### Select Color
![Select Color](./demonstrations/arch-rice-select-color.png)

### Power Menu
![Power Menu](./demonstrations/arch-rice-power-menu.png)

## 💻 HotKeys

- **Open the terminal** - `super + enter`
- **Close the focused window** - `super + w`
- **Switch to a workspace** - `super + 1-9`
- **Move the window to a workspace** - `super + shift + 1-9`
- **Move the window left / down / up / right** - `super + shift + h/j/k/l`
- **Hide / show all windows on the workspace** - `super + v`
- **Focus a neighbouring window** - `super + h/j/k/l`
- **Float / tile / fullscreen the window** - `super + s` / `super + n` / `super + f`
- **Application menu** - `super + d`
- **Power menu** - `super + q`
- **AI menu** - `super + a`
- **IDE menu** - `super + i`
- **Emoji picker** - `super + .`
- **Clipboard history** - `super + c`
- **Wallpaper selector** - `super + shift + s`
- **Screenshot the screen to a file** - `super + p`
- **Screenshot a region and annotate it** - `super + shift + p`
- **Screenshot the screen / a region to the clipboard** - `super + ctrl + p` / `super + ctrl + shift + p`
- **Lock the screen** - `super + escape`
- **Log out** - `super + alt + q`
- **Pick a color to the clipboard** - `alt + p`

All bindings live in `config/hypr/.config/hypr/modules/bindings.lua`.

## 📁 Yazi

`ctrl + e` (or `ctrl + shift + e` in Kitty) opens Yazi from the prompt. `l` enters a directory and `h` goes back. `enter` on a directory quits Yazi and cds the shell into it; `enter` on a file opens it in Neovim. `q` quits and leaves the shell where it was.

Yazi has no built-in key that acts differently on directories and files, so `enter` runs a small local plugin, `plugins/enter-cd.yazi`, which checks the hovered item and either enters and quits (Yazi then writes that directory to the cwd file the `ctrl + e` widget reads) or opens the file. The theme is the [Dracula flavor](https://github.com/yazi-rs/flavors), pinned in `package.toml`; `install.sh` fetches it with `ya pkg install`.

## 🛠️ Installation

On a fresh Arch Linux (from `archinstall` or by hand) with a user in the `wheel` group and a network connection, log in on the console and run:

```
sudo pacman -S --needed git
git clone https://github.com/DaniilKalts/wayland-hyprland-dotfiles.git ~/projects/dotfiles/wayland-hyprland
cd ~/projects/dotfiles/wayland-hyprland
./install.sh
```

It asks for your password once, then runs unattended. When it finishes, reboot, log in and run `start-hyprland`.

Keep the repository where you cloned it: the configs in `~` are links into it, so an edit in the repository applies at once.

### Keeping the system in sync

`install.sh` is also the sync command: run it after pulling or editing the repository. It always runs every step, upgrades included (system, AUR, Flatpak, npm, plugins). Every step checks before it changes anything, so running it again is always safe, and steps that are already done go by quickly. A problem in one step is recorded and the other steps still run; the summary at the end lists what failed, with the command to fix it, and what to do next (log out, reboot). Everything a run shows is also saved to `~/.local/state/dotfiles/logs/` (the last 10 runs); read the newest with `less -R ~/.local/state/dotfiles/logs/latest.log`.

```
./install.sh           install, or sync with the repository
./install.sh doctor    show where the system differs from the repository (changes nothing)
./install.sh check     lint the repository itself; run it before you commit (changes nothing)
```

`doctor` lists packages that are in the lists but not installed, packages installed but in no list (add them, or they won't come back on a reinstall), AUR packages still built for an older Python (they stop starting after Arch moves to a new Python; `install.sh` rebuilds them), config files that are not linked, errors Herdr reports for its mods, and uncommitted changes in the repository.

`check` runs shellcheck on every script, has Hyprland load its config (`Hyprland --verify-config`), parses every Lua, JSON and TOML file, checks the Neovim formatting with StyLua, and checks that no package is listed twice or in the wrong list.

### Steps

| Step | What it does |
| --- | --- |
| `system` | Enables multilib, colored output and parallel downloads in pacman, refreshes the keyring and upgrades the system. If it fails, the run stops there: installing on a half-upgraded system is a partial upgrade. |
| `dotfiles` | Creates the home folders, links `config/` and `home/` into `~` and `bin/` into `~/.local/bin`, copies the wallpapers. |
| `packages` | Installs `packages/pacman.txt`, plus the GPU drivers, CPU microcode and kernel headers detected for this machine. |
| `aur` | Builds `yay` if needed, installs `packages/aur.txt`, rebuilds AUR packages left on an older Python, and upgrades AUR packages. |
| `apps` | Flatpak (`packages/flatpak.txt`), Snap (`packages/snap.txt`), global npm packages (`packages/npm.txt`), Whisper for `yt-transcript.sh` (with CUDA on an NVIDIA GPU), Claude Code, and the default apps for folders, images, PDFs, video, audio and text. |
| `shell` | Oh My Zsh, Powerlevel10k and the zsh plugins; zsh as the login shell. |
| `services` | NetworkManager, Bluetooth, Docker, libvirt, PostgreSQL (its database cluster is created once), weekly mirror, package-cache and SSD-trim timers; the `docker` and `libvirt` groups. |
| `neovim` | The pinned Neovim release and its plugins at the commits in `lazy-lock.json`. |
| `tools` | The Yazi flavor, Tmux plugins, Clipse (a pinned release, built without fractions of a second in the copy date), Espanso (input group, capability, user service). |
| `theme` | Dracula GTK theme, icons and cursor, JetBrains Mono as the GTK font, and Dracula for VS Code, Telegram and LibreOffice (see Notes). |

### Layout

```
install.sh            the entry point: options, step order, summary
install/lib.sh        helpers shared by the steps
install/steps/        one file per step, each safe to run again
install/doctor.sh     ./install.sh doctor
install/check.sh      ./install.sh check
install/libreoffice-settings.py   LibreOffice options the theme step sets
packages/             what gets installed: pacman.txt, aur.txt, flatpak.txt, snap.txt, npm.txt
config/<app>/         configs, linked into ~ (they live under .config/)
home/<app>/           dotfiles that live directly in ~ (.zshrc, .tmux.conf, .gitconfig)
bin/                  scripts, linked into ~/.local/bin
wallpapers/           copied to ~/pictures/wallpapers
```

### Adding something new

The repository only knows what is written in it, so after you install an app, record it, or it won't come back on the next machine:

| You installed it with | Add its name to |
| --- | --- |
| `sudo pacman -S foo` | `packages/pacman.txt` |
| `yay -S foo` (AUR) | `packages/aur.txt` |
| `flatpak install flathub org.foo.Foo` | `packages/flatpak.txt` (the app ID) |
| `sudo snap install foo` | `packages/snap.txt` |
| `npm install -g foo` | `packages/npm.txt` |

To keep its config too, move it into the repository and let the installer link it back:

```
mkdir -p config/foo/.config
mv ~/.config/foo config/foo/.config/      # a dotfile right in ~ goes in home/foo/ instead
./install.sh
```

Then run `./install.sh check` (it tells you if a name is in the wrong list) and commit; leave out caches or logs the app keeps next to its config. Forgot to record something? `./install.sh doctor` lists every package that is installed but in no list. Removing a name from a list does not uninstall it: remove the package with `sudo pacman -Rns foo` (or `yay -Rns`) as well.

### How configs are linked

[Stow](https://www.gnu.org/software/stow/manual/stow.html) links every file on its own (`--no-folding`): directories under `~` stay real, so files that apps write next to their config (clipboard history, logs, caches) never end up in the repository. Anything already in the way of a link is moved to `~/.local/state/dotfiles/backups/<date>/`, never deleted; an identical copy is just replaced. Links to files that were removed from the repository are cleaned up on the next run.

Three exceptions:

- **Herdr mods are linked as whole folders** (`~/.config/herdr-app/mods/<mod>` → the mod's folder here). Herdr runs a mod only from inside its own folder: through per-file links, `import "./x.js"` resolves into the repository and is refused, and Herdr watches the folder in `~` for changes, so edits made here would go unnoticed. Linked whole, a mod can have as many files as it needs; imports from another mod's folder are still refused. Herdr writes its type stubs (`gpui-kit.d.ts`, `jsconfig.json`) into the folder; git ignores them. To list more such folders, add them to `WHOLE_FOLDERS` in `install/lib.sh`.
- **Files an app rewrites as it runs are copied once instead** (`SEEDED_FILES` in `install/lib.sh`). Waypaper saves every wallpaper you pick into its `config.ini`, so a link would put your latest choice, and paths with your user name in them, into the repository. The copy in `~` belongs to Waypaper from then on: an edit to the repository's copy reaches a new install, not this one (delete `~/.config/waypaper/config.ini` and run `./install.sh` to start over from it).
- **Files git ignores are not linked.** Apps generated them in the repository (for example a Yazi flavor downloaded by `ya pkg`); the app keeps its own copy in `~`.

### Notes

- **Drivers** are picked from the hardware: NVIDIA (open kernel modules, Turing or newer), AMD and Intel GPUs, AMD or Intel microcode, and headers for every installed kernel.
- **Docker and libvirt** start on first use, through their sockets, rather than at boot: `docker.service` waits for the network to come online, which held up boot by about 6 seconds. Containers with a restart policy start when Docker does.
- **Git identity** goes in `~/.gitconfig.local`, which `.gitconfig` includes and the repository doesn't hold:
  `git config --file ~/.gitconfig.local user.name "Your Name"` and the same for `user.email`.
- **LibreOffice** (Writer for `.docx`, Calc for `.xlsx`) runs on its GTK 3 backend, so menus and dialogs use the Dracula GTK theme and JetBrains Mono. `install.sh` creates its profile if it has none and sets: dark icons (Colibre Dark), a dark UI, JetBrains Mono for new documents (Writer's basic fonts, and a default template for Calc, which has no font option), Dracula's color palette, saving `.docx`/`.xlsx` in their own format without asking, and no tip dialog at start. Pages stay white: Word and Excel files store black text and white fills, which are unreadable on a dark page. Dracula's dark pages are one click away in *Tools > Options > LibreOffice > Application Colors > Dracula*. Spelling works in English and Russian, and Carlito, Caladea and Liberation stand in for Calibri, Cambria, Arial and Times New Roman with the same metrics, so documents keep their layout. These options are set back on every run (the old file goes to the backup folder); close LibreOffice before running `./install.sh`, since it rewrites them when it quits.
- **Dracula for the browser and a few apps** has to be installed by hand:

  | Where | Link |
  | --- | --- |
  | ChatGPT, Gemini, GitHub, GitLab | https://draculatheme.com/chatgpt, [/gemini](https://draculatheme.com/gemini), [/github](https://draculatheme.com/github), [/gitlab](https://draculatheme.com/gitlab) |
  | LeetCode, YouTube, Stack Overflow, Monkeytype | https://draculatheme.com/leetcode, [/youtube](https://draculatheme.com/youtube), [/stackoverflow](https://draculatheme.com/stackoverflow), [/monkeytype](https://draculatheme.com/monkeytype) |
  | Firefox, Cursor, Obsidian | https://draculatheme.com/firefox, [/cursor](https://draculatheme.com/cursor), [/obsidian](https://draculatheme.com/obsidian) |
