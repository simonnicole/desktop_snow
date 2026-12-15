# Desktop Snow

I'm working in lab but all I want to do is ski! So I brought a bit of snow to my laptop.

A little Mac menu bar app. Snow falls on your Mac's dock and piles up organically. When it gets too deep, a diligent little snowplow drives along the dock and clears the snow off.

The snow sits in an opaque layer but never blocks your clicks.

## Build and run

You need macOS 13 or later and Apple's command line tools. If you don't have them yet, run `xcode-select --install` once. You don't need the full Xcode app.

In Terminal, from this folder:

```
bash build-app.sh            # builds "build/Desktop Snow.app" and opens it
bash build-app.sh --install  # also copies it to /Applications
bash build-app.sh --share    # makes build/Desktop Snow.zip to send to a friend
```

A snowflake shows up in your menu bar. Click it for the controls. If the icon is hidden behind the notch, double-click the app again in Finder (or run `open "build/Desktop Snow.app"`) and the menu pops up where your pointer is.

## Menu bar controls

- **Snowfall:** off, light, medium or heavy.
- **Snow Piles Up on Dock:** turn this off to keep the falling snow but stop it settling on the Dock (no pile, no plow).
- **Plow comes when snow is:** shallow (8 pt), medium (14 pt) or deep (22 pt), measured as the average depth along the Dock. After each run the plow rests for at least 40 seconds.
- **Snow piles up:** at a natural pace or 4× faster. Only the build-up speeds up. The flakes and the plow always move at their normal speed.
- **Send the Plow Now** and **Clear the Dock**.
- **Hide Snow** / **Show Snow**.
- **Fit Snow to Dock Icons…:** without this, the app estimates how wide your Dock is. Turn it on and allow Desktop Snow under System Settings › Privacy & Security › Accessibility, and the snow will sit exactly on your Dock icons. If you rebuild the app later, you may need to turn that permission off and on again.
- **Fine-Tune Snow Position:** make the snow wider or narrower, 2 pt at each end, or move it up or down 1 pt at a time, so it lines up with your Dock exactly. The app remembers your adjustment.
- **Open at Login** (works once the app is in /Applications).

If your Dock is hidden or on the side of the screen, the snow settles along the bottom edge of the screen instead.

## How it's put together

- `Sources/DesktopSnow/SnowPage.swift`: the snow itself (flakes, pile physics, plow). It's the same engine as the approved browser preview and is drawn on a transparent canvas.
- `Sources/DesktopSnow/AppDelegate.swift`: the see-through, click-through window above the Dock, plus the menu bar menu and saved settings.
- `Sources/DesktopSnow/DockLocator.swift`: finds the Dock's position and width.

## Sharing with a friend

Run `bash build-app.sh --share`. It builds the app for both Apple silicon and Intel Macs and makes `build/Desktop Snow.zip`, with the app and a plain-language READ ME inside. Send that zip by iMessage, AirDrop or email. Your friend doesn't need any developer tools. Because the app isn't from the App Store, their Mac shows a one-time security warning, and the READ ME walks them through it (System Settings › Privacy & Security › Open Anyway).
