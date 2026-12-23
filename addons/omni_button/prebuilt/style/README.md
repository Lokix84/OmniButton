# Style

A **look** is one file that styles every dialog window at once (popups, toasts, the dialogue box and narration) and the [menus](../menus/README.md). A look is a short list of values: a palette of colors, a few shape numbers and a font. The look builds every button state, panel, toast, slider and text style from those, so restyling a game is a handful of edits, not dozens.

```
style/
├── omni_dialog_theme.gd   the look (OmniDialogTheme): turns the palette and shape into styles
├── omni_style_set.gd      a whole UI style (OmniStyleSet): the looks and theme it switches together
├── omni_styles.gd         OmniStyles: switches the game between style sets while it runs
├── looks/                 the shipped looks
│   ├── omni_dialog_modern.tres   the default: rounded, blue-grey
│   ├── omni_dialog_retro.tres    pixel font, blue and gold RPG
│   ├── omni_dialog_bold.tres     red, black and white with slanted buttons, made for the stylized menus
│   └── omni_dialog_minimal.tres  borderless and see-through, the game shows through the windows
└── pieces/                shapes you can drop into a look: outline, underline, solid, pill, slanted, card
```

## Making a new look

1. **Copy a shipped look into your game.** Use **Project > Tools > OmniButton - Make Local Look**: pick Bold, Modern, Retro or Minimal and a folder outside `addons/` (updating the plugin replaces the shipped files). Tick **Use it as the game's look** to point **Project Settings > omni_button/dialog/theme** at the copy. It opens the copy in the Inspector. From code: `OmniSceneCopy.make_look("bold", "res://ui/my_look.tres")`. Duplicating a file in `looks/` by hand works too.
2. **Try it.** Open `../dialog/demo/omni_dialog_demo.tscn` (every dialog window) or `../menus/demo/omni_menus_demo.tscn` (the menus, panel and stylized) and drag your file into the root's **Your Look** slot. Run the scene (F6); it starts on your look.
3. **Edit and watch.** Change values in the Inspector and save. Click back into the running demo and it reloads your look.
4. **Use it.** See **Making it take hold** below.

## What's in a look

**Palette.** Every color in every window and menu comes from these:

| Color | Used for |
|---|---|
| `background_color` | Window panels and toasts. The stylized menus' background is a darker shade of it. Its alpha is how solid the panels are: lower it for see-through windows, like the Minimal look. |
| `surface_color` | The inside of buttons. Hover and focus mix a little accent into it; disabled darkens it. |
| `border_color` | Panel and toast borders, and button borders (a little faded on idle buttons). |
| `marker_color` | The dot on a button that has something new (`OmniBadge`). |
| `accent_color` | Pressed buttons and the selected tab, focus outlines, the slider fill, speaker names, the continue marker; on the stylized menus, the selected item's shape and the thin stripes. |
| `accent_text_color` | Text on top of the accent (the selected stylized menu item). |
| `text_color` | All text. |
| `muted_color` | Disabled buttons and the empty part of sliders. |
| `band_color` | The big angled bands on the stylized menus. |
| `shadow_color` | The shadow under panels and toasts. |

**Stylized Menus.** How the stylized menus (title, pause, options, catalog) are laid out and drawn.

