# MARKED: kitchen + stream world

**Play:** Windows: double-click `PLAY.bat`. WSL: `GALLIUM_DRIVER=d3d12 ../demo/tools/Godot_v4.8-stable_linux.x86_64 --rendering-driver opengl3 --path .`

| Where | Keys |
|---|---|
| Kitchen | A/D walk, E talk to Mom / Dad / Hannah or look at the drawing |
| Stream world | WASD or arrows walk, E use |
| Any time | Space / Enter / click = next line, 1 2 3 = pick, Esc = quit |

Flow: title, Mark walks into breakfast, friction, free talk (Mom's "Never mind" ends it), white stream world with Wren on the thread, door, end card.

**All dialogue is in `dialogue.gd`.** Edit a line, save, run. No other file needs to change.

`art/` holds the sprites cut from the two Gemini contact-sheet PDFs (names match the sheet). Dev flags (after `--`): `--auto` plays hands-free, `--shots=<folder>` saves screenshots, `--dev=free|iso` jumps to a scene.

Known gaps: Mark's iso sheet is a turnaround, not an 8-direction walk, so he uses side-walk + front/back views; Hannah's chair is cut out of her seated sprite (ask the artist for a clean one); web/phone build and sound not done.
