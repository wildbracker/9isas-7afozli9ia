# 9isas-7afozli9ia

Help a heartbroken stranger find Zarzour. He’ll help you in return by pulling the nails out of the pier.

This first-person horror comedy starts on Sidi Beach, winds through the medina, caverns and Wind Pass, and ends at a wedding villa. Four characters speak Moroccan Darija. The expanded dialogue has Darija subtitles. Five hidden wedding photos affect the ending. There are three endings.

![A conversation at the wedding villa](docs/reunion.jpg)

![Zarzour in the reunion scene](docs/zarzour.jpg)

## The cliff trials

![Bell Souk](docs/trial189.jpg)
![Knife Aqueduct](docs/trial233.jpg)
![Hall of Lies](docs/trial282.jpg)

Repeat the bells, then reverse their sequence. Watch the pendulums before committing to a jump. Remember which tiles lied on the way in, because the return chase uses the same hall.

## Play

Import `project.godot` in **Godot 4.8** and press F5. Choose **New game**. The models, music and fonts are included. Blender is only needed to rebuild the art.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move and look | WASD and mouse or arrows | Left and right sticks |
| Run | Hold Shift | LB |
| Jump | Space | A |
| Interact or advance dialogue | E or left-click | X |
| Bag | Tab | Y |
| Retry checkpoint | R | Back |
| Pause | Esc | Start |

Both locks require a keyboard. Copy all six letter seals and six numbered seals with E. Press N to review your notes and pair matching symbols. Type the code at each lock, use Backspace to edit, Delete to clear, Enter to submit and Esc to cancel.

In the cave, aim at a crate and press F to carry or drop it. Left-click throws it. Match each scale's weight, then stand on each side and press G to rotate the shadow between the gold studs. Press E on the left plate to confirm.

Look for gold exclamation marks. Jump near the edges of planks and release sprint for short gaps. The red flags mark automatic checkpoints. **Continue game** restores the last checkpoint, puzzle progress, photos, bag and hydration from `user://reunion.json`. Starting a new game replaces that slot. Use **Options** for look speed, master volume, Darija voice volume and camera shake. Set the voice slider to zero to keep the subtitles without speech. Advancing a line immediately stops its recording.

The transformation and pursuit include flashes and distortion. Turning camera shake off also disables the distortion.

## Project layout

- `scenes/first.tscn` runs the whole journey. Both directions share the same geometry.
- `scripts/coast.gd` places the landmarks, puzzles and hazards. Distances increase inland along negative Z.
- `scripts/game.gd` manages interactions, the companion, chase, checkpoint recovery and endings.
- `scripts/story.gd` contains the dialogue. `scripts/hud.gd` displays the subtitles. `scripts/voice.gd` plays voice cues and lowers the music while someone speaks.
- `tests/route.gd` checks interaction targeting, gates, checkpoint persistence, the three endings and platform traversal. It uses a separate test save and drives the real physics controller between checkpoints.

Run the checks from the repository root.

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script tests/route.gd
godot --headless --fixed-fps 60 --script tests/trials.gd
godot --headless --fixed-fps 60 --script tests/voices.gd
godot --headless --fixed-fps 60 --script tests/motion.gd
```

## Rebuild the art

The character generator reads the repository's original `assets/7afozli9.zip` for 7afozli9 and the fisherman. Zarzour has his own modeled head and body built from the supplied portrait in `art/cast/zarzour.png`. To rebuild just Zarzour, append `-- --zarzour-only` to the first command and then run the wedding photo generator. Run these commands with Blender 5.1, in order, and reimport in Godot. They overwrite the generated GLBs and photographs.

```sh
blender -b --factory-startup --python-exit-code 1 -P art/cast/build.py
blender -b --factory-startup --python-exit-code 1 -P art/coast/build.py
blender -b --factory-startup --python-exit-code 1 -P art/coast/extras.py
blender -b --factory-startup --python-exit-code 1 -P art/coast/trials.py
blender -b --factory-startup --python-exit-code 1 -P art/memories/build.py
```

## Credits

- Original scan, checkerboard menu art and VT323 styling from this project.
- Player, input and effects adapted from [Kenney Starter Kit FPS at cc46ba7](https://github.com/KenneyNL/Starter-Kit-FPS/tree/cc46ba7b2b14275916429df7fdf7692f431902f2). [MIT license and CC0 asset notes](assets/kenney/README.md).
- [VT323](assets/VT323/OFL.txt) and [Noto Sans Arabic](assets/fonts/OFL.txt) under the SIL Open Font License.
- Original music and synthetic Moroccan Darija performances generated with OpenAI Sound. The transformed voice layers detuned copies of the same performance with short echoes.
