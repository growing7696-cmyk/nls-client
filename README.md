# NLS Client

**English** | [한국어](README.ko.md)

Turn any photo into your Roblox sky, on a Mac. NLS Client is an **unofficial** native macOS launcher for Roblox that also
manages mods, FastFlags and Roblox settings in one place.

It is a SwiftUI rewrite based on [Fishstrap](https://github.com/fishstrap/fishstrap) and Bloxstrap, and is not affiliated with
either team or with Roblox.

> [!WARNING]
> This is a beta. It changes files inside the Roblox app, and you use it at your own risk.

> [!NOTE]
> **The app itself is in Korean only for now.** The buttons you need are translated [below](#korean-labels).

## Install

1. Download `NLS-Client.zip` from the [latest release](https://github.com/growing7696-cmyk/nls-client/releases/latest) and unzip it. Requires macOS 13 or later, on Apple silicon or Intel.
2. Move `NLS Client.app` to your Applications folder.
3. macOS blocks the first launch because the app is not notarized by Apple. Go to System Settings > Privacy & Security and click **Open Anyway**.

If mods can't be applied, allow NLS Client under App Management on the same settings page. There are no automatic updates.
The Intel version has passed the built-in self-test but has not been tried on a real Intel Mac.

Prefer not to open an app that isn't notarized? Build it yourself:

```bash
xcode-select --install   # only if you don't have the command line tools
git clone https://github.com/growing7696-cmyk/nls-client
cd nls-client
./build.sh
open dist
```

## Make a sky from a photo

1. Open **모드** (Mods) in the sidebar.
2. Under **스카이박스** (Skybox), click **사진 선택…** (Choose photo) or drop a photo there.
3. Go to **실행** (Launch) and click **모드 적용 후 Roblox 실행** (Apply mods and launch Roblox).

Your photo appears on all four sides and overhead, and its edges blend into the rest of the sky. Your previous sky files go to
the Trash. **하늘 제거** (Remove sky) brings back the default sky the next time you launch Roblox from NLS Client.

This feature is new, and how it looks inside a real game has not been checked yet. Games that use their own sky won't show it.

## Features

- **Mods:** skyboxes, old cursors, sounds and avatar background, custom fonts, and your own files. Originals are backed up and restored when you turn a mod off.
- **FastFlags:** editor, JSON import and presets. Only flags that Roblox allows take effect.
- **Roblox settings:** frame rate limit, graphics quality, mouse sensitivity and more.
- **Servers:** recent servers, rejoin, invite links, and server location (off by default, sends the server's IP to rovalra.com).
- **Other:** log and cache cleanup, and handling the website's Play button (off by default).

Discord status, channel switching, Roblox Studio, a server region finder, launch screen themes and emoji mods are not included.

## Korean labels

| In the app | Meaning |
|---|---|
| 실행 | Launch |
| 모드 | Mods |
| Roblox 설정 | Roblox settings |
| 정리 | Cleanup |
| 모드 적용 후 Roblox 실행 | Apply mods and launch Roblox |
| 다시 시작 | Restart (closes your current game) |
| 사진 선택… | Choose photo |
| 하늘 제거 | Remove sky |
| 사용자 글꼴 | Custom font |
| 모드 폴더 / 열기 | Mods folder / Open |
| RIVALS 하늘에도 적용 | Also apply the sky to RIVALS |
| 취소 | Cancel |

## Using your own sky files

Copy `sky512_ft`, `bk`, `lf`, `rt`, `up` and `dn` `.tex` files (DDS) into `PlatformContent/pc/textures/sky` in the mods folder.
Copy the files themselves, not aliases.

"Also apply the sky to RIVALS" is off by default. It edits Roblox's asset cache, so it **could get your account banned**, and any
Roblox or game update can break it. It only works after you have joined RIVALS once, so that its sky is downloaded.

## Data folder

NLS Client uses `~/Library/Application Support/Fishstrap`. It shares this folder with its sister app, Fishstrap in Mac, on purpose:
with separate folders, already modded Roblox files could be backed up as originals.

## Uninstall

Turn off all mods and FastFlags and launch Roblox once from NLS Client to restore the original files. Then delete the app and
`~/Library/Application Support/Fishstrap`. Reinstalling Roblox also works.

## License

MIT. The bundled mod files and many of the rules come from [Fishstrap](licenses/LICENSE.Fishstrap) and [Bloxstrap](licenses/LICENSE.Bloxstrap).
