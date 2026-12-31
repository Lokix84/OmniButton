# Menus

*Part of OmniButton. New to the plugin? Start with [Getting started](../../GETTING_STARTED.md).*

A title screen, a pause menu, an options screen, a catalog screen (shops, bestiaries, boards) and a save slots screen, ready to drop into a game. They share the dialog windows' looks, so menus and dialogs always match, and the player's settings (volume, window mode, text speed) are saved and applied for you.

To see them, open `demo/omni_menus_demo.tscn` and press F6: a tiny game with a title screen, play, Esc or the controller's Start button to pause, Options, and Quit to title.

The demo shows every setting working:
- **Volume:** it plays a soft music loop on a "Music" bus and a click on an "SFX" bus. It adds those buses while it runs, if your project has none, so the sliders are audible.
- **Text speed:** T (or Y on a controller) shows a line of dialogue, typed at the speed you chose.
- **Live readout:** a panel at the left edge lists the current settings and the bus levels they set.
- **Style and look:** its options screen has a **Demo** tab (two settings of the demo's own) to switch between the panel menus and the full-screen stylized ones, and between the Modern, Retro, Bold and Minimal looks.
- **Your own look:** drag a look `.tres` into the root node's **Your Look** slot and run the scene. It starts on your look (**Yours** in the Demo tab). Edit the `.tres` and save, then click back into the running demo and it reloads it. This is the place to try a look's stylized menu colors (`accent_color`, `menu_band_color` and the rest), which the dialog demo doesn't show.
- **Window mode and VSync:** these only change a game running in its own window, not the editor's embedded game view. To try them, turn off **Embed Game on Next Play** in the Game tab.

## The three menus

| Scene (in `screens/`) | What it does | Connect |
|---|---|---|
| `omni_title_menu.tscn` | Your game's title with Start, Continue, Options and Quit. Opens by itself, covers the screen. | `start_pressed`, `continue_pressed` |
| `omni_pause_menu.tscn` | Opens on Esc or the controller's Start button during play and pauses the game. Resume, Options, Quit to title (asks first). | `quit_to_title` (or set `title_scene`) |
| `omni_options_menu.tscn` | Tabs for Audio, Display and Gameplay. Changes apply at once and are saved when it closes. | nothing needed |

### Title screen

Drop `omni_title_menu.tscn` into your title scene and set **Title** to your game's name.

```gdscript
func _ready() -> void:
	$OmniTitleMenu.can_continue = SaveGame.exists()
	$OmniTitleMenu.start_pressed.connect(func(): get_tree().change_scene_to_file("res://level_1.tscn"))
	$OmniTitleMenu.continue_pressed.connect(SaveGame.load_and_play)
```

- **Continue** is hidden until you set `can_continue`.
- **Options** opens the options screen and **Quit** quits, with no code. Quit is hidden on the web and on iOS, where games can't quit themselves. Android shows it.
- Cancel doesn't close the title screen.
- `close_on_start` (on) closes it when Start or Continue is pressed. Turn it off if you change scenes yourself.

### Pause menu

Drop `omni_pause_menu.tscn` into your level (or player) scene. That's all: during play, Esc or the controller's Start button opens it and pauses the game (`get_tree().paused`). Esc / Start again, cancel or **Resume** closes it and unpauses.

- **Only when nothing else is open.** It won't open over a dialog window, a popup or another menu, or when the game is already paused. The exception is a window with `allows_pause_menu` on (an `OmniOverlay` setting): the pause menu opens over it, for a window that holds up play for a while, like a level-up pick. The pause action passes through that window to the menu, and closing the menu leaves the game paused under the window. `can_pause()` tells you whether the menu may open right now.
- **Quit to title** asks first (`confirm_quit`, `quit_question`), then changes to **Title Scene** if you set one, and emits `quit_to_title`.
- **Quit game** is there but hidden (`show_quit_game`).
- **Room for your own panel.** `side_room` keeps a share of the screen's width free at the right, for something the game shows next to the buttons (a squad's gear, a map), and `bottom_room` a share of the height at the bottom (the same panel under the buttons on a tall screen). A look whose pause menu is a popup centers it in what's left. Set it before the menu opens; add your panel under the menu's `Root`.
- Change the keys with `pause_action` (default `ui_cancel`, i.e. Esc) and `pause_button` (default Start). Call `pause()` / `resume()` from code. Turn off `open_on_pause` for cutscenes.