| Value | Does |
|---|---|
| `show_menu_bands` | The angled bands and their thin accent stripe. Off keeps just the background. |
| `straight_menus` | Stands the menus up straight: the items and their highlight don't lean, the item list doesn't step sideways, the pause and options plates have upright edges, and any bands stand upright. |
| `pause_layout` | How the pause menu sits on the screen. `SCENE` is the pause scene's own layout (the stylized one is a slanted plate over the left side), `FULL_SCREEN` covers the whole screen, and `POPUP` is a popup in the middle: the look's window panel around a centered title and items, with the game dimmed behind it. |
| `centered_menus` | Centers the pause and title menus' title and items across the screen (a popup pause menu is always centered). |
| `menu_items_like_buttons` | Draws the menu items (title, pause, the catalog's list) as option buttons with centered text, instead of plain text with a highlight behind the selected one. |
| `menu_plates_like_buttons` | Draws the menu panels (the options screen's, the catalog's list and details) with the option button's normal box, filled with `background_color` so the buttons on them stand out, instead of the dark plate with the accent edge. |
| `menu_plates_like_windows` | Draws the menu panels as the look's window panel, like a popup, instead of the dark plate with the accent edge. `menu_plates_like_buttons` wins when both are on. |

**Shape.**

| Value | Does |
|---|---|
| `corner_radius` | Button corners. Panels get 2 more, toasts double that (pill-like). 0 is square. |
| `border_width` | Button borders. Panels and the focus outline get 1 more. 0 is borderless: no lines on buttons or panels, and the focus outline stays 2 pixels so focus still shows. |
| `slant` | How far buttons lean (0.2 is the Bold look). Toasts lean a little less, panels stay upright. |
| `shadow_offset`, `shadow_blur` | The shadow under panels and toasts. Blur 1 is a hard drop shadow. |
| `panel_padding` | Space inside panels; toasts use a bit less. |
| `text_shadow_offset` | A hard shadow under text, like the Retro look. (0, 0) is none. |

**Fonts.** `font` for everything (empty: Godot's default), `font_size` for body text (names use it too, titles are 4 bigger unless `title_font_size` is set, the continue marker 2 smaller, menu titles double), and `menu_font` for the stylized menus (empty: `font`, made bold and slanted). `body_font_size` sets the dialog text size: the dialogue box, narration and popup messages (0 keeps each window's own size). A popup's message grows taller to fit long text instead of cutting it off.

**Option Buttons.** Height, the font size range, wrapping and text padding of popup buttons, dialogue answers and options screen buttons.

## Pieces

Want buttons that are just an outline, or an underline, or pills? Drop a piece into the look's **Pieces** slots: `button_normal`, `button_hover`, `button_pressed`, `button_focus`, `button_disabled`, `panel_box` and `toast_box`. Only that slot changes; everything else is still built from the palette.

A piece brings its **shape** (border widths, corners, padding, lean, shadow) and the look **recolors** it from the palette for that state. So one `outline.tres` works for every look and every state: idle it uses the faded border, hovered the full border, pressed the accent. A piece's own alphas still count, so `outline.tres`'s see-through fill stays see-through.

| Piece (`pieces/`) | Shape |
|---|---|
| `outline.tres` | Border only, see-through inside, slightly rounded. |
| `underline.tres` | A line under the text, nothing else. |
| `solid.tres` | Filled, no border, slightly rounded. |
| `pill.tres` | Fully rounded ends with a border. |
| `slanted.tres` | Filled and leaning, with a border. |
| `card.tres` | A soft, rounded panel with a gentle shadow (for `panel_box`). |

To make your own, duplicate a piece (or make a new `StyleBoxFlat`) and change its shape; its colors don't matter. To use a piece's own colors instead, turn off **Recolor Pieces**. For something the palette can't express, put a whole Godot `Theme` in **Theme Override**; the button pieces still apply on top.

## Making it take hold

A window uses the first of these it finds:

1. **That window's own look:** **Look > Dialog Theme** in the Inspector of a window or menu in a scene. It changes only that window.
2. **The autoload's look, set from code:** `OmniDialog.set_dialog_theme(load("res://my_look.tres"))` switches every window the `OmniDialog` autoload shows, while the game runs. Pass `null` to go back to the project's look.
3. **The project's look:** **Project Settings > omni_button/dialog/theme**. Point it at your file and every window and menu in the game uses it. This is the usual choice.

**Switching many windows at once:** use **Project > Tools > OmniButton - Apply Look**. Pick a look and a folder; it lists every window and menu in your scenes there (`addons/` left out), with the ones that set their own look already ticked. **Apply** sets the look on the ticked ones, so each still has its own look slot, you just don't have to change them one by one. Pick **(none, use the project look)** to clear them. It only rewrites their `dialog_theme` lines, nothing else in the scenes. Scenes open in the editor get reloaded, so save them first. From code: `OmniLookApply.apply(OmniLookApply.find("res://ui/"), "res://ui/my_look.tres")`.

The file must be an `OmniDialogTheme` (its script is `style/omni_dialog_theme.gd`); duplicating a shipped look takes care of that. If the Project Setting points at something else, an error is printed and the modern look is used. If it points at a file that was moved or deleted, the plugin resets it to the modern look the next time the editor starts.

## Letting players pick a UI style

A game can ship more than one style (say Original, Modern and Retro) and switch its whole UI between them while it runs: every window, menu and theme that's open, everything that loads after, and the tooltips.

1. **Make a style set per style.** A style set (`OmniStyleSet`) is a small file pointing at the style's pieces: **Dialog Look** (the dialog windows), **Menu Look** (the menus; it can be the same look) and **Controls Theme** (plain controls outside the windows). Keep the sets in one folder, named by style: `res://styles/Original.tres`, `res://styles/Modern.tres`.
2. **Make your scenes with one of them,** the base set: its looks in the windows' and menus' **Dialog Theme**, its theme on your controls. You only ever make a scene once.
3. **Start the switcher** once, at startup (an autoload of yours):

```gdscript
OmniStyles.start(load("res://styles/Original.tres"), "res://styles/")
OmniStyles.use("Retro")   # by name, from the folder, or pass a set
```

From then on, as each node joins the tree, any of the base set's pieces it holds are swapped for the current set's, and `use()` swaps them on everything that's already there. Open stylized menus redraw their bands and items, and an open options screen rebuilds its rows.

- **A setting for it:** a choice setting whose values are the sets' names, with `"apply": "styles:"` (see the menus README), puts it on the options screen: `{"key": "display/ui_style", "default": "Original", "choices": [["Original", "Original"], ["Retro", "Retro"]], "apply": "styles:"}`. A saved choice applied before `start()` waits for it.
- **Pieces of your own:** extend `OmniStyleSet` with your own exports (a HUD's plate, its colors) and tell the switcher which node property holds each: `OmniStyles.start(base, folder, {&"panel_style_box": [&"hud_plate"]})`.
- **UI your code builds:** read the pieces from `OmniStyles.current()`, and redo them when the style changes: `OmniStyles.watch(_on_style_changed)` (and `unwatch` when the node leaves the tree). The callback gets the new set.
- **Tooltips** get the current set's dialog look on every switch (`OmniStyles.style_tooltips`, on by default).

## Sizes per kind of screen

`OmniLayout` holds sizes tuned separately for three kinds of screen: a computer (`desktop`), a phone held sideways (`mobile`) and a phone held upright or any tall window (`mobile_tall`). Each size is a knob with one value per kind of screen, loaded from a JSON file:

```gdscript
OmniLayout.load_file("res://data/layout.json")   # after OmniSettings has loaded
```

```json
{"page": "Layout", "knobs": [
	{"key": "popup_size", "label": "Popups", "min": 0.5, "max": 3, "step": 0.05, "format": "x%.2f",
		"desktop": 1.6, "mobile": 1.75, "mobile_tall": 1.75}
]}
```

Every knob becomes an `OmniSettings` setting named `layout/<screen>/<key>` on the file's page. By default the page shows in debug builds only, so you can tune the sizes while the game runs. To tie it to your own switch, such as a dev mode, set `OmniLayout.shown` to a function that returns true while the page should show. **Use phone sizes** on that page makes a computer use the phone values, and the screen orientation setting turns the window upright. When the game is run from the editor, each change is also written back into the file, so the values you tuned are the ones that ship.

The prebuilt windows read these knobs:

| Knob | What it sizes |
| --- | --- |
| `dialogue_text` | The dialogue box's text, times the look's text size. Replaces `tall_text_scale` when loaded. |
| `dialogue_height` | The dialogue box's height as a share of the screen. 0 keeps the scene's height. |
| `dialogue_art` | The stage art's height as a share of the screen. 0 keeps the scene's. |
| `narration_text` | Narration text, times the look's text size. Replaces `body_scale` when loaded. |
| `button_height` | The least height of every button, list row, tab and slider in the menus and dialogs, as a share of the screen's short side, so a thumb can hit them. 0.1 is about 7 mm on a phone. 0 keeps the look's own heights. |
| `popup_size` | Whole popups: panel, text and buttons. On a narrow screen the message narrows to fit. |

The settings file keeps a player's knob values, but only for the layout file they were saved with: when you ship a file with different sizes, every knob goes back to the new file's.

On a phone, `OmniLayout.safe_margins()` gives how much room to leave at each side (left, top, right, bottom) for the camera hole and round corners. The prebuilt windows already stay inside it while their backdrops reach the edges; use it for a HUD of your own. It's zero on a computer, where `OmniLayout.preview_safe_margins` tries margins out.

A font that draws bigger than the menus are made for can look oversized on a phone held upright: **Tall Title Scale** on the look brings the stylized menus' titles back down there.

A window whose knob isn't loaded keeps its own settings. To read your own knobs, use `OmniLayout.get_value(key, fallback)`. To lay out again when a value changes, use `OmniLayout.watch(callback)`. An overlay of your own can return a knob from `_layout_zoom()` to be drawn that many times bigger, the way popups are.

## Looks made before the palette

Older look files (a whole `theme` plus `option_normal` and friends) still load and keep their exact colors: their Theme goes into **Theme Override** and their button boxes into the **Pieces** slots, with recoloring off. To move one onto the palette, clear those slots and set the palette instead.

## Tips

- **Fonts:** a pixel font looks best when the game uses whole-number scaling, and only at whole multiples of its size. Titles are `font_size` + 4, which stretches some pixels, so set `title_font_size` to `font_size` or a multiple of it. The Retro look uses a `SystemFont` with fallbacks; to ship a font with your game, drag a `.ttf` or `.otf` into `font` instead.
- **Small screens:** windows are laid out at **Project Settings > omni_button/dialog/reference_size** (1152x648) and scaled to the game's resolution. 16 px and up is a safe floor for 640x360.
- **Tooltips:** `look.style_tooltips()` gives every tooltip in the game the look's window panel, font and text color, shrunk from the reference size to the game's width. Call it again after switching looks.
- **Slanted buttons in a scroll area:** a slanted option button draws past its sides, and a scroll area cuts that off. Put the buttons in a MarginContainer and call `look.leave_lean_room(margin)`. If the buttons grew taller than `option_height` to fit their text, pass the tallest one's height too, since taller ones stick out further.
- The look always wins over styles set in the `parts/` scenes, so change option buttons here, not in `parts/omni_option_button.tscn`.
