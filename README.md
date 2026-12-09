# Zero Sievert 2 Cheat GUI

An unofficial Windows utility for the solo ZERO Sievert 2 demo. This folder contains the GUI source, the executable launcher, and the build script.

<img width="699" height="1002" alt="powershell_ZLOIsBtb8m" src="https://github.com/user-attachments/assets/8c21c03d-3127-4fea-9df3-df53b450a480" />

<img width="697" height="970" alt="powershell_eC6kkakBBb" src="https://github.com/user-attachments/assets/359fe613-69dc-48f0-be25-47bf545a91cc" />

# ZS2 Cheat GUI

Unofficial Windows utility for the solo **ZERO Sievert 2** demo.

## Features

- **Health / Survival Stats** — direct value changer
- **Infinite food / water / thirst / health / stamina**
- **Backpack Duping (Slot 1)**
  - Auto-read: tracks current quantity as you add, remove, or swap stacks in slot 1
  - Set Quantity: apply desired amount (mouse wheel or arrow keys to adjust)
  - Manual mode: restores original split-and-scan workflow
  - After restarting the game, use **Capture Empty** + **Read Stack** to re-lock the target stack
  - Desired field accepts any positive whole number (values above signed 32-bit range wrap on write)

## Requirements

- Windows
- ZERO Sievert 2 Demo (solo, not co-op)

## Usage

1. Launch the game
2. Open the GUI
3. Use **Capture Empty** to find the target stack
4. Use **Read Stack** to lock onto it
5. Adjust quantity with mouse wheel or arrow keys
6. Click **Set Quantity** to apply

> **Note:** After restarting the game, you must re-capture the stack using Capture Empty + Read Stack.

## Version

v1.1 — updated code to find memory addresses better

---

*This is an unofficial tool. Not affiliated with UD_Pepo or the ZS2 team.*   

/../././././././///./...//././././//./././/.//././.././..../././/.//l/././.././/.//././././..///././/.

## SOURCE BUILDING

## Run

Open `ZS2-Cheat-GUI.exe`. The launcher prompts for administrator access and runs its embedded GUI script using Windows PowerShell.

## Edit and build

The GUI and game integrations are in `src/ZS2-Cheat-GUI.ps1`. The launcher source and Windows manifest are in the same directory. From this folder, run:

```powershell
.\build.ps1
```

The build uses the 64-bit .NET Framework C# compiler included with Windows and replaces `ZS2-Cheat-GUI.exe`. Close the GUI before rebuilding. Use `-OutputPath <path>` to build a separate copy.

To verify that an executable can parse and compile its embedded sources without opening the GUI or connecting to the game, run the executable with `--self-test`. An exit code of 0 means the check passed.

## Compatibility and license

The current data finders target the installed demo build. Game updates can change the layouts they recognize. The MIT license covers this utility’s source and documentation. Game files and assets are outside its scope.
