# ZS2 Cheat GUI

An unofficial Windows utility for the solo ZERO Sievert 2 demo. This folder contains the GUI source, the executable launcher, and the build script.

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
