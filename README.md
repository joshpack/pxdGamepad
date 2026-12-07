# pxd Gamepad

A World of Warcraft addon that asks **"Switch to controller mode?"** when you plug in a controller.
Yes turns on Gamepad UI (the interface reloads). No does nothing. A small icon button lets you switch by hand too.

This is a fork of [Kinjara Input Swapper](https://github.com/Kinjara-EntityZero/KinjaraInputSwapper) by Kinjara (MIT licence, kept in `LICENSE`).

## What I changed and why

The original is a full settings-heavy addon. All I wanted was the popup that shows up when a controller is detected, so I cut everything else and rebuilt it small.

**Removed**
- The settings window (opacity, size, icon style, colour pickers, background, lock) and the saved options behind it.
- The key binding and the "prompt when a controller disconnects" option.
- The two icon styles and the keyboard icon.
- About 500 of the original ~600 lines of Lua. What is left is about 150.

Why: every option was one more thing to configure, look at and break. The addon only needs to answer one question when a controller shows up.

**Kept**
- The "controller connected" prompt, with a 5 second grace period after login so a controller that was already plugged in doesn't trigger it.
- The icon button for switching by hand. It always shows at full colour and full opacity, because the original's faded idle look was hard to find on screen. You can drag it, and it remembers where you put it.
- Waiting until combat ends before switching, so nothing is changed mid-fight.

**Changed**
- **Own flat popup** instead of Blizzard's `StaticPopupDialogs`, so nothing in the addon can be blocked as a protected action.
- **Controller input on the prompt:** the controller's bottom face button (A) is Yes and the right face button (B) is No, so you can answer without picking up the mouse.
- **Checks the result:** after switching it reads the setting back, prints what it is now in chat, then reloads the interface so the game applies it. The original assumed the game would reload by itself.
- **New icon:** drawn from scratch (neon controller on a dark badge) instead of the original keyboard/controller icon pair.
- **Renamed** to pxd Gamepad to match my other pxd addons.

## Install

Copy this folder to `World of Warcraft/<client>/Interface/AddOns/pxdGamepad`. Type `/pxdgamepad` to show the question by hand.

The setting it changes is `InputDeviceInterfaceStyle` (Options > System > Gamepad > Enable Gamepad UI).
