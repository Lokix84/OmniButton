# OmniButton: dialog windows

*Part of OmniButton. New to the plugin? Start with [Getting started](../../GETTING_STARTED.md).*

Part of the OmniButton plugin, with nothing extra to install. Ready-made dialog windows built from OmniButtons: popups (alert, confirm, choice), toasts, an RPG dialogue box and full-screen narration. Every window is a scene you can open, see and edit. Show them from code through the `OmniDialog` autoload, or drop a window into your scene and set it up in the Inspector.

## Quick start

1. Enable the plugin in **Project Settings > Plugins**. It adds the `OmniDialog` autoload. If you enabled the plugin before the dialog system existed, turn it off and on once. Only want the buttons? Turn off **Project Settings > omni_button/dialog/enable_autoload** and the autoload is removed; nothing else changes.
2. Call it from any script:

   ```gdscript
   await OmniDialog.say("Guard", "Halt! Who goes there?", "res://portraits/guard.png")
   if await OmniDialog.confirm("Open the gate?"):
	   OmniDialog.toast("The gate creaks open.")
   ```

3. Run `demo/omni_dialog_demo.tscn` (F6). One screen with a button for everything: popups, toasts, dialogue, narration, the story file, the base overlay, the looks and text speed. The **Windows** button switches between the `OmniDialog` autoload and windows dropped into the scene, and a log shows each call and what it returned.

Every class (`OmniPopup`, `OmniDialogueBox`, `OmniDialogRunner`, the `OmniDialog` autoload as `OmniDialogAutoload`, ...) has a help page in the editor: press F1 and type its name.

## What's in this folder

```
dialog/
├── windows/        USE: the windows. Drop them into a scene, or let OmniDialog create them.
│   ├── popup/          omni_popup.tscn         alert, confirm, choice
│   ├── toast/          omni_toast.tscn         short messages that go away on their own
│   ├── dialogue_box/   omni_dialogue_box.tscn  speaker, portrait, typing text, answers
│   │                   omni_character_stage.gd full size art on screen, visual novel style
│   ├── narration/      omni_narration.tscn     full screen text over an optional background
│   └── choice_rows/    omni_choice_rows.tscn   pick one per row, then Confirm
├── parts/          CUSTOMIZE SHAPE: the repeated pieces windows are built from
│   ├── omni_option_button.tscn   every popup button and dialogue answer
│   └── omni_toast_item.tscn      each toast
├── demo/           TRY IT: omni_dialog_demo.tscn (every feature on one screen),
│                   story/gate_story.json (example dialog file)
├── dev/            ONLY FOR PLUGIN WORK: automated tests (left out of downloads)
└── core/           LEAVE ALONE: what the windows are made of
    ├── omni_dialog.gd           the OmniDialog autoload
    ├── omni_dialog_runner.gd    OmniDialogRunner: plays dialog JSON files on windows
    ├── omni_dialog_file.gd      OmniDialogFile: loads and caches dialog JSON files
    ├── omni_dialog_validator.gd OmniDialogValidator: finds mistakes in dialog files
    ├── omni_dialog_theme.gd     OmniDialogTheme: what a look contains
    ├── overlay/                 omni_overlay.tscn: the base every window inherits
    └── text_window/             shared typing and answers logic for dialogue box and narration
```

## How do I...?

