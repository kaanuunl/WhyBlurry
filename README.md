<p align="center"><img src="docs/icon.png" width="128" alt=""></p>
<h1 align="center">WhyBlurry</h1>
<p align="center">Tells you why text looks soft on your Mac's external monitor, and fixes what a setting can fix.</p>

<p align="center"><img src="docs/menu.png" width="380" alt="The menu: one monitor could be sharper because its color is compressed, with a Use RGB button. The other one is sharp."></p>

Plug a good monitor into a Mac and text can still look worse than it should. Often macOS has picked a compressed color signal, and System Settings never mentions it. WhyBlurry sits in the menu bar, looks at what is really going through the cable and says it in plain English.

![The same text sent as YCbCr 4:2:2 and as RGB](docs/before-after.png)

<sup>Enlarged 7×. The left side is calculated from the right one, the way 4:2:2 throws color away.</sup>

## What it checks

| | Fix |
|---|---|
| Compressed color (YCbCr 4:2:2 or 4:2:0) | Switches to RGB, at a lower refresh rate if the cable has no room |
| RGB that another app forced, which macOS drops after sleep or in a game | Makes it stick |
| The picture is smaller than the panel and gets stretched | Switches to the panel's own resolution |
| Smoother text (HiDPI) is available at the same size | Turns it on |
| Limited color range, YCbCr 4:4:4, 8-bit color | Switches when something better is offered |
| A higher refresh rate is available | Switches to it |
| Uneven scaling, a full cable, a panel with large pixels | Nothing to click, but now you know |

Every fix asks if the picture looks good. If you don't answer in 15 seconds, it goes back, so a black screen fixes itself.

**In games:** the fix is saved as macOS's own choice, so it stays when a game changes the resolution.

**Your color profile stays.** macOS keeps a separate one for RGB and YCbCr, so WhyBlurry takes yours along when it switches.

**Keep it sharp after sleep** puts the signal back if macOS changes it anyway. It never touches the monitor while a game is running or an app is full screen.

## Install

You need a Mac with Apple silicon and macOS 14 or later.

1. Download the zip from [Releases](https://github.com/kaanuunl/WhyBlurry/releases/latest) and move the app to Applications.
2. Open it. macOS will block it, because I don't pay for an Apple developer account and the app isn't notarized.
3. Go to System Settings → Privacy & Security and click **Open Anyway**.

Or build it yourself with Xcode installed:

```bash
git clone https://github.com/kaanuunl/WhyBlurry.git && cd WhyBlurry && scripts/build.sh && open dist
```

It never connects to the internet and doesn't need your password.

## Good to know

- Switching uses parts of macOS that Apple doesn't document. A macOS update can break the fixes.
- I only have two Samsung monitors to test with, both on USB-C. If yours acts weird, [open an issue](https://github.com/kaanuunl/WhyBlurry/issues/new/choose) and paste the report from the menu.
- Two identical monitors without serial numbers can't be told apart, so the signal shown for them may be off.
- A 27-inch 1080p monitor will never look like a MacBook screen. The app tells you when that's the reason.

From the terminal, `WhyBlurry.app/Contents/MacOS/WhyBlurry --report` prints the same report, and `--open-at-login` turns that on.

## Thanks

[GetVladimir's guide](https://gist.github.com/GetVladimir/c89a26df1806001543bef4c8d90cc2f8) on forcing RGB, which shows how many people run into this, and [monitor-rgb](https://github.com/Thominho/monitor-rgb), where I found the macOS calls for listing and switching signals.

## License

[MIT](LICENSE)
