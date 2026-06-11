## CWMaxWidth — a Container that lays out its single child like CSS `width:100%; max-width:N; margin:auto`:
## the child fills the available width up to `max_width`, then stops growing and centres, leaving
## symmetric gutters. This is how every phase card stays full-bleed (and shrinks) on a narrow phone
## yet caps + centres on a wide desktop. Layout runs on NOTIFICATION_SORT_CHILDREN, so it reflows
## automatically on any resize (window drag, browser resize, orientation) with no per-frame polling.
class_name CWMaxWidth
extends Container

@export var max_width: int = 480:
	set(value):
		max_width = value
		queue_sort()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var child := _first_visible_child()
		if child == null:
			return
		var avail := size.x
		var w: float = min(avail, float(max_width)) if max_width > 0 else avail
		var x: float = max(0.0, (avail - w) * 0.5)
		fit_child_in_rect(child, Rect2(x, 0, w, size.y))


func _get_minimum_size() -> Vector2:
	var child := _first_visible_child()
	if child == null:
		return Vector2.ZERO
	# Don't force the parent wider than our cap; height tracks the child.
	var ms := child.get_combined_minimum_size()
	if max_width > 0:
		ms.x = min(ms.x, float(max_width))
	return ms


func _first_visible_child() -> Control:
	for c in get_children():
		if c is Control and (c as Control).visible:
			return c
	return null