Find what you want to do, then the setting or field that does it. The **Inspector** settings are on the window: a dropped-in one, or its scene (`OmniDialog.get_dialogue()` and the like give you the autoload's, to set from code). Every setting is listed in [Every setting](#every-setting).

**Conversations**

| I want... | Do this |
|---|---|
| a conversation from code | `await OmniDialog.say(name, text)` for each line; a run of them reads as one conversation |
| a conversation written in a file | a dialog JSON file, played with `OmniDialog.play(file, key)` ([Dialog from JSON files](#dialog-from-json-files)) |
| a question with answers | `ask()`, or a `say` line with `choices`; the answer's stored by its `id` |
| a line only if the player chose something earlier | `if` / `if_not` on the line or option |
| a branch | an option's `next`, a confirm's `on_yes` / `on_no`, or a `goto` line |
| something to happen in the game mid-conversation | an `event` line, or `event` on a line or option, with `OmniDialog.register_event(name, handler)` |
| a pause between lines | a `wait` line |
| players to skip a scene | nothing: the Hold to skip button shows by itself while a file's entry plays. `"skippable": false` on the entry turns it off |
| the text to type slower or faster | **Text > Characters Per Second**, a line's `speed`, or `[speed=10]` in the text; players get `OmniDialog.text_speed_scale` |
| lines to move on by themselves | **Text > Auto Advance Delay**, or the player setting `OmniDialog.auto_advance` |

**Who's on screen**

| I want... | Do this |
|---|---|
| a small portrait in the box | **Portraits > Portrait Style** on **In Box** (the default), and a `portrait` on the line or in **Speaker Portraits** |
| two people facing each other in the box | **Portraits > Keep Portraits** on. Leave out `side` and the second speaker goes across from the first |
| full size characters standing on screen (visual novel) | **Portraits > Portrait Style** on **Stage**, and their art in **Stage > Speaker Art** (or a line's `art`) |
| a group scene, three or more people | the Stage. Leave out `side` and people even out across the two sides as they talk; give a `side` or `slot` to put someone in a particular place |
| someone on stage who hasn't spoken yet | `"enter"` on a line (or `stage_enter()` from code) |
| someone to walk off | `"leave"` on a line, or `stage_leave()`; `"clear_portraits": "left"` sends a whole side off |
| a different pose for one line | the line's `art` |
| no picture for one line, just the name | `"portrait": false` on the line |
| the person talking brought to the front | **Stage > Speaker To Front** on |
| someone who goes by two names to stand there once | **Stage > Speaker Ids** |
| art drawn facing right to face the middle from both sides | **Portraits > Flip Right Portrait** on |
| each speaker to sound different | **Voices > Speaker Sounds** and **Speaker Pitches**, or a line's `voice` |
| a picture behind narration | a `narrate` line's `background`, or a third argument to `play()` (`OmniDialogRunner.SCREEN` shows the screen as it was) |

**The window itself**

| I want... | Do this |
|---|---|
| the game to stop while it's open | **Window > Pause Tree** on |
| the pause menu to still open over it | **Window > Allows Pause Menu** on |
| a click outside it to close it | **Backdrop > Close On Backdrop Click** on |
| the game not dimmed behind it | **Backdrop > Show Backdrop** off, or a see-through **Backdrop Color** |
| it to slide in instead of fading | **Animation > Open Animation** / **Close Animation** |
| it over my HUD | **Project Settings > omni_button/dialog/layer_offset** |
| a different look (colors, font, shape) | **Look**, or **Project Settings > omni_button/dialog/theme** for every window ([Customizing](#customizing-from-least-to-most-work)) |
| its size and layout changed | a local copy of the scene: **Project > Tools > OmniButton - Make Local Copies** |
| it to read well on a phone held upright | the **Tall Screen** settings on the dialogue box, and `tall_text_scale` on the others |
| different sizes on PC, a phone held sideways and a phone held upright | `OmniLayout` (see below) |
| a key to advance or skip | **Text > Advance Action** and **Skipping > Skip Action** |

## Two ways to show a window

The method names are the same either way.

| | From code (autoload) | Dropped-in scene |
|---|---|---|
| Dialogue line | `await OmniDialog.say(name, text, portrait, side)` | `await $DialogueBox.say(name, text, portrait, side)` |
| Dialogue question | `var i := await OmniDialog.ask(name, text, answers, portrait, side)` | `var i := await $DialogueBox.ask(...)` |
| Narration | `await OmniDialog.narrate(text, background)` | `await $Narration.narrate(text, background)` |
| Acknowledge | `await OmniDialog.alert(text, title, ok)` | `await $Popup.alert(text, title, ok)` |
| Yes / No | `var yes := await OmniDialog.confirm(text, title, yes, no)` | `var yes := await $Popup.confirm(...)` |
| Choice | `var i := await OmniDialog.choose(text, answers, title)` | `var i := await $Popup.choose(...)` |
| Popup set up in the Inspector | — | `var i := await $Popup.show_configured()` |
| Toast | `OmniDialog.toast(text, duration, desktop)` | `$Toast.toast(text, duration, desktop)` |
| One pick per row | — | `var picks := await $ChoiceRows.choose_each(title, rows)` |

- `portrait` and `background` are a `Texture2D` or a resource path. `side` is `"left"` or `"right"`.
- `ask` / `choose` return the index picked. Canceling a choice returns `-1`, and canceling a confirm counts as No.
- **Desktop notifications:** pass `desktop = true` to `toast` (for example `OmniDialog.toast("Achievement unlocked: First Blood", 4.0, true)`) to also show it as a system notification, outside the game window. The in-game toast still shows. Keep it for the big moments, like achievements, and leave everyday toasts in the game. Turn on **Send Desktop** on the toast window to send every toast. **Desktop Title** sets the notification's title (empty uses the project name) and **Desktop Image** its picture (square, at most 512 pixels). `desktop_toast(text, title)` sends only the notification, and `desktop_clicked(text)` fires when the player clicks one. These use `DisplayServer.send_toast_notification`, which in Godot 4.8 only works on Windows; elsewhere only the in-game toast shows, and `OmniToast.desktop_supported()` tells you which. The first one sent adds a Start menu shortcut for the game if it has none, since Windows needs one to show notifications.
- **Pick one per row** (`windows/choice_rows/omni_choice_rows.tscn`, `OmniChoiceRows`): rows that each have a picture, a name and their own choices, like a level up for every character at once. Each row is `{"image", "text", "choices"}`, and a choice is a String or `{"title", "text", "icon", "info"}`. An icon (a texture or its path) sits at the left of its button with the text beside it. A choice with `"info"` gets a small "i" in a circle (`parts/omni_info_mark.gd`, `OmniInfoMark`): resting the mouse on it, tapping it, or pressing I (Y on a gamepad) on the choice opens a box that says more, without picking it, and the next tap or key closes it. The player picks one in every row, then **Confirm** (it's off until every row has a pick). `choose_each` returns the index picked in each row, like `[1, 0]`, and `confirmed(picks)` fires too. On a wide screen a row's choices sit beside its name and share the width; on a tall one they stack under it; more rows than fit scroll. All the choices share one text size, and one with long text gets taller. It can't be canceled unless you turn on **Close On Cancel**, and then canceling returns `[]`. `pick(row, choice)` and `confirm()` do the same from code. **Layout** in the Inspector sets the room left at the screen's edges, the picture size, the icon size and the name's width, and `tall_text_scale` makes the text that many times bigger on a phone held upright (the pictures, icons and the name's width grow with it). Keep it a whole number with a pixel font.
- A run of `say()` calls reads as one conversation: the box stays open between lines and closes after the last one.
- **Two speakers at once:** turn on **Portraits > Keep Portraits** on the dialogue box. Each side keeps its portrait until someone else speaks on that side, and whoever isn't talking is dimmed (**Listener Modulate**). Portraits clear when the box closes; `clear_portraits("left")` (or `"right"` / `"both"`) takes one off sooner, and so does a `say` line's `"clear_portraits"` field in a story file. With the autoload, set it from code: `OmniDialog.get_dialogue().keep_portraits = true`.
- **Portraits by speaker:** fill **Portraits > Speaker Portraits** (speaker name to a texture or path) and a line with no `portrait` uses its speaker's, so a story file only needs the name. A line's own portrait still wins. From code: `OmniDialog.get_dialogue().speaker_portraits["Guard"] = "res://portraits/guard.png"`. `"portrait": false` on a line shows just the name, with no picture, in the box or on the stage (someone who looks different in that scene, or is out of sight).
- **Voices by speaker:** fill **Voices > Speaker Sounds** (speaker name to an audio stream or path) and each speaker's text ticks with their own sound; anyone not listed uses **Typing Sound**. **Voices > Speaker Pitches** (speaker name to a number, 1 is normal) plays a speaker's sound higher or lower, so one sound file can give everyone a different voice. A `say` line's `"voice"` field (a sound's path) overrides the speaker's sound for that one line. From code: `OmniDialog.get_dialogue().speaker_sounds["Guard"] = "res://sounds/guard_blip.wav"`.
- **Facing the middle:** turn on **Portraits > Flip Right Portrait** to mirror the right side's picture, so portraits drawn facing right look toward the middle from both sides.
- **Visual novel stage:** set **Portraits > Portrait Style** to **Stage**. The portraits in the box hide, and full size art stands on the left and right of the screen behind the box instead.
  - **Places:** each side has 3 places, filled in the order people turn up. The first person stands at the outer edge, the next a step in toward the middle, the third another step in, each a little darker (**Depth Modulate**) and partly covered by the one before. Everyone is drawn the same size, so nobody's height is made up; **Back Scale** below 1 shrinks each later place if you want depth. **Stage > Front At Center** turns the order round (the first person nearest the middle). Up to 6 people fit on screen. **Art Height**, **Front X** (where the innermost place sits) and **Spacing** set how big they are and how much they overlap.
  - **Who stands where:** someone who talks steps onto the stage, on their `side` and in the front-most free place, and stays there until they leave or the box closes. Talking again with no `side` keeps them where they are. Someone new with no `side` goes to the side with fewer people (left on a tie), so the first two face each other and a third joins one of them. Give a `side` to place them yourself. A `slot` (0 to 2) puts them in that place; whoever stood there swaps with them. A full side sends its back person off for someone new. With **Speaker To Front** on, whoever talks swaps up to the front.
  - **Who's talking:** the speaker is at full brightness and drawn in front of everyone, even from the third place, while keeping their place. Everyone else is dimmed with **Listener Modulate**. A line with no name dims everyone.
  - **Art:** fill **Stage > Speaker Art** (speaker name to a texture or path), like Speaker Portraits. A line's own `art` wins (handy for a different pose), and anyone with no art stands in their portrait. Art drawn bigger than its own size (pixel art) keeps sharp pixels; turn off **Stage > Sharp Pixels** to smooth it.
  - **More than one name:** someone who speaks as both `"Dawn"` and `"Dawn Loftinsen"` would stand there twice. Fill **Stage > Speaker Ids** (each name to one id, like `"dawn"`) and both names are the same person on the stage.
  - **Walking on and off:** people slide in and out over **Move Time**. From code: `stage_enter(name, side, place, art)` puts someone up without them talking, `stage_leave(name)` takes them off, and `clear_portraits("left")` clears a side. In a story file, a `say` line's `"enter"` (a name, or `{ "name": "Miren", "side": "right", "slot": 1, "art": "..." }`, or a list of them) and `"leave"` (a name or a list) do the same before the line shows. Skipping still places everyone, so the stage is right when the skip stops.
  - **Edges:** art is never cut off by the screen's edge. When the outermost place's art would stick out, that whole side moves in, keeping its steps.
- **Tall screens (a phone held upright):** the dialogue box's **Tall Screen** settings take over while the screen is taller than it's wide, and turning the screen switches back and forth while the box is open.
  - **Text Scale** makes the name, the text and the answers bigger. The text area grows with it, so the same number of lines fit.
  - **Answers Below** (on by default) puts the answers under the text at the box's full width, instead of in the narrow column beside it. **Answers Max Height** is how much of the screen they can take before they scroll.
  - **Box Height** and **Side Margin** change the box's size and its gap from the screen's sides (0 and -1 keep the scene's).
  - **Stage Art Height**, **Stage Front X** and **Stage Spacing** replace the Stage settings of the same name, so the art can be smaller on a narrow screen.
- Every call can be awaited and returns when the window is done. A call made while a window is busy waits for its turn.
- **Autoload:** creates each window the first time it's needed and reuses it.
- **Dropped-in window:** uses its own Inspector settings, such as slower text or a different animation. Dropped-in windows are hidden until shown. Click the eye icon in the Scene dock to preview one while you edit.

### Text speed for players

`OmniDialog.text_speed_scale` is a player setting for every dialog window, including dropped-in ones: `1` normal, `2` twice as fast, `0.5` half as fast, `0` instant. Hook it to your options menu and save it with the player's settings:

```gdscript
OmniDialog.text_speed_scale = 0.0   # "Instant text" option
```

Without the autoload, set `OmniTextWindow.text_speed_scale`; it's the same shared value. Speeds written into the text with `[speed=...]` aren't scaled.

### Auto-advance for players

`OmniDialog.auto_advance` is the same kind of player setting. When it's on, every dialogue and narration line moves on by itself `OmniDialog.auto_advance_seconds` (2.5 by default) after its text has all shown. A window's own **Auto Advance Delay** still wins when it's set. Point a settings row at it with `"apply": "node:/root/OmniDialog:auto_advance"`, or set `OmniTextWindow.auto_advance` without the autoload.

### Above your game's UI

The windows sit on canvas layers 10 to 20. If your HUD is on a higher layer, set **Project Settings > omni_button/dialog/layer_offset**. It gets added to the layer of every window the `OmniDialog` autoload makes, so 290 puts them on 300 to 310.

### In the text

- BBCode: `[b]bold[/b]`, `[color=gold]gold[/color]`, `[wave]...[/wave]`.
- Timing tags: `[pause=0.5]` waits half a second, `[speed=10]` changes the typing speed, and `[/speed]` goes back to normal.

### Signals

- **Every window:** `opening`, `opened`, `closing`, `closed`, `canceled`.
- **Popup:** `button_pressed(index, text)`.
- **Dialogue box and narration:** `line_started(text)`, `line_revealed`, `line_finished(result)`.

## Dialog from JSON files

Write conversations in a JSON file and play them by key. Lines are shown on the same windows, with answers stored by id so later lines can react to them. `demo/story/gate_story.json` uses every feature, and the demo's **Story file** buttons play it both ways.

```gdscript
const STORY := "res://story/chapter1.json"
var answers := await OmniDialog.play(STORY, "gate")   # answers given during this entry
if OmniDialog.get_answer("business") == "trade":
	await OmniDialog.play(STORY, "market")
```

**Without the autoload**, make a runner and give it your own windows:

```gdscript
var runner := OmniDialogRunner.new()
runner.dialogue_box = $DialogueBox
runner.narration = $Narration
runner.popup = $Popup
runner.toast = $Toast
await runner.play(STORY, "gate")
```

**A backdrop for one entry.** Narration covers the whole screen, so by default its lines with no `background` sit on a plain backdrop. Pass a third argument to show something behind them for just this entry: a texture, a resource path, or `OmniDialogRunner.SCREEN` for a picture of the screen as it was when the entry started (like the fight that was just lost). Lines with their own `background` still win.

```gdscript
await OmniDialog.play(STORY, "intro", $Background.texture)
await OmniDialog.play(STORY, "defeat", OmniDialogRunner.SCREEN)
```

**Lines made in code.** `play_lines` plays a list of the same line objects without a file, for lines your game puts together or picks from its own data. They can't jump to other entries.

```gdscript
await OmniDialog.play_lines([{ "type": "say", "name": "Guard", "text": "Halt!" }])
```

### File format

A file is a JSON object of **entries** by key. An entry is a list of **lines**, played in order:

```json
{
  "gate": [
	{ "type": "say", "name": "Gate Guard", "portrait": "res://portraits/guard.png", "text": "Halt!" },
	{ "type": "say", "name": "Mira", "portrait": "res://portraits/mira.png", "side": "right",
	  "text": "Easy...[pause=0.4] we're [b]friends[/b]." },
	{ "type": "say", "name": "Gate Guard", "text": "State your business.",
	  "choices": { "id": "business", "options": [
		{ "text": "I'm here to trade.", "value": "trade", "set": { "guard_trust": 1 } },
		{ "text": "Just passing through.", "value": "passing", "next": "gate_passing" },
		{ "text": "Slip him 10 gold.", "value": "bribe", "if": { "has_gold": true } }
	  ]}
	},
	{ "type": "confirm", "id": "follow_guard", "text": "Follow him?", "on_no": "gate_wait" },
	{ "type": "goto", "next": "market" }
  ],
  "gate_passing": [ { "type": "say", "name": "Gate Guard", "text": "Then keep moving." } ]
}
```

An entry can also be an object, `{ "skippable": false, "lines": [ ... ] }`, for entry-wide options. `skippable: false` turns skipping off for that entry, for example for a tutorial.

| `type` | Shows | Fields |
|---|---|---|
| `say` (default) | dialogue box | `name`, `text`, `portrait`, `side`, `clear_portraits`, `choices`, `speed`, `voice`, and on the stage `slot`, `art`, `enter`, `leave` |
| `narrate` | narration | `text`, `background`, `choices`, `speed` |
| `toast` | toast | `text`, `duration` |
| `alert` | popup | `text`, `title`, `button` |
| `confirm` | popup (Yes / No) | `id`, `text`, `title`, `yes`, `no`, `on_yes`, `on_no` |
| `choice` | popup | `text`, `title`, `choices` |
| `event` | nothing | `name`, `args`, `wait` (default `true`) |
| `wait` | nothing | `seconds` |
| `goto` | nothing | `next`: the entry to continue at |
| `end` | nothing | stops the entry |

**On any line or option:**
- `if` shows it only when every listed answer matches. `if_not` hides it when any listed answer matches. A list matches any of its values, and `null` means "not answered yet".
- `set` stores values, such as `{ "has_gold": true }`.
- `event` fires a cue before the line shows, for example `{ "name": "shake" }`.

**`choices` group:**
- `id` names the answer.
- `options` is a list. An option is a plain string, or an object with `text`, `value` (default: its position), `next`, `set`, `if`, `if_not` and `event`.

**Text:** `name`, `title`, option text, and `yes` / `no` / `button` labels go through Godot's translations (`tr()`), so they can be translation keys.

### Answers

- Answers are stored by id: `OmniDialog.get_answer(id)` and `set_answer(id, value)`. A confirm stores `true` / `false`, and a canceled choice stores `-1`.
- To save: store `OmniDialog.get_answers()` with your save game, and pass it to `set_answers(...)` when loading.
- JSON numbers load as floats: an answer of `1` comes back as `1.0`. Conditions treat `1` and `1.0` as the same.
- Signals: `choice_made(id, value)`, `started(file, key)`, `finished(file, key, answers)`, `event_triggered(name, args)`.

### Events

An `event` line, or a line's or option's `event`, calls the handler you register for its name, with its `args`:

```gdscript
OmniDialog.register_event("shake", _shake_camera)
OmniDialog.register_event("give_item", func(item): inventory.add(item))

func _shake_camera() -> void:
    var tween := create_tween()
    ...
    await tween.finished   # the dialog waits until this finishes (unless the event says "wait": false)
```

Don't bind a runner into one of its own handlers, as in `register_event("x", _f.bind(runner))`. The runner keeps its handlers, so that's a reference loop and the runner never frees.

### Skipping

While a story entry plays, the dialogue box and narration show a **Hold to skip ▶▶** button. It's an `OmniButton` using its hold build-up: holding it until the fill completes fast-forwards the rest of the entry. It fills left to right in the color of the theme's pressed option, and a line on auto-advance waits while it's held.
- **Lines still count:** skipped lines aren't shown, but their `set` values, conditions and jumps still apply, so the game ends up where it would have.
- **Dropped:** `wait` lines and toasts.
- **Questions stop the skip:** skipping ends at the next question, which shows normally. A question is never skipped: skipping on one only shows the rest of it.
- **Events still run:** handlers can check `OmniDialog.is_skipping()` to jump straight to their end state instead of animating.
- **Other ways to skip:** a key or button (set **Skipping > Skip Action** on the window to an InputMap action), or code: `OmniDialog.skip_entry()`, or `runner.skip()` on your own runner.
- **Settings and signals:** **Skipping > Show Skip Button** and **Skip Hold Time** are in each window's Inspector. Signals: `skip_started(file, key)` and `skip_stopped(file, key)`.
- **Code-driven conversations** (`say()` / `ask()` calls) have no skip button, because there's no entry to fast-forward.

### Checking files for mistakes

A typo in a dialog file doesn't stop the game; the line just behaves wrongly. To find mistakes before playing:

- **In the editor:** **Project > Tools > OmniButton - Check Dialog Files** opens a popup where you pick a folder (`res://` for the whole project); **Check** checks every dialog file in it and its subfolders, and shows the report in the popup and the Output panel.
- **From code:** `OmniDialog.check_file("res://story/chapter1.json")` prints the report and returns the problems. `OmniDialogValidator.check_file(path)` does the same without the autoload.

It reports:
- **Errors:**
  - unknown line types;
  - `next` / `on_yes` / `on_no` / `goto` pointing to an entry that doesn't exist;
  - missing text;
  - options without text;
  - portraits, art or backgrounds that don't exist;
  - a `side` other than left / right, or a `slot` other than 0, 1 or 2;
  - an `enter` without a name, or a `leave` that isn't a name or a list of names;
  - malformed `choices`, `if`, `set`, `event` and `wait`.
- **Warnings:**
  - misspelled or unused fields (`"nmae"`);
  - questions without an `id` (the answer isn't stored);
  - conditions on ids that nothing in the file stores.

Each problem says which entry and line it's on, for example `gate, line 4`.

### Notes

- Files under `res://` are loaded as Godot JSON resources, so they work in exported games. `user://` files (for example downloaded or modded dialog) are read directly.
- Entries play one at a time. A `play()` call made while another is playing waits for its turn.
- `OmniDialog.stop()` ends the playing entry.
- A `goto` loop is stopped after 10,000 lines, with an error printed.

## Customizing, from least to most work

1. **Inspector on a window.** Select a dropped-in window, or open its scene. Each window has the same groups:
   - **Window:** start open, pause the game while open.
   - **Look:** this window's look.
   - **Animation:** open and close animation and timing.
   - **Backdrop:** dim the game, click outside to cancel.
   - **Input:** cancel action, keep focus inside.

   Plus the window's own settings:
   - **Popup:** title, message, buttons, typing the message.
   - **Toast:** duration, how many show at once, click to dismiss, and `tall_text_scale` for bigger text on a phone held upright (the look's body text size times it; the toast widens as far as the screen goes and grows taller when its text wraps).
   - **Dialogue box and narration:** text speed, auto-advance, typing sound.

   Every setting is listed in [Every setting](#every-setting).

2. **A look** (`../style/looks/*.tres`, an `OmniDialogTheme`). Colors, fonts, panel and button styles for every window at once. A look is a **palette** (background, surface, border, accent, text, muted and a few more colors), a **shape** (corner radius, border width, slant, shadow, padding) and a **font**; it builds every button state, panel, toast, slider and text style from those. Drop a shape from `../style/pieces/` into one of its **Pieces** slots to change just that part.

   Inside the windows, the look always wins over styles set in the `parts/` scenes.

   **To make a look** (full guide, including what a look must have: [`../style/README.md`](../style/README.md)):
   1. Copy one with **Project > Tools > OmniButton - Make Local Look** (Bold, Modern, Retro or Minimal), or duplicate a file in `../style/looks/`.
   2. Open `demo/omni_dialog_demo.tscn` and drag your file into its root's **Your Look**.
   3. Run the demo (F6) and press **Look** until it shows "Yours". Open any window to see it.
   4. Edit the `.tres` in the editor and save. Click back into the running demo: it reloads your look, so the next window you open shows the change.
   5. Use it: point **Project Settings > omni_button/dialog/theme** at it, set one window's **Look**, or call `OmniDialog.set_dialog_theme(load("res://my_look.tres"))` at runtime.

3. **Shape.**
   - Edit a scene in `parts/` to change every button or toast, such as size or padding.
   - To rearrange one window, use **Project > Tools > OmniButton - Make Local Copies**. Pick the window, **Inherited** (saves only what you change and keeps up with plugin updates) or **Standalone** (a full copy you can change completely) and a folder outside `addons/`. It makes the scene, points **Project Settings > omni_button/dialog/popup_scene** (or `toast_scene`, `dialogue_scene`, `narration_scene`) at it and opens it. Keep the root's script and the nodes it looks for (title, message, buttons, body); hide the ones you don't want rather than deleting them. **Copy all files in this folder** copies every window and menu at once as `my_<name>.tscn`, skipping files already there; with **Use it in the game** ticked it points every setting at the copies (the options screen setting gets the stylized copy if the game uses a stylized one now). From code: `OmniSceneCopy.make_all("res://ui/")`.
   - To make a new kind of window (shop, inventory, pause screen), inherit `core/overlay/omni_overlay.tscn` and put your controls under `Root/Panel/Content`. `OverlayA` and `OverlayB` in the demo scene show how.

## Every setting

Each window's Inspector settings, by group. Hover one in the Inspector for the same help.

### Every window

| Group | Setting | What it does |
|---|---|---|
| Window | **Start Open** | opens as soon as the scene is ready |
| | **Modal** | takes focus, reacts to cancel and can pause the game. Toasts are the only windows with it off |
| | **Pause Tree** | pauses the game while it's open |
| | **Allows Pause Menu** | the pause menu can still open over it, so the player can get to options or quit without finishing it. Closing the pause menu leaves the game paused under this window |
| | **Fit To Screen** | scales the window to the game's resolution (from `reference_size`); off lays it out in the game's own pixels |
| Look | **Dialog Theme** | this window's look; empty uses the project's |
| Animation | **Open Animation** / **Close Animation** | None, Fade, Scale, Slide Up or Slide Down |
| | **Animation Duration** | seconds; 0 shows and hides right away |
| | **Slide Distance** | how far the panel moves for the slides, in pixels |
| Backdrop | **Show Backdrop** | dims the game and blocks clicks to it while open |
| | **Backdrop Color** | the dimming's color and strength |
| | **Close On Backdrop Click** | a click outside the panel cancels |
| Input | **Close On Cancel** | the cancel action closes it |
| | **Cancel Action** | the InputMap action that cancels; empty turns it off |
| | **Trap Focus** | keyboard and gamepad focus stay inside it while it's on top |

### Dialogue box and narration

| Group | Setting | What it does |
|---|---|---|
| Text | **Characters Per Second** | how fast the text types; a line's `speed` wins |
| | **Auto Advance Delay** | moves on by itself this many seconds after the line's all showing; 0 waits for the player (or their `auto_advance` setting) |
| | **Advance Action** | the InputMap action that finishes the typing and moves on |
| Typing Sound | **Typing Sound** | plays as the text types; empty is silent |
| | **Typing Sound Every** | plays it every this many characters |
| | **Typing Pitch Variation** | a random pitch change each time (0.05 is 5%) |
| | **Typing Sound Bus** | the audio bus it plays on |
| Skipping | **Show Skip Button** | shows Hold to skip while a skippable file entry plays (top right of the screen) |
| | **Skip Hold Time** | how long it's held to skip |
| | **Skip Action** | an InputMap action that skips; empty turns it off |
| Options | **Option Button Scene** | the scene each answer is made from |

### Dialogue box

| Group | Setting | What it does |
|---|---|---|
| Portraits | **Portrait Style** | **In Box**: a portrait in the box. **Stage**: full size art standing on screen instead |
| | **Keep Portraits** | each side keeps its portrait until someone else speaks there, so two people show at once |
| | **Listener Modulate** | how whoever isn't talking is dimmed (in the box and on the stage) |
| | **Flip Right Portrait** | mirrors the right side's picture (and stage art) to face the middle |
| | **Speaker Portraits** | speaker name to their portrait, for lines with none |
| Stage | **Speaker Art** | speaker name to their full size art; anyone missing stands in their portrait |
| | **Speaker Ids** | speaker name to one id, for someone who goes by more than one name |
| | **Front At Center** | the first place on a side is nearest the middle instead of at the edge |
| | **Speaker To Front** | whoever talks swaps up to the first place on their side |
| | **Art Height** | how tall the art is, as a share of the screen's height |
| | **Front X** | how far the innermost place sits from its side's edge, as a share of the screen's width |
| | **Spacing** | how far apart the places are, as a share of the screen's width |
| | **Back Scale** | below 1 shrinks each place further back |
| | **Depth Modulate** | darkens each place further back |
| | **Move Time** | seconds to walk on, off and between places |
| | **Sharp Pixels** | pixel art drawn bigger keeps sharp pixels |
| Tall Screen | **Text Scale** | name, text and answers this many times bigger on a phone held upright |
| | **Answers Below** | the answers go under the text, full width |
| | **Answers Max Height** | the most of the screen the answers take before they scroll |
| | **Box Height** | the box's least height; 0 keeps the scene's |
| | **Side Margin** | the gap at the screen's sides; -1 keeps the scene's |
| | **Stage Art Height** / **Stage Front X** / **Stage Spacing** | the Stage settings on a tall screen |
| Voices | **Speaker Sounds** | speaker name to their typing sound |
| | **Speaker Pitches** | speaker name to the pitch it plays at (1 is normal) |

### Narration

| Setting | What it does |
|---|---|
| **Body Scale** | the text this many times the look's body text size |
| **Tall Side Margin** | the room at the text's sides on a tall screen; below 0 keeps the scene's |

### Popup

| Group | Setting | What it does |
|---|---|---|
| Content | **Title** | above the message; empty hides it |
| | **Message** | BBCode works; long messages wrap, then shrink to fit |
| | **Buttons** | the button labels, in order |
| | **Default Button** | which button has focus when it opens |
| Message Typing | **Type Message** | types the message out; clicking it shows the rest |
| | **Message Speed** | how fast it types |
| Cancel | **Allow Cancel** | the cancel action and backdrop clicks answer it with **Cancel Index** |
| | **Cancel Index** | what a cancel returns; -1 is none of the buttons |
| Buttons | **Max Buttons In Row** | more buttons than this stack up instead of sitting side by side |
| | **Option Button Scene** | the scene each button is made from |

`show_configured()` opens a popup with these settings and returns the button picked.

### Toast

| Group | Setting | What it does |
|---|---|---|
| Toasts | **Default Duration** | seconds a toast stays up without a duration of its own |
| | **Max Visible** | the oldest go when more than this show |
| | **Fade Time** | seconds to fade in and out |
| | **Opacity** | 1 is solid, lower lets the screen show through |
| | **Dismiss On Click** | a click or tap gets rid of it; off lets clicks go through to the game |
| | **Item Scene** | the scene each toast is made from |
| | **Tall Text Scale** | bigger text on a phone held upright |
| Desktop | **Send Desktop** | every toast is also a desktop notification (Windows only) |
| | **Desktop Title** / **Desktop Image** | the notification's title (empty: the project's name) and picture |

### Pick one per row

| Group | Setting | What it does |
|---|---|---|
| Content | **Title** | above the rows; empty hides it |
| | **Confirm Text** | the confirm button's text |
| Layout | **Edge** | the room between the window and the screen's edges |
| | **Image Size** / **Icon Size** | a row's picture, and a choice's icon |
| | **Name Width** | how wide the name beside the picture is; longer names wrap |
| | **Unpicked Alpha** | once a row has a pick, how faded its other choices are |
| | **Tall Text Scale** | bigger text on a phone held upright |

### Sizes per kind of screen (OmniLayout)

With `OmniLayout` loaded (see [Sizes per kind of screen](../style/README.md#sizes-per-kind-of-screen)), these knobs set the windows' sizes separately for a PC, a phone held sideways and a phone held upright:

| Knob | What it sets |
|---|---|
| `dialogue_text` | the dialogue box's text size, times this |
| `dialogue_height` | the dialogue box's height as a share of the screen (0 keeps the scene's) |
| `dialogue_art` | the stage art's height as a share of the screen |
| `narration_text` | narration's text size, times this |
| `popup_size` | popups drawn this many times bigger |

### Project settings

| Setting | What it does |
|---|---|
| **omni_button/dialog/enable_autoload** | adds the `OmniDialog` autoload; off removes it |
| **omni_button/dialog/theme** | the look every window uses unless it has its own |
| **omni_button/dialog/popup_scene**, **toast_scene**, **dialogue_scene**, **narration_scene** | the scene the autoload makes for each window (point them at your own copies) |
| **omni_button/dialog/layer_offset** | added to every autoload window's canvas layer, to sit above your HUD |
| **omni_button/dialog/reference_size** | the screen size the windows are laid out for; `(0, 0)` turns scaling off |

## How the windows behave

- **Focus:** keyboard and gamepad work everywhere, Enter / A presses and Esc / B cancels. Focus stays inside the top window and goes back to where it was when the window closes.
- **Stacking:** a popup opened over a dialogue box is on top. Only the top window reacts to cancel.
- **Sounds:** the dialogue box and narration can play a sound as text types: set **Typing Sound** in their Inspector (with how often it plays, a little random pitch, and its audio bus), and the dialogue box can give each speaker their own sound and pitch (see **Voices by speaker**). Popup and choice buttons click with the project's button sounds (**Project Settings > omni_button/sound**), while the text boxes you click to move on, and toasts, stay quiet. Backing out of a window with Esc or a backdrop click plays the cancel sound, but only when that does something (a popup that can't be cancelled stays quiet).
- **Toasts:** never take focus. A popup open at the same time keeps working.
- **Dialogue box:** keeps the same size the whole time. On a line with answers, the question types on the left and the answers appear on the right once it's done. Long answers wrap and share one font size. An answer that still doesn't fit gets taller, and the answer list scrolls.
- **Pausing:** windows keep working while the game is paused, and can pause it themselves (**Window > Pause Tree**).
- **Closing everything:** `await OmniOverlay.close_all()` closes every open window, the top one first, like when leaving a game for its title screen. `OmniOverlay.get_top()` is the window on top, or null.
- **Any game resolution:** the windows are laid out for a 1152x648 screen and scale to your game's resolution, so they take the same share of the screen at 320x180, 640x360 or 1920x1080. This works best with **Project Settings > Display > Window > Stretch > Mode** set to `canvas_items`, which keeps text sharp. If you lay your windows out for a different size, set **Project Settings > omni_button/dialog/reference_size** to it; `(0, 0)` turns scaling off for every window, and **Window > Fit To Screen** turns it off for one. On a tall screen (portrait, see `display/orientation` in the menus README) the reference turns on its side, so a window keeps its size and gets the height to lay out in. A window that sizes itself to the screen (the whole width less a margin, say) reads the screen's size in its own units from `get_room()`.
