# Time Loop

A single-player puzzle game built with Godot 4.5.1 and GDScript. You have ten seconds per run. Each ghost replays the positions you recorded, letting you hold switches while your live player reaches the exit.

## Play

Open Godot 4.5.1, import `project.godot` from this directory and press **F5**. The four rooms use the Compatibility renderer and draw their graphics in code. No add-ons or external assets are required.

| Control | Action |
| --- | --- |
| WASD or arrow keys | Move and steer at lane junctions |
| R | Restart the current room and clear all ghosts |
| Enter | Advance after a win or restart after the final room |

Move to start the clock. Stay on a plate until the loop ends to record a ghost holding it. Release held keys after a rewind, then move to start again. Only the live player can win. Reaching the exit at exactly ten seconds is too late.

| Room | Runs | Goal |
| --- | --- | --- |
| First Echo | 2 | Leave a ghost on the plate to open the exit door. |
| In Concert | 3 | Keep both plates occupied together. |
| Crosscurrent | 3 | Record two plate routes and find a way through both walls. |
| Blue Hour | 2 | Record the blue switch, move to the waiting line and wait for SAFE before crossing. |

## Test

Run from the repository root with the Godot 4.5.1 executable on your PATH. Replace `godot` with its full path if needed.

```sh
godot --headless --path . --script res://tests/run.gd
```

The tests load the actual rooms and check movement, collisions, simultaneous plate occupancy, ghost replay, both recording orders in Crosscurrent, laser resets and progression. The game samples 500 positions at 50 Hz. Tick 499 can win and tick 500 times out.

## Export for Windows

Install matching Godot export templates. In Project > Export, add the Windows Desktop preset for x86_64 and choose Export Project. Enable Embed PCK for a single executable. Local export settings and generated files are excluded from version control.
