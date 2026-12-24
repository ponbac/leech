# Leech 🩸

A native disk explorer built with [Blood](https://github.com/anomalyco/blood). Leech uses Metal on macOS, Direct3D 12 on Windows and Vulkan on Linux.

## Install with Homebrew

On an Apple silicon Mac with macOS 15 or later, install Leech and scan your home folder.

```sh
brew install cyriltovena/tap/leech
leech "$HOME"
```

Pass a folder to limit the scan. Use `leech /` for **This Mac**. macOS can restrict access to some folders. Leech reports skipped folders. Press **⌘R** to rescan.

The [Homebrew formula](https://github.com/cyriltovena/homebrew-tap) installs a prebuilt command with an ad hoc signature. The binary has no Apple notarization.

## Windows

Leech needs Windows 10 or 11 and a processor that supports x86-64-v3 (Intel Haswell, AMD Zen or newer). [Build it](#build-for-windows), or take `leech-windows-x64` from the latest run of the [Windows workflow](https://github.com/ponbac/leech/actions/workflows/windows.yml). Keep the two programs together in a folder on your `PATH`:

- **Leech.exe** is the window. Without a folder it shows your user profile. You can also drag a folder onto it.
- **leech.com** is for a terminal, where `leech` starts it. It prints there, and it can open the window too.

```powershell
leech report                       # the drive that you are on
leech report ~\dev --min-size 1G
leech C:\Users\me\dev
```

The programs are not signed, so Windows can ask before it starts them.

**Move to Recycle Bin** moves a folder to the bin of its drive. What the bin cannot take stays where it is, and Leech says why: Windows itself would delete such a folder for good. Sizes are the space that files take on the disk. Leech does not follow links, and it does not download files that are only in OneDrive. A cache that holds one of those stays.

The commands that Leech prints are for PowerShell. What it prints is UTF-8. When you pipe that in Windows PowerShell 5, run `[Console]::OutputEncoding = [Text.Encoding]::UTF8` first.

## Linux

[Build Leech](#build-for-linux) and run it with a folder, or without one to choose in the window. The first time that shows the whole machine.

```sh
leech ~/dev
```

`linux/leech.desktop` puts Leech in the app launcher:

```sh
install -D leech ~/.local/bin/leech
install -Dm644 linux/leech.desktop -t ~/.local/share/applications
install -Dm644 linux/leech.svg -t ~/.local/share/icons/hicolor/scalable/apps
```

The window needs Wayland or X11 and a Vulkan driver. A scan enters the local disks and btrfs subvolumes that are mounted below the folder. It skips network shares, snapshots, the kernel's own folders and the layers of running containers, and it never follows links. Sizes are allocated blocks, so a total can exceed the disk on btrfs: compressed files count at their full size and every copy of a shared file counts. **Move to Trash** uses `gio trash`. Folders that belong to the package manager, such as `/usr` and `/var`, are never offered for cleanup as project output.

## Explore your disk

Leech draws the disk as it scans. Larger tiles use more space. Red shows folders worth a closer look, such as build output, package caches and local model downloads. Switch to **3D** to follow a large file through its parent folders. Each layer has its own size scale.

![Leech showing two machines, and the path to the largest file on one of them](docs/leech.png)

## Find and review folders

- The tabs at the top choose what to look at: **Cleanup**, **Worktrees** and, on a machine with [T3 Code](#threads-of-t3-code), **Threads**. Each tab is a **List** or a **Map**. In a list, click the title of a column to sort by it.
- Search by name, path or category. Combine categories with size and age filters. **Matches only** resizes the map to show the results.
- Click a folder to inspect it. Use **Reveal** to check it in your file manager. On macOS, use **Open** (⌘O) to browse its contents in Finder, or **Copy Path** (⌥⌘C) to copy its full path. With no item selected, the shortcuts use the current map folder.
- In **Cleanup**, check multiple folders across pages. In 3D, open **Review folders** first. Select **Review** to see the paths and combined size. Use **Back** to edit the selection.
- Click **This Mac** or **This computer** to clear the file trace and return to the root. Drag the 3D map to turn it.

**Check each path before you move it.** Leech uses file and folder names to identify cleanup candidates. A match can still contain files you need. The confirmation moves the selected folders to the Trash. Each move can succeed or fail independently. Leech never empties the Trash. The size estimate can differ from the space you recover.

## Git worktrees

Worktrees and individual large files are for inspection only. Run Git checks only on repositories you trust. Local checks use cached remote information. The optional GitHub check uses an authenticated `gh` CLI to look up the commit and pull requests on GitHub. Leech does not fetch, push or remove worktrees.

**Check all with Git** checks every worktree in the list without GitHub, the largest first, and adds up what is safe to delete. It gives the same levels as `leech worktrees`, which also prints the commands.

On a machine with [T3 Code](#threads-of-t3-code) a worktree has the title of the thread or the subagent that it was made for, with the folder below it, and **Threads** lists each thread with its state and the space of its folders. Click a state to see only its threads, or a thread to see only its folders. **Open in T3 Code**, or ↗ in a list, opens the thread in the T3 Code app. This also works for the threads of [another machine](#other-machines) that the app is connected to. Search finds titles, projects and ids too.

## Command line

`leech report`, `leech worktrees` and `leech threads` print what the window shows, for a terminal, a script or a coding agent. They only read: they print the command that frees the space and never run it.

```sh
leech report ~/dev                 # what takes the space, and what can go
leech report / --json --min-size 1G
leech worktrees ~/dev --online     # which Git worktrees can go
leech threads                      # the threads of T3 Code, and which of them can be cleared
```

Every item has one of three levels:

- **safe**: a tool makes it again. In a project this means that Git ignores it, that it holds no other checkout or disk, that Leech could read all of it and that the project did not change in the last day. Outside a Git repository only a `node_modules` next to a `package.json` and a `target` next to a `Cargo.toml` can be safe. Items at this level come with a command.
- **review**: probably worth removing, after a look. The reason says what to check. Virtual environments, .NET `bin`, the shared caches of apps, Go and package managers, AI models and `/tmp` are here.
- **keep**: Git tracks files in it, or it holds something that exists nowhere else.

A worktree is safe with `--online`, when GitHub has a merged pull request for exactly its commit, or when its T3 thread is finished (see below). It must also have no local changes, no ignored files other than known build output and no other checkout in it, and nothing in it changed in the last day. A worktree inside another one counts on its own, and its size is not part of the other one.

A file with several hard links, as pnpm makes them, counts once, for the folder where Leech finds it first. The space comes back when the last link is gone, so removing one of several worktrees can free less than its size.

`--json` prints one object with `schema: 1`. Sizes are bytes, `level` is `safe`, `review` or `keep`, and `kind` keeps its name between versions while `label` is for people. `totals` adds up `items` before `--limit` and `--level`. `docker` holds Docker's own numbers and is not part of `totals`. `leech threads` has a `thread` for every group of worktrees, or `null` for those that no thread uses, and `states` adds them up. The exit code is 0, 1 when the folder cannot be read or 2 for wrong arguments.

### Threads of T3 Code

`leech threads` lists the threads of [T3 Code](https://t3.codes) by state, with the space that each one takes. The folders of subagents count for the thread that started them. `--find TEXT` shows the folders of the threads with that text in the title, project or id, with the commands. A folder that is not in a linked worktree, such as the one that T3 makes for a thread without a project, is always to keep. A thread that works in the folder of its project has no folder of its own, so it is listed only when that folder is a linked worktree and the thread is not finished.

The state of the thread also decides about its worktrees, here, in `leech worktrees` and in the window:

- **running**: keep.
- **open** or **snoozed**: never better than review.
- **settled**, **archived** or **deleted**: safe when a local branch has the commit, because the branch stays when the worktree goes. No pull request is needed. All other conditions for a worktree still count, and one with an open pull request stays.

Leech reads this from T3's database and never writes to it. On macOS and Linux it needs `sqlite3` for that. The format is private to T3, so an update of T3 can break this part. Leech then says that it cannot read the threads, and calls no worktree safe.

## Other machines

The window can show the disks of machines that you reach with `ssh`, one or several at once. They are at the top, next to this one. Tick those that you want to see together. Every tab then has the folders, worktrees and threads of all of them, and the map has a tile for each machine.

- **+** adds a machine: `dev-1`, `me@dev-1:~/dev` or `dev-1:/` for all of it. A folder of this computer, such as `~/dev`, takes the place of the one that is shown for it. **×** takes a machine off the list. It is on those that are not ticked, and on all of them while the field of **+** is open.
- A machine that is ready does not wait for the others. One that cannot be read says why, with **Try again**.
- When Tailscale wants you to sign in first, Leech has a button that opens the page, and goes on after that.

Leech keeps the list in `~/.config/leech/machines`, or in `%APPDATA%\leech\machines` on Windows, with `[x]` for the ticked ones. A window that you open for certain folders shows only those, and does not change the list:

```sh
leech dev-1:/                      # the whole machine
leech ~/dev me@dev-1:~/dev         # two at once
```

The other machine must run Linux or macOS, because Leech cannot show the disk of another Windows computer. It needs a Leech from the same source, on its `PATH` or in `~/.local/bin`. On a server a build without a window is enough:

```sh
tools/linux.sh build --headless -- --release
ssh dev-1 mkdir -p .local/bin
scp leech dev-1:.local/bin/leech
```

Leech runs `ssh` without asking for anything, so the connection must work without a password prompt. The scan runs over there and only sends names, sizes, dates and the titles, projects and ids of T3 threads.

The Git checks and **Move to Trash** work for other machines too, with the same rules as here. The Leech over there does the work with the `git`, `gh` and Trash of that machine. A folder goes to the Trash of its own machine, and the button names it. The space is free when you empty that Trash there. When the connection ends while folders are on their way, Leech says so, and a new scan shows what was moved. Only **Show in Folder** is for this machine alone.

## Build for Windows

Install [Blood](https://blood-lang.org) 0.0.22, PowerShell 7, LLVM 19 or newer and the C++ tools of Visual Studio or its Build Tools. Run this in PowerShell 7:

```powershell
blood pkg fetch
./tools/windows.ps1
```

The script puts both programs in `dist`, with the runtime and the fonts inside, and tests them. The shaders for Direct3D are made from the Metal ones in `liquid.blood`.

## Build for macOS

Use an Apple silicon Mac with macOS 15 or later, Xcode Command Line Tools 16.3 or later and [Blood](https://blood-lang.org). The project pins Blood 0.0.22 and the UI library revision.

```sh
git clone https://github.com/cyriltovena/leech.git
cd leech
blood pkg fetch
blood build leech.main --release -o leech
./leech "$HOME"
```

## Build for Linux

Install [Blood](https://blood-lang.org), Clang 19 or newer and LLD. `tools/linux.sh` finds the pinned Blood version and downloads the graphics library that the window needs. The result is one file.

```sh
tools/linux.sh build -- --release
./leech "$HOME"
```

The window also needs the headers of the desktop libraries:

- Arch: `wayland libxkbcommon libxcb harfbuzz fontconfig freetype2 dbus vulkan-icd-loader`
- Ubuntu 26.04: `libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libharfbuzz-dev libfontconfig-dev libfreetype-dev libdbus-1-dev libvulkan-dev`

The window looks the same as on a Mac. The shaders come in two languages, Metal in `liquid.blood` and WGSL in `wgsl.blood`, and the [fonts](linux/fonts/README.md) are close relatives of Apple's.

A server needs none of this. `tools/linux.sh build --headless -- --release` leaves the window out, for the [command line](#command-line).

## Build a local macOS app

With the prerequisites above, run these commands from the repository root.

```sh
./scripts/package-macos.sh
mkdir -p "$HOME/Applications"
mv -i dist/Leech.app "$HOME/Applications/"
```

For upgrades, quit Leech and replace the previous app in Finder. Press **⌘Space** and type **Leech** to open it. Launching without a folder starts the This Mac scan. To scope a scan, use `open -n "$HOME/Applications/Leech.app" --args "$HOME/Documents"`.

Pass an existing arm64 release executable to the script to skip compilation, for example `./scripts/package-macos.sh ./leech`. The app is ad hoc signed for local use. Public distribution requires separate signing and notarization for normal Gatekeeper acceptance.

## Development

```sh
blood test
blood check
blood lint
```

On Linux, use `tools/linux.sh test` in place of `blood test`.

Run `./leech "$HOME" --time` to print scan statistics without opening a window. The optional `--render` mode writes raw BGRA frames to standard output. Use sample folders for recordings because paths and file names are visible.

[MIT license](LICENSE)