Remember that a paused game stops nodes that aren't set to keep running: things that must keep moving while paused (the pause menu itself does) need **Process > Mode > Always**.

### Options screen

The title and pause menus open it on their own: each makes one the first time (from **Project Settings > omni_button/menus/options_scene**). To share one, drop `omni_options_menu.tscn` into the scene and point both menus' **Options Menu** at it (the demo does this). From code, anywhere: `OmniMenus.open_options()`.

Controls: the d-pad / arrows move between rows. On a slider, left / right changes it. On a choice or an On / Off row, left / right steps through the values and confirm steps forward. The shoulder buttons switch tabs. Cancel or **Back** closes and saves. **Reset to defaults** resets the page that's showing (it's hidden on pages with no settings). A page with more rows than fit on the screen scrolls, and the focused row stays in view (`page_screen_margin` sets the space kept free above and below the panel, and at the sides: on a screen too narrow for the panel, like portrait, it shrinks to fit, the tabs go in as few rows as fit (two, usually), long setting names wrap, and the panel takes the screen's full height). `tall_text_scale` makes the text and buttons that many times bigger on such a narrow screen and puts each row's name above its control, which then takes the whole width. A custom page scales its own buttons and sizes by `text_scale()`, the scale in use. Keep it a whole number with a pixel font. When a choice wouldn't fit across the page, or two tabs across the panel (a wide font), it drops a whole step at a time, down to 1. On a touch screen, drag a page to scroll it, tap a row to pick it, and tap or drag a slider to set it.

**Pages of your own.** For a tab that isn't a list of settings, like credits or dev tools, give it a scene (or a function that makes a Control). It's made fresh each time the options screen opens, and gets a tab after the settings pages:

```gdscript
OmniOptionsMenu.define_page("Credits", preload("res://ui/credits.tscn"))
OmniOptionsMenu.define_page("Dev", preload("res://ui/dev_tools.tscn"), {"visible": func(): return OS.is_debug_build()})
```

- `visible` is checked each time the screen opens, and leaves the page out when it says `false`.
- If the name is already a settings page (`"Gameplay"`), the content goes under that page's rows instead of getting its own tab.
- Defining a page again replaces it. `OmniOptionsMenu.remove_page("Dev")` takes it out.
- Switching to the tab focuses the first control on it that can take focus.

## Stylized full-screen menus

Each menu also comes as a full-screen stylized version: bold angled bands sweep across the screen, the title and items are set in a big bold slanted font, the selected item gets a slanted accent shape behind it (with a little pop), and the items appear one after another when the menu opens.

| Scene (in `screens/`) | Layout |
|---|---|
| `omni_title_menu_stylized.tscn` | Full screen: the title at the top left, the items stepping down along the bands on the right. |
| `omni_pause_menu_stylized.tscn` | Angled split: a slanted plate on the left holds the menu, and the paused game stays visible on the right. On a tall screen it covers the screen instead, the items wide and centered (`when_tall`). |
| `omni_options_menu_stylized.tscn` | The options screen on a dark slanted plate over full-screen bands. |

They use the same scripts as the panel versions, so the signals, settings, input and behavior are identical: use one instead of the other and nothing else changes. The stylized title and pause menus open the stylized options screen (their **Options Scene** setting).

**Colors** come from the look's **Stylized Menus** group: `accent_color` (the selected-item shape and stripes), `accent_text_color`, `menu_background_color`, `menu_band_color`, `menu_text_color`, and `menu_font` (empty: the look's font, made bold and slanted). Modern (blue), Retro (gold, pixel font) and the high-contrast **Bold** look (red, black and white, with slanted buttons in dialogs too) all set them.

