@tool
class_name OmniStaircaseContainer
extends Container
## stacks its children like a [VBoxContainer] but shifts each one sideways by [member step], so the
## list follows a slant (the stylized menus use it to line their items up with the angled bands).

## space between items.
@export var separation := 6.0:
	set(value):
		separation = value
		queue_sort()
## how far each item shifts sideways. negative moves each lower item left, positive moves it right.
@export var step := -18.0:
	set(value):
		step = value
		queue_sort()

## more than 1 puts them in columns (no steps), row by row, the first one across all of them.
var columns := 1:
	set(value):
		if columns != value:
			columns = value
			update_minimum_size()
			queue_sort()

func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var shown := _shown_children()
		if columns > 1:
			_sort_columns(shown)
			return
		var shift_total := absf(step) * maxf(0.0, shown.size() - 1)
		var y := 0.0
		for i in shown.size():
			var c: Control = shown[i]
			var ms := c.get_combined_minimum_size()
			var x := (i * step) if step >= 0.0 else (shift_total + i * step)
			fit_child_in_rect(c, Rect2(x, y, maxf(ms.x, size.x - shift_total), ms.y))
			y += ms.y + separation

func _sort_columns(shown: Array[Control]) -> void:
	var cell := (size.x - separation * (columns - 1)) / columns
	var y := 0.0
	for row in _rows(shown):
		var tall := 0.0
		for c: Control in row:
			tall = maxf(tall, c.get_combined_minimum_size().y)
		for i in row.size():
			fit_child_in_rect(row[i], Rect2(i * (cell + separation), y, size.x if row == shown.slice(0, 1) else cell, tall))
		y += tall + separation

## the first one alone, then [member columns] at a time.
func _rows(shown: Array[Control]) -> Array:
	var out: Array = [shown.slice(0, 1)]
	for i in range(1, shown.size(), columns):
		out.append(shown.slice(i, i + columns))
	return out

func _get_minimum_size() -> Vector2:
	var shown := _shown_children()
	if columns > 1 and not shown.is_empty():
		var wide := 0.0
		var high := -separation
		for row in _rows(shown):
			var tall := 0.0
			for c: Control in row:
				var ms := c.get_combined_minimum_size()
				wide = maxf(wide, ms.x)
				tall = maxf(tall, ms.y)
			high += tall + separation
		return Vector2(wide * columns + separation * (columns - 1), high)
	var w := 0.0
	var h := 0.0
	for c: Control in shown:
		var ms := c.get_combined_minimum_size()
		w = maxf(w, ms.x)
		h += ms.y
	h += separation * maxf(0.0, shown.size() - 1)
	return Vector2(w + absf(step) * maxf(0.0, shown.size() - 1), h)

func _shown_children() -> Array[Control]:
	var out: Array[Control] = []
	for c in get_children():
		if c is Control and c.visible and not c.top_level:
			out.append(c)
	return out
