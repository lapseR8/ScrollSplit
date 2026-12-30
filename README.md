# ScrollSplit: separate scroll direction for mouse and trackpad on macOS

Want **natural scrolling on your Mac trackpad** and **regular (reverse) scrolling on your mouse**? macOS links the two settings: change one and the other changes with it. ScrollSplit is a small, free, open source fix that gives each device its own natural scrolling toggle. It works with the Apple Magic Mouse.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/settings-pane-dark.png">
  <img src="docs/settings-pane.png" alt="ScrollSplit pane in System Settings with separate natural scrolling toggles for mouse and trackpad" width="600">
</picture>

## Choose a version

| Version | What you get |
| --- | --- |
| **Menu bar app** (`menubar/`) | An icon in the menu bar with both toggles |
| **System Settings pane** (`settings-pane/`) | Toggles inside System Settings, plus a hidden helper that starts at login |

Install one, not both: two copies would reverse the scrolling twice.

## Install

You need macOS 13 or later and Apple's command line tools (`xcode-select --install`).

```bash
git clone https://github.com/lapseR8/ScrollSplit.git
```

**Menu bar app**

```bash
cd ScrollSplit/menubar && sh build.sh && mkdir -p ~/Applications && cp -R build/ScrollSplit.app ~/Applications/ && open ~/Applications/ScrollSplit.app
```

Choose **Open at Login** from its menu if you want it to start automatically.

**System Settings pane**

```bash
cd ScrollSplit/settings-pane && sh build.sh && sh install.sh
```

The pane appears near the bottom of the System Settings sidebar.

**Then allow access:** in System Settings > Privacy & Security > Accessibility, turn on **ScrollSplit** (menu bar app) or **ScrollSplit Helper** (settings pane). macOS requires this for any app that changes scroll events.

## How it works

ScrollSplit watches scroll events and reverses them for whichever device differs from the macOS setting. A Magic Mouse sends the same kind of events as a trackpad, so ScrollSplit checks which surface your fingers are on. It makes no network connections and records nothing.

## Uninstall

- Menu bar app: turn off **Open at Login**, quit, and move the app to the Trash.
- Settings pane: run `sh settings-pane/uninstall.sh`.

Then remove the entry from the Accessibility list.

## Limitations

- Tested on macOS 26 on Apple silicon, with a Magic Mouse and a built-in trackpad. Other mice, external trackpads, Intel Macs and older macOS versions are untested.
- Telling the devices apart uses a private Apple framework (MultitouchSupport), which a macOS update could break.
- You build it yourself, and it is signed only for your Mac. After rebuilding, you may need to grant Accessibility access again.

## License

[MIT](LICENSE)
