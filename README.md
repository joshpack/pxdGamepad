# Kinjara Input Swapper

A small, movable on-screen button for **WoW Forever** that switches between **Keyboard** and **Controller (Gamepad UI)** modes with one click. You don't have to dig through *Options → System → Gamepad (Alpha) → Enable Gamepad UI* every time you pick up or put down a controller.

![The button's Keyboard-mode and Controller-mode icons](screenshots/button.png)

*The button shows the mode you're currently in: Keyboard (left) or Controller (right).*

## Features

- **One-click swap** between Keyboard and Controller mode, with a confirmation box so you don't switch by accident.
- **Prompts when a controller connects or disconnects.** You can choose whether to be asked about switching modes when a controller is plugged in or unplugged.
- **Shows the current mode.** The icon changes depending on whether you're in Keyboard or Controller mode.
- **Fades out when you're not using it.** The button stays nearly invisible until you mouse over it. You can set how visible it is.
- **Can be customized:**
  - Icon size
  - Icon style: **Colored**, **White**, or **Custom**, which tints the white icons any color you pick from a color wheel
  - An optional background, with its own color and opacity
- **Movable and lockable.** Drag the button anywhere on screen and lock it in place.
- **Key binding support** if you'd rather use a key than click.
- **Settings are saved** between sessions.

## Installation

1. Download the latest release, or click **Code → Download ZIP** on this page.
2. Extract it into your WoW Forever AddOns folder:
   ```
   World of Warcraft\<your WoW Forever folder>\Interface\AddOns\
   ```
3. **Make sure the folder is named exactly `KinjaraInputSwapper`.** GitHub ZIP downloads are named `KinjaraInputSwapper-main`, so rename the folder, or the game won't load the addon.
4. The final layout should look like this:
   ```
   Interface\AddOns\KinjaraInputSwapper\KinjaraInputSwapper.toc
   Interface\AddOns\KinjaraInputSwapper\KinjaraInputSwapper.lua
   Interface\AddOns\KinjaraInputSwapper\icons\...
   ```
5. Fully restart the game. A `/reload` isn't enough for a newly installed addon.

## Usage

| Action | What it does |
|---|---|
| **Left-click** | Asks to switch to the other mode (Keyboard ↔ Controller) |
| **Left-drag** | Moves the button (when unlocked) |
| **Right-click** | Opens the settings window |
| **Hover** | Fades the button in and shows a tooltip with the current mode |

> **Note:** Switching modes **reloads your interface**. This is normal. The game reloads the UI whenever the Gamepad UI setting changes, including when you change it from the Options menu.

### Key binding

To swap with a key instead of clicking, open *Options → Keybindings → AddOns → Kinjara Input Swapper* and bind **Toggle Gamepad UI**.

You can also use this in a macro:
```
/run KinjaraInputSwapper_Toggle()
```

## Settings

Right-click the button to open the settings window.

![Settings window](screenshots/settings.png)

| Setting | Description |
|---|---|
| **Icon opacity** | How visible the button is when your mouse *isn't* over it (0–100%). It always fades to full when you hover over it. |
| **Icon size** | Size of the button (24–160). |
| **Icon style** | **Colored**, **White**, or **Custom**. Custom tints the white icons with a color you choose; click the color square to open the color wheel. |
| **Show background** | Adds a solid square behind the icon. Click the color square to choose its color. |
| **Background opacity** | How solid the background is. |
| **Lock button position** | Stops the button from being dragged. |
| **Prompt to swap when controller connects** | Asks to switch to Controller mode when a controller is connected. |
| **Prompt to swap when controller disconnects** | Asks to switch to Keyboard mode when a controller is disconnected. |

![Prompt shown when a controller connects](screenshots/prompt-connected.png)

## Using your own icons

The icons live in the `icons` folder:

```
icons\color\icon_keyboard.tga      (Colored style, Keyboard mode)
icons\color\icon_controller.tga    (Colored style, Controller mode)
icons\white\icon_keyboard.tga      (White and Custom styles, Keyboard mode)
icons\white\icon_controller.tga    (White and Custom styles, Controller mode)
```

To replace them, save your images with the same names. Requirements:

- **Format:** `.tga` (or `.blp`). WoW doesn't reliably load PNG or JPG.
- **Size:** square, with a power-of-two width such as 64, 128, 256 or 512. **128×128** or **256×256** is plenty.
- **32-bit with an alpha channel**, so transparency is kept.
- **Uncompressed:** turn off RLE compression when saving.
- **White icons should be pure white.** The Custom style multiplies the color in, so grey areas come out darker.

Fully restart the game after adding or replacing image files.

## Troubleshooting

**The addon shows as "Incompatible" or "Out of date."**
WoW Forever's interface version may have changed. Type `/run print((select(4, GetBuildInfo())))` in chat, and if the number doesn't match the `## Interface:` line in `KinjaraInputSwapper.toc`, update that line or open an issue.

**The button is a green square.**
The icon file for that mode and style is missing or misnamed. Check the `icons` folder names above, then fully restart the game.

**I can't find the button.**
At low opacity it's very faint. It starts just above the center of the screen. Sweep your mouse around that area, and it will fade in when you hover over it.

**Transparent areas of my icon show up black.**
The image was saved without an alpha channel. Re-save it as a **32-bit** TGA.

**No prompt appears when I connect my controller.**
Connections in the first few seconds after login or a reload are ignored on purpose, so you aren't prompted after every reload. If it never prompts, your client may not be sending controller events to addons.

## Compatibility

- Built for **WoW Forever** (interface version `16001`).
- Toggles the `InputDeviceInterfaceStyle` setting, which is behind the *Enable Gamepad UI (Alpha)* option.

## License

[MIT](LICENSE)
