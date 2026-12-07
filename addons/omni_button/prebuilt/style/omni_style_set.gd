@tool
class_name OmniStyleSet
extends Resource
## one whole style for a game's UI: the looks and theme everything uses, kept together so the game
## can swap them all at once ([OmniStyles]). it doesn't draw anything itself, it points at the pieces.
##
## make one per style (a .tres per style, its pieces next to it). a game with pieces of its own (a
## HUD's plate, its colors) extends this with its own exports, and tells [OmniStyles] which node
## properties hold them ([member OmniStyles.slots]).

@export_group("Windows")
## the dialog windows: dialogue box, narration, popups, toasts. tooltips copy its panel, font and
## text color.
@export var dialog_look: OmniDialogTheme
## the menus: pause, options, catalog screens. can be the same look as [member dialog_look].
@export var menu_look: OmniDialogTheme
## the [Theme] on plain controls (labels, plain buttons) outside the windows.
@export var controls_theme: Theme
