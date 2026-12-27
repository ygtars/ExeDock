# ExeDock

**Test Windows programs from your Mac, as if they were Mac apps.** Double-click an `.exe`: it runs on a Windows VM on your own Linux server, and its window opens on your Mac with its own Dock icon.

[Türkçe](README.tr.md)

## Why

Honest answer: I work on an M1 Mac with 8 GB of RAM. 😄

I write software that also has to run on Windows, so every now and then I need to try an installer or an `.exe`. Running a whole Windows on this little machine, next to everything else I have open, was never going to be fun. But I did have a Linux server sitting there with memory to spare. So: let the server do the heavy lifting, and let my Mac just show the window.

Then I got tired of staring at a full remote desktop to click one button, so every program got its own window. Then its own Dock icon. Then I moved an app to the Trash and half expected it to disappear from Windows too, so now it offers to do that. That is roughly how ExeDock happened.

So please take it for what it is: a tool for **testing and occasionally using ordinary desktop programs**. It is **not made for games**, 3D or video. There is no graphics card and no sound. If that is what you need, look at Parallels, CrossOver or a real PC.

If you also have a small Mac and a server with some room, I hope it makes your day a bit easier.

> [!WARNING]
> Early version, tried only on the setup described below. Please open an issue if something fails on yours.

## What it does

- **Every program is its own Mac app**, with its own Dock icon, Cmd+Tab entry and Cmd+Q.
- **Double-click `.exe` and `.msi` files** to send them to Windows and start them.
- **Installed programs show up** in `/Applications/Windows` by themselves. Uninstall one in Windows and it leaves your Mac.
- **Move an app to the Trash** and ExeDock offers to uninstall it from Windows too.
- **Back to clean:** one click returns Windows to the state it had right after setup, ready for the next test.
- **Finder shows the real icon** inside `.exe` files.
- **Text clipboard** works both ways.
- **Copy progress:** large installers show how much has been sent and how long is left, and you can cancel.
- **Free up space:** one click deletes old installers, temporary files and downloaded updates in Windows, and gives the space back to the server.
- **Full desktop** when you need it, in its own window and without a password prompt.
- **Hidden installs stay visible.** If an installer hides its window while it works, a small window tells you it is still running.
- **Windows shuts itself down** after about 30 minutes without use.

Not there yet: sound, image and file clipboard, automatic reconnect, opening Mac documents in Windows programs. A second monitor is untested.

## How it works

```
Paint.app   ─┐
Notepad.app ─┼─ local socket + shared memory ─ core ─ RDP inside SSH ─ Linux server ─ Windows VM
Setup.app   ─┘
```

A hidden core process holds a single RemoteApp (RAIL) session using [FreeRDP](https://www.freerdp.com). Each Windows window is handed to the small Mac app of the program it belongs to.

## My setup, and how it feels

| | |
|---|---|
| **Mac** | iMac M1, 8 GB RAM, 4.5K Retina display |
| **Server** | Intel Core i7-11700F, 16 GB RAM, NVMe disk, Ubuntu 24.04, also busy with other jobs |
| **Windows VM** | Server 2019, 4 vCPU, 4 GB RAM |
| **Network** | The Mac is on 5 GHz **Wi-Fi**, and there is a firewall and, sadly, **100 Mbit** switches on the way. Ping is about 7 ms |

```
iMac M1
  )))  5 GHz Wi-Fi
access point
  │    100 Mbit switch (sadly)
FortiGate 60F
  │    100 Mbit switch (also sadly)
gigabit switch
  │
Linux server ── private network ── Windows VM
```

Both legs of the firewall sit on 100 Mbit switches, so the gigabit switch next to the server is mostly there for moral support. 😄 In practice I get about 11 MB/s between the Mac and the server.

The VM has no address on the local network. It sits on a private network inside the server, and the Mac reaches it through SSH.

Even over this path, at full Retina resolution, I have no trouble with speed or drawing in day-to-day use: typing, menus, moving and resizing windows feel fine. A few times I measured:

| | |
|---|---|
| Opening a program while connected | 1.5 to 3 seconds |
| Opening the first program, including the connection | 9 to 18 seconds |
| Opening two programs at once while Windows is shut down | 18 seconds |
| Closing a window | 0.04 seconds |

These are single measurements with small programs such as Notepad, Paint and WordPad, not a benchmark. I have not tried it over the internet or a slow connection.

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

This installs KVM on the server, creates the VM, builds the app on your Mac and makes it the default for `.exe` and `.msi` files. On my setup the whole thing took about 17 minutes, mostly copying the ISO. At the end macOS asks whether `.exe` and `.msi` files should open with ExeDock.

Windows gets a disk of up to 32 GB. If the server is short on space, make it smaller: `DISK_GB=24 MIN_GB=30 ./setup.sh ...`. Settings are in `~/.config/exedock/config`.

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
