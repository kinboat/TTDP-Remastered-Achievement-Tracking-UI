# Achievement UI Tracker

A mod for **Thief: The Dark Project Remastered** that shows achievement progress during a mission.

Press **F10** to show or hide the panel. It shows:

- **Loot** collected in this mission out of the mission's total possible loot
- **Playthrough progress** for Rest in Pieces, Pleasant Dreams, Subtle Entrance, Breaking and Entering, Spend money to make money, Aerial Assault and Lights Out
- Whether the run is **still eligible** for Pacifist, Master Thief and Expert. Runs started from mission select are shown as ineligible for Pacifist and Master Thief.

F10 is unbound in the game's default controls. The panel hides along with the rest of the interface.

## Install

### From the Steam Workshop

Subscribe to the mod on the Steam Workshop. The game installs it for you.

### From a GitHub release

1. Download `achievement_ui_tracker.kpf` from the [Releases](../../releases/latest) page.
2. Open the game's install folder: in Steam, right-click **Thief: The Dark Project Remastered** and choose **Manage > Browse local files**.
3. Open the `mods` folder there. Create it if it doesn't exist.
4. Put `achievement_ui_tracker.kpf` in `mods`. Don't unzip it; the game reads the `.kpf` as-is.
5. Start, or restart, the game.

To update, replace the file with the newer one. To uninstall, delete it.

### Build from source

```powershell
.\build.ps1            # builds achievement_ui_tracker.kpf
.\build.ps1 -Install   # also copies it into the game's mods folder
```

`-Install` assumes the default Steam path (`C:\Program Files (x86)\Steam\steamapps\common\Thief The Dark Project Remastered`). Edit `build.ps1` if your game is installed elsewhere.

## How it works

The script (`mod/sq_scripts/achievement_ui_tracker.nut`) draws a Squirrel overlay and reads the game's own stat counters (quest variables). The game adds a mission's stats to the playthrough totals only when the mission ends, so live progress is the playthrough total plus the current mission's count. Live loot is the value of the loot the player is carrying.

Loot totals per mission are stored in a table at the top of the script, checked against the game's own end-of-mission screens on Expert. Fan missions don't have totals, so they show `?`.

**The Lost City** always shows a total of 3205. That total includes the three masks for the Side Quest achievement, which are only worth anything if you buy the papyrus from Gervasius in the shop before the mission. If you skip the papyrus, the game's own total for the mission is 2845, so the panel's total will be 360 higher than you can collect.
