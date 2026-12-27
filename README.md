# ExeDock

**Test Windows programs from your Mac, as if they were Mac apps.** Double-click an `.exe`: it runs on a Windows VM on your own Linux server, and its window opens on your Mac with its own Dock icon.

[Türkçe](README.tr.md)

## Why

ExeDock started from a simple need: we build Windows software on a Mac and wanted to try an installer or an `.exe` without leaving the Mac, opening a full remote desktop or keeping a second computer around.

It is made for **testing and occasional use of ordinary desktop programs**. It is **not made for games**, 3D, video or anything that needs a graphics card or low latency: there is no GPU and no sound. If that is what you need, look at Parallels, CrossOver or a real PC.

> [!WARNING]
> Early version, used by its author on one setup: Apple silicon, macOS 26, Ubuntu 24.04. Please open an issue if something fails on yours.

## What it does

- **Every program is its own Mac app**, with its own Dock icon, Cmd+Tab entry and Cmd+Q.
- **Double-click `.exe` and `.msi` files** to send them to Windows and start them.
- **Installed programs show up** in `/Applications/Windows` by themselves. Uninstall one in Windows and it leaves your Mac.
- **Move an app to the Trash** and ExeDock offers to uninstall it from Windows too.
- **Back to clean:** one click returns Windows to the state it had right after setup, ready for the next test.
- **Finder shows the real icon** inside `.exe` files.
- **Text clipboard** works both ways.
- **Windows shuts itself down** after about 30 minutes without use.

Not there yet: sound, image and file clipboard, automatic reconnect, opening Mac documents in Windows programs. A second monitor is untested.

## How it works

```
Paint.app   ─┐
Notepad.app ─┼─ local socket + shared memory ─ core ─ RDP inside SSH ─ Linux server ─ Windows VM
Setup.app   ─┘
```

A hidden core process holds a single RemoteApp (RAIL) session using [FreeRDP](https://www.freerdp.com). Each Windows window is handed to the small Mac app of the program it belongs to.

## Requirements

- A Mac with [Homebrew](https://brew.sh) and the Xcode command line tools (`xcode-select --install`)
- An x86_64 Ubuntu or Debian server with KVM, 4 GB of RAM to spare and 40 GB of free disk, where you can log in with an SSH key and use `sudo`
- The 64-bit English **Windows Server 2019 evaluation** ISO from the [Microsoft Evaluation Center](https://www.microsoft.com/evalcenter/). It runs for 180 days. ExeDock does not include Windows, and you are responsible for its license.

## Install

```bash
git clone https://github.com/ygtars/ExeDock.git
cd ExeDock
./setup.sh user@server ~/Downloads/windows-server-2019.iso
```

This installs KVM on the server, creates the VM, builds the app on your Mac and makes it the default for `.exe` and `.msi` files. Settings are in `~/.config/exedock/config`.

## Security

- Windows is reachable only through SSH to your server. RDP is not opened to the network.
- The Windows password is random and kept in the macOS Keychain. The RDP certificate is checked on every connection.
- Programs you double-click run **as administrator** inside the VM, and the VM has internet access and can reach the server's network. Do not treat it as a sandbox for malware.

## Contributing

Issues and pull requests are welcome in English or Turkish. Many code comments and names are in Turkish.

| Folder | Contents |
|---|---|
| `client/` | Core (`cekirdek.m`) and the per-program app (`yuz.m`) |
| `preview/` | Finder icon extension |
| `guest/` | Scripts that run in Windows |
| `server/` | VM setup |

## License

[Apache 2.0](LICENSE). ExeDock is not affiliated with Microsoft. Windows is a trademark of Microsoft.