**Tuning** is on the `Stylizer` node in each scene (`OmniMenuStylizer`): title and item size, how far the text leans (`slant`), the width and height of each item (`item_size_px`), the sweep time, the delay between items, and the select pop. If any item's text is too wide for `item_size_px`, the whole list drops to half the item size, which keeps a pixel font crisp. Three settings change that. `item_size_from_look` takes the text size from the look's `font_size` in place of the item size. `widen_to_fit` widens every item to the widest text in place of halving it, so a wide font such as Kenney Rocket stays at its crisp size; it stops at the screen's width, and an item still too long wraps onto more lines and gets taller. `wrap_to_fit` wraps a long item onto more lines and makes only that item taller, so every list keeps one text size. `center_items` puts that menu's items in the middle of their plate, straight down with their text centered, whatever the look says. `center_text` only centers each item's text on its button; the list keeps the look's stair step and place. `popup_like_pause` makes a menu that isn't the pause menu (a hub's menu bar, say) a popup in the middle of the screen when the look's `pause_layout` is POPUP; with the other layouts it keeps the scene's. `layout_like_pause` lays a menu out like the look's pause menu whatever its layout is (a popup, the whole screen or the scene's plate), for a screen that stands in for the pause menu, such as a game over screen. `when_tall` sets what a menu does on a tall screen (a phone held upright): `SAME` keeps its layout, `FULL_WIDTH` covers the screen with the title on top and the items centered as wide as the screen leaves (the stylized pause menu's), and `BOTTOM` puts the menu across the bottom of the screen with items just as wide, so the top shows what's behind it (a hub's map); `tall_share` is how much of the height it takes (half by default). `tall_text_scale` makes the item text and the items' height that many times bigger on a tall screen, for bigger text to tap on a phone, with any `when_tall` (`SAME` keeps the layout); the title grows too, as far as it still fits across the screen (a title too wide for the screen at any size shrinks until it fits); keep it a whole number with a pixel font, or its pixels come out uneven sizes. `tall_item_scale` sets the items' height apart from the text (0 follows `tall_text_scale`), say for shorter rows so a long list still fits. A popup layout keeps its text size unless `tall_popup_too` is on. It switches back and forth when the screen turns, and a popup layout stays a popup. On the `SPLIT` plate the items get narrower where they'd reach past its slanted edge (a tall screen's plate is narrow), highlight and all, and their text then fits the same way. The bands are an `OmniMenuBands` node (`FULL` or `SPLIT` shape; a look with `show_menu_bands` off hides the bands and keeps the background, and one with `straight_menus` on takes the lean out of the whole menu) and the item list an `OmniStaircaseContainer` (`step` sets the slant of the list). A menu's `animation_duration` of 0 turns all the motion off.

## The catalog screen

`omni_catalog_menu_stylized.tscn` (`OmniCatalogMenu`) is a full-screen "browse and do something" screen in the stylized style, for shops, crafting, bestiaries, quest boards and inventories: a big title with a small info line at the top right (money, materials), a row of tabs, a list of items on the left, and the picked item's details on the right (title, picture, text, a list of stats and action buttons). A picture behind it (`background`, like the location you're in) shows through the bands; `background_dim` sets how much the look's background covers it. On a tall screen (portrait) the list goes over the details in place of beside them, the list taking `stacked_list_share` of the height (0.35); `stack_when_tall` off keeps them side by side. The title and the info line stack there too, and a long title wraps, so a big title font can't push the screen past the edge. More tabs than fit across go in rows, about as many in each, on any screen. A tab row that would need more than `max_tab_rows` rows (3) first takes its text down a quarter step at a time on a tall screen, no smaller than on a wide one, and if it still needs more, stays one row that scrolls sideways. For bigger text on a phone, `tall_text_scale` on the menu scales the tabs, the details, the actions and the footer buttons on a tall screen, and the Stylizer's own `tall_text_scale` scales the list items and the title. Keep both whole numbers with a pixel font. At that size the footer's extra buttons share the row and a long one wraps onto two lines. A tab or an action can have an `icon` and a `tooltip`, with an empty `text` for just the icon, and `icon_size` sets how big (`action_icon_size` for actions that are only an icon). Icons from files are drawn without their see-through edge. List items take a `picture` in front of the text (their `icon` is the marker at the right end), stats take `{"icon", "tooltip"}` in place of a label or a value (or a list of them), `set_info(text, icon)` puts one before the info text, and an action with `"on": true` shows pressed in, for picking one or more of a few. `item_columns` above 1 lays the list out as a grid of even tiles with their text centered, for short items like "Ep 1". Your own details `content` scales too (its labels, drop-downs and their lists); for sizes of your own, like a row's widths or a picture, `text_scale()` gives the scale in use.

It doesn't know what the items are: you feed it and react to its signals.

```gdscript
var shop: OmniCatalogMenu = $Shop
shop.set_tabs(["Buy", "Sell"])
shop.set_items([{"id": "potion", "text": "Potion  -  20"}, {"id": "elixir", "text": "Elixir  -  300", "disabled": true}])
shop.set_info("Money: 240")
shop.item_selected.connect(func(item):
	shop.show_details({"title": "Potion", "text": "Heals [b]50 HP[/b].", "stats": [["Price", 20], ["Owned", 3]],
		"actions": [{"id": "buy", "text": "Buy"}]}))
shop.action_pressed.connect(func(action, item): print(action, " ", item))
shop.tab_changed.connect(func(tab): shop.set_items(items_for(tab)))
shop.open()
```

- **Items** are `{"id", "text", "disabled", "icon"}` (or plain text, whose id is the text in snake case). `icon` is a small marker at the right end of the item, like a check on finished ones. Disabled ones are greyed out but can still be picked, so the details can say why. `set_items` keeps the picked item when it's still in the list, otherwise picks the first; no items shows `empty_text`.
- **Details** are `{"title", "text", "image", "stats", "content", "actions"}`, all optional. `text` takes BBCode, `stats` is a list of `[label, value]` pairs (add a `Color` third to color the value, such as green for better and red for worse), `content` is a Control of your own that goes under the stats (pickers, a preview), and each action is `{"id", "text", "disabled"}`.
- **On a phone held sideways:** `phone_footer_on_top` moves **Back** and the footer buttons up beside the title, so the list and the details get that row's height. `wide_list_share` sets the list's share of the width when it sits beside the details. The options screen's `phone_panel_width` makes its panel wider there, so the tabs take fewer rows and more settings show. In the other stylized menus, the Stylizer's `phone_columns` puts a long list of items in columns there.
- **New things:** `"new": true` on an item, a tab or an action puts a small dot by its text (`OmniBadge`, in the look's `marker_color`). `mark_item(id, on)`, `mark_tab(id, on)` and `mark_sub_tab(id, on)` turn it on and off later. The other menus have `mark_item` too, and `OmniBadge.mark(button)` does it for any button.
- **Your own list:** for something that isn't a list (a skill tree, a map, a grid of pictures), `set_list_content(control)` puts a Control of yours in the list's place, filling its plate, and `set_list_content(null)` brings the list back. Call `pick_item(id)` when something in it is picked: that sends `item_selected(id)` and the details' actions carry that id, like a list item's. Call `press_item(id)` when it's confirmed, and focus goes over to the first action. A `get_default_focus()` on your Control says where keyboard and controller focus starts.
- **Footer buttons:** `set_footer_buttons([{"id": "training", "text": "Training Ground"}])` adds buttons before **Back**; they send `footer_pressed(id)`. Give one `"disabled": true` to show it greyed out, and call it again with the new list when that changes.
- **Second tab row:** for a second level of tabs (the tab picks a book, a second row one of its chapters), `set_sub_tabs(["Chapter One", {"id": "two", "text": "Chapter Two"}], &"two")` puts a row under the first. Tabs are written like `set_tabs` takes them, the second argument is the one to turn on (the first one otherwise), and an empty list hides the row. A tab with `"disabled": true` is greyed out and gets skipped. `sub_tab_changed(tab)` says when the player picks one; `get_current_sub_tab()` and `set_current_sub_tab(tab)` read and change it. It wraps into rows like the first, and the triggers (or Z and C) step through it.
- **Tabs over the details:** for tabs that are pages of the picked item (a character's weapon and armor), turn on `tabs_over_details`: the tab rows go at the top of the details, not across the whole screen.
- **Levels:** for a screen that goes deeper (acts, then their episodes), turn off `close_on_cancel` and connect `canceled`: **Back** and cancel then send it instead of closing, so you can step back up and call `close()` at the top.
- **Signals:** `item_selected(item)` (moved onto or clicked: show its details), `item_pressed(item)`, `action_pressed(action, item)`, `tab_changed(tab)`, `sub_tab_changed(tab)`, `footer_pressed(button)`, and `closed` from **Back** or cancel.
- **All at once:** `configure({"title", "tabs", "items", "info", "empty_text", "background"})`, or `configure_from_file("res://shop.json")` with the same keys.
- **Controls:** up and down move through the list (the details follow), confirm on an item jumps to its first action, the shoulder buttons (or Q and E) switch tabs, the triggers (or Z and C) switch the second row's tabs, cancel or **Back** closes it.

Its `Stylizer` styles the list like the other stylized menus' items and draws the list and details as slanted plates (`more_plates`).

## The save slots screen

`omni_save_slots_menu.tscn` (`OmniSaveSlotsMenu`) is the catalog screen made into a save slot list. It lists the slots with what's in each, shows the picked one's details and buttons, asks before anything gets lost, and deletes save files itself. Your game does the actual saving and loading when it hears `slot_chosen(action, slot)`.

It works two ways (`mode`):

- **Start**, from the title screen: **Continue** a save, start a **New game** in an empty slot, or **Delete** one.
- **Save / Load**, from the pause menu: a **Save** tab that writes the game into a slot and a **Load** tab. Set `current_slot` to the slot being played before opening it. That slot is marked "(current)", picked when the screen opens, named in the info line, and saved to without asking.

```gdscript
var slots: OmniSaveSlotsMenu = $SaveSlots
slots.mode = OmniSaveSlotsMenu.Mode.SAVE_LOAD
slots.current_slot = game.slot
slots.slot_chosen.connect(func(action, slot):
	match action:
		&"save": game.save_to(slot)      # write it before returning: the list reads it right after
		&"load", &"continue": game.load_from(slot)
		&"new_game": game.start_new(slot))
slots.open()
```

- **Files:** one per slot, at `path_pattern % slot` (`user://save_slot_%d.json`), for `slot_count` slots. A slot is empty when there's no file, and broken when the file can't be read (broken saves can only be deleted). `slot_info(slot)` gives `{slot, state, date, data}`, where `state` is `"saved"`, `"empty"` or `"broken"`.
- **Questions:** saving over another slot's save, loading and deleting ask first in a popup above the screen. The wording is in `save_question`, `load_question` and `delete_question` (`%s` is the slot's name). An empty question doesn't ask. `saved_toast` shows after saving, if the OmniDialog autoload is on.
- **Actions** it sends: `&"continue"`, `&"new_game"`, `&"save"`, `&"load"`, and `&"delete"` after the file is gone. Call `refresh()` if the files change while it's open; it reads them again every time it opens.
- **Showing what's in a save:** by default a slot says Saved, Empty or Damaged, with the date it was saved. To show your game's own details (an act, a level, play time), extend it and override `_describe(info)`. It returns `{"list": what follows the slot's name in the list, "stats": [[label, value], ...], "text": a line for the details}`, read from `info.data`. `_slot_name(slot)` names the slots ("Slot 1" by default), `_listed_slots()` picks which are listed (a debug slot only in debug builds, say), and `_read_slot(path)` reads a file that isn't JSON.
- **Changing `slot_count` or `path_pattern` from a subclass:** set them in the scene's Inspector or in `_ready()` before `super()`, not in `_init()`. In an exported game the scene's saved values get put over whatever `_init()` set.

The menus demo puts it on the pause menu: a save keeps where the sword is, and loading one puts it back.

## Settings

The built-in settings:

| Key | Default | Shown as | Applies to |
|---|---|---|---|
| `audio/master` | 100 % | slider | the "Master" audio bus |
| `audio/music` | 80 % | slider | the "Music" bus |
| `audio/sfx` | 80 % | slider | the "SFX" bus |
| `display/window_mode` | Windowed | choice | the game window (hidden on the web and phones; phones always run fullscreen, even with a save that says windowed). Going windowed (or a window too big for the screen) sizes the window from **Window size** and centers it, title bar on screen. Switching with Godot's own fullscreen shortcut (Alt+Enter, `ui_toggle_fullscreen`) updates and saves this setting too. |
| `display/window_size` | Fit screen | choice: Fit screen, 640x360, 1280x720, ... | the windowed size, in whole-number multiples of `OmniSettings.window_base_size` (640x360) so pixel art stays crisp. Only the multiples that fit the screen are offered; **Fit screen** is the biggest of them. Change the base with `OmniSettings.set_window_base_size(Vector2i(320, 180))`. |
| `display/vsync` | On | On / Off | VSync (hidden on the web and phones) |
| `display/orientation` | Landscape | Landscape / Portrait | turns the game on its side: the game's size (Project Settings > Display > Window > Size, with a stretch mode on) goes from 640x360 to 360x640, a phone turns its screen (either way up, following the sensor) and a computer's window goes tall. Anchored UI follows by itself; `OmniSettings.is_portrait()` tells your own code. It has no page, so it stays off the options screen until your settings file gives it one. |
| `gameplay/text_speed` | Normal | choice: Slow, Normal, Fast, Instant | how fast dialog text types |

**Audio buses:** name your buses "Music" and "SFX" in the **Audio** panel (at the bottom of the editor) and the volume sliders control them. A bus that doesn't exist is simply skipped. A slider is a percent of the bus's own level: set the Music bus to -10 dB in the Audio panel and 100% plays it at -10 dB, 50% about 6 dB under that, 0% mutes it. So your bus levels stay your mix and the sliders scale it. From code, `OmniSettings.set_bus_base_db("Music", -10.0)` changes that 100% level.

**Your own settings** show up on the options screen with no extra UI work. Define them once, at startup (an autoload of your own is a good place); a setting defined after the settings file loaded still gets its saved value:

```gdscript
OmniSettings.define("gameplay/screen_shake", true, {
	"page": "Gameplay", "label": "Screen shake",
	"apply": func(on: bool): Camera.shake_enabled = on,
})
OmniSettings.define("gameplay/difficulty", "normal", {
	"page": "Gameplay", "label": "Difficulty",
	"choices": [["Easy", "easy"], ["Normal", "normal"], ["Hard", "hard"]],
})
OmniSettings.define("audio/voices", 1.0, {"page": "Audio", "label": "Voices",
	"apply": func(v: float): AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voices"), linear_to_db(v))})
```

A bool becomes an On / Off row, a `choices` list a choice row, anything else a 0–100 % slider. A slider can have its own range and text: `{"min": 0.5, "max": 2.0, "step": 0.1, "format": func(v): return "x%.1f" % v}`. A saved value outside a slider's range loads as the nearest end of it, so making a range smaller later is safe. A new `page` name adds a tab. Read a setting anywhere with `OmniSettings.get_value("gameplay/difficulty")`; change one with `OmniSettings.set_value(...)` (then `OmniSettings.save()`); hear changes with `OmniSettings.watch(callback)` or `OmniMenus.setting_changed`. To change a choice row's list while the game runs (only the difficulties the player has unlocked, say), call `OmniSettings.set_choices("gameplay/difficulty", [["Easy", 0], ["Normal", 1]])`; the options screen shows it the next time it opens.

**Settings from a JSON file.** To keep your settings in data instead of code, list them in a JSON file and call `OmniSettings.define_from_file("res://data/settings.json")` at startup:

```json
{
	"settings": [
		{"key": "gameplay/difficulty", "default": 1, "type": "int", "page": "Gameplay", "label": "Difficulty",
		 "choices": [["Easy", 0], ["Normal", 1], ["Hard", 2]]},
		{"key": "gameplay/game_speed", "default": 1.0, "page": "Gameplay", "min": 0.5, "max": 2.0, "step": 0.1,
		 "format": "x%.1f", "apply": "engine:time_scale"},
		{"key": "video/pixelate", "default": true, "hidden": true, "apply": "node:/root/Effects:pixelate_enabled"}
	],
	"pages": [{"page": "Credits", "scene": "res://ui/credits.tscn"}],
	"page_order": ["Gameplay", "Display", "Audio", "Credits"]
}
```

A page with many settings can put them under headings: give each one a `"group"` name (`{"page": "Display", "group": "Camera", ...}`). A heading can sit inside another: `"Combat/Hit"`. Headings start folded, so the page opens as a short list, and pressing one shows its settings. Ones you unfold stay unfolded until the game closes. Settings without a `group` go straight on the page. This works in `define` and in the JSON files for settings and controls.

`page_order` sets the order of the tabs. Tabs you leave out come after the listed ones, in the order their first setting was defined (the built-in Audio, Display and Gameplay are defined first). From code, set `OmniSettings.page_order`.

Each setting takes the same options as `define`, plus:
- `type`: `"int"`, `"float"`, `"bool"` or `"string"`. JSON numbers are all floats, so say `"int"` for whole numbers (the choices' values get converted too).
- `format`: a format string for the slider's text (`"x%.1f"`), or `"percent"` for the value times 100.
- `preview`: a sound file that plays while the slider moves, on the slider's bus (or `preview_bus`), so players hear the level they're picking. For example a UI volume slider that plays the hover sound. While dragging it plays at most every 0.15 seconds.
- `debug_only`: `true` shows the setting on the options screen only in debug builds, for a test switch or cheat. In a release build it stays hidden but keeps its value.
- `default_mobile`: the default on a phone or tablet, in place of `default`, for example lighter effects: `{"key": "display/effects", "default": "full", "default_mobile": "low", ...}`.
- `platform`: a feature tag such as `"mobile"` or `"web"`. The setting only shows where `OS.has_feature` has that tag, and in debug builds, so you can still try it from the editor. A tab whose settings are all hidden this way hides too, which makes a phone-only tab: `{"key": "display/orientation", "default": "landscape", "page": "Mobile", "platform": "mobile"}`.
- `apply`, where the value goes:

| Target | Does |
|---|---|
| `bus:Music` | sets that audio bus's volume as a percent of its own level (0 mutes it) |
| `engine:time_scale` | sets an `Engine` property |
| `project:some/setting` | sets a project setting |
| `styles:` | switches the whole UI to the style set of that name (`OmniStyles.use`, see the style README); a choice setting whose values are the sets' names |
| `node:/root/Game:property` | sets a property on that node, or calls the method with that name with the value. The node is looked up each time, so an autoload works. |

`pages` adds tabs of your own (`page`, `scene`, and `debug_only` to show it only in debug builds). Entries with mistakes are reported and skipped; the rest still load.

Settings are saved to `user://settings.cfg` (**Project Settings > omni_button/menus/settings_path**) and loaded and applied when the game starts by the `OmniMenus` autoload, or, without it, by the first menu that opens.

## Controls the player can change

Give your input actions their default keys and controller buttons with `OmniControls`, and the options screen gets a **Controls** tab where the player can change them. Do it once at startup, from code or a JSON file:

```gdscript
OmniControls.define("jump", ["Space"], ["a"], {"label": "Jump"})
OmniControls.define_from_file("res://data/controls.json")
```

```json
{
	"actions": {
		"jump": {"label": "Jump", "keys": ["Space"], "pad": ["a"]},
		"move_left": {"label": "Move left", "keys": ["A", "Left"], "pad": ["left_stick_left"]},
		"shoot": {"label": "Shoot", "keys": ["mouse_left"], "pad": ["rt"], "mouse": true}
	}
}
```

They go into the InputMap (an action that isn't there gets added, one that is loses the events it had), so `Input.is_action_pressed("jump")` and `event.is_action_pressed("jump")` work like always.

**On the options screen** each control has a button for its key and one for its controller button. Press one, then the new key or button. Esc, Start, a click or a tap backs out. If another control already had that key, the two swap, and a toast says so (with the `OmniDialog` autoload on). The new key replaces everything that was in that column, so "A / Left" becomes just the one picked. **Reset to defaults** puts the page back. A phone only shows the controller column, and only while a controller is connected; without one the tab is hidden.

**Names:**

- Keys: Godot's own names (`"Q"`, `"Space"`, `"Shift"`, `"Up"`, `"Kp 1"`), by where they sit on the keyboard, so WASD stays in place on other layouts. The screen shows what's printed there.
- Mouse, listed with the keys: `mouse_left`, `mouse_right`, `mouse_middle`, `mouse_4`, `mouse_5`. The player can only pick these for an action with `"mouse": true`, since a click backs out otherwise.
- Controller: `a`, `b`, `x`, `y`, `lb`, `rb`, `lt`, `rt`, `l3`, `r3`, `back`, `start`, `up`, `down`, `left`, `right` (the D-pad), and `left_stick_up` or `right_stick_left` and so on.

**Options** for each action: `label`, `page` (`"Controls"` if you leave it out), `hidden`, `mouse` and `where` (below), plus anything else `OmniSettings.define` takes.

**Sharing a key.** Two actions with a key or button in common in their defaults may share any, and your game decides which one is meant (Space to revive when someone's down, to jump otherwise). So may two that are never used in the same place: give each a `"where"`, a list of places by any name you like (`["play"]`, `["menus"]`). One without it is used everywhere. All others swap.

**Keys nobody can pick:** Escape and Start, so the player can always get to the menu. Change that with `OmniControls.reserved`, or `"reserved"` in the file. `"kept_in": {"menus": ["Enter", "Up"]}` does it for the actions used in one place. An action's own defaults can always be picked again.

**The menus' own keys** are actions too: `menu_last_tab` and `menu_next_tab` (LB and RB, Q and E: the options' pages, a catalog's tabs), `menu_last_page` and `menu_next_page` (LT and RT, Z and C: a catalog's second row). They work without defining them. Define them like any other and the player can change them. The choice rows window opens a choice's info on `menu_info` when there is one.

In your game:

| Call | Gives |
|---|---|
| `OmniControls.hint("jump")` | the key to show in a prompt ("Space"), or the button ("A") while a controller is being used |
| `OmniControls.hint_suffix("jump")` | the same in brackets for the end of a tooltip, `" (Space)"`, or `""` |
| `OmniControls.pressed(event)` | the actions an event just pressed, once each, however many events a trigger sends |
| `OmniControls.using_pad` | whether a controller was touched last |
| `OmniControls.using_touch` | whether a phone is being played with fingers, so there are no keys to show |
| `OmniControls.rebind("jump", "keys", "J")` | changes one from code, swaps included |
| `OmniControls.listen("keys", callback)` | waits for a key, for a screen of your own |

Each one is also a setting (`controls/jump`), so `OmniSettings.watch` hears the changes. Only the ones the player changed are saved, so the others follow your defaults when you change them.

## Sounds

The menus use the project's button sounds (**Project Settings > omni_button/sound**): every menu button clicks, and **Back** on the options and catalog screens plays the cancel sound, as does backing out with Esc. A volume slider can play a sound while it moves so players hear the level (`"preview"`, see **Settings**), and the volume sliders scale your own bus levels instead of replacing them.

## Controllers

Godot's `ui_accept` has Enter and Space but no controller button, so A can't press a menu item until you add it: **Project Settings > Input Map > ui_accept**, add **Joypad Button 0**. (The demo adds it while it runs.) For a mouse-like pointer on the stick, add the [controller cursor](../cursor/README.md).

## Changing the look

The menus use the same look files as the dialog windows ([`../style/README.md`](../style/README.md)): panels, fonts and buttons all come from the look, so one file restyles dialogs and menus together. Menus also use two entries in the look's Theme:

- `OmniMenuTitle` (a Label type variation): the big title on the title and pause menus.
- `HSlider` styles (`slider`, `grabber_area`, `grabber_area_highlight`): the options screen's sliders.

To change a menu's layout, make your own copy with **Project > Tools > OmniButton - Make Local Copies** (inherited or standalone, saved outside `addons/`). For the options screen it also points **Project Settings > omni_button/menus/options_scene** at the copy; the title and pause menus have no setting, so drop your copy into your own scene. Add, rename or hide items in `%Items`: each button's node name is its id (`QuitToTitle` → `quit_to_title`) in the `item_pressed` signal.

To add an item from code instead, use `add_item`. It copies the menu's first item, so it matches the others, the stylized menus included:

```gdscript
$OmniPauseMenu.add_item(&"go_to_hub", "Go to hub", &"options") # goes right after Options
$OmniPauseMenu.item_pressed.connect(func(item):
	if item == &"go_to_hub":
		get_tree().change_scene_to_file("res://hub.tscn"))
```

Hide or show items with `set_item_visible(&"go_to_hub", false)`.

## The OmniMenus autoload

Optional. It loads and applies the settings on the first frame (so volumes are right even before any menu opens), and gives you `OmniMenus.open_options()` and `OmniMenus.setting_changed`. `open_options()` puts the screen on canvas layer 30; if your game's screens sit higher, raise `OmniMenus.options_layer`. Turn it off with **Project Settings > omni_button/menus/enable_autoload**; the menus still work.

On phones it also stops the back button from quitting the game. Back presses Esc instead (`OmniMenus.press_back()`), so it opens the pause menu during play, backs out of a menu, or closes a window, the same as Esc on a computer.

## Folders

```
menus/
├── screens/   omni_title_menu.tscn, omni_pause_menu.tscn, omni_options_menu.tscn,
│             each one's *_stylized.tscn version, omni_catalog_menu_stylized.tscn
│             and omni_save_slots_menu.tscn
├── core/      OmniMenu (base), the three menus' scripts, OmniCatalogMenu, OmniSaveSlotsMenu, OmniSettings, OmniControls, OmniMenus autoload,
│             OmniMenuStylizer, OmniMenuBands, OmniStaircaseContainer (the stylized versions)
├── demo/      omni_menus_demo.tscn
└── dev/       automated tests (left out of downloads)
```
