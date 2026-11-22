class_name TouchScroll
extends ScrollContainer

# Real screen events, independent of desktop mouse emulation / OS touch hints.
# Keep ordinary mouse wheels, scrollbars and keyboard navigation native.
const DEADZONE = 12.0
var finger = -1
var origin = Vector2.ZERO
var last_point = Vector2.ZERO
var start_scroll = 0.0
var dragging = false
var vertical_gesture = false
var speed = 0.0
var last_motion = 0

func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = false
	get_tree().node_added.connect(prepare_control)
	for node in find_children("*","Control",true,false): prepare_control(node)
	resized.connect(cancel_gesture)
	visibility_changed.connect(cancel_gesture)
	gui_input.connect(handle_touch)
	set_process(false)

func _input(event: InputEvent) -> void:
	# Bringing a keyboard target into view is useful. Doing it on pointer-down
	# can move a wrapped button away before the finger/mouse is released.
	if event is InputEventKey and event.pressed: follow_focus = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch: follow_focus = false

func prepare_control(node: Node) -> void:
	if not is_ancestor_of(node) or not node is Control or node is ScrollBar: return
	if node is BaseButton: node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	# STOP swallows screen drags over cards/buttons before the scroll sees them.
	# Button taps still use the native release action and are cancelled on drag.
	if node.mouse_filter == Control.MOUSE_FILTER_STOP: node.mouse_filter = Control.MOUSE_FILTER_PASS

func handle_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if absf(speed) > 20:
				# The first tap stops a coasting list; it must not buy/select
				# whatever happened to move underneath the finger.
				propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
				propagate_notification(Control.NOTIFICATION_SCROLL_END)
			if finger >= 0:
				cancel_gesture()
				accept_event()
				return
			finger = event.index
			origin = event.position
			last_point = origin
			start_scroll = scroll_vertical
			vertical_gesture = false
			speed = 0
			last_motion = Time.get_ticks_msec()
			set_process(false)
		elif event.index == finger:
			finger = -1
			if dragging:
				dragging = false
				propagate_notification(Control.NOTIFICATION_SCROLL_END)
				scroll_ended.emit()
			if event.canceled or Time.get_ticks_msec()-last_motion > 100: speed = 0
			set_process(absf(speed) > 20)
		accept_event()
	elif event is InputEventScreenDrag and event.index == finger:
		var distance = event.position-origin
		if not dragging and distance.length() > DEADZONE:
			dragging = true
			vertical_gesture = absf(distance.y) >= absf(distance.x)
			propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
			scroll_started.emit()
		if dragging and vertical_gesture:
			var now = Time.get_ticks_msec()
			var seconds = maxf((now-last_motion)/1000.0,0.008)
			speed = clampf((last_point.y-event.position.y)/seconds,-1800,1800)
			scroll_vertical = roundi(start_scroll-distance.y)
			last_motion = now
			last_point = event.position
		accept_event()

func _process(delta: float) -> void:
	var before = scroll_vertical
	scroll_vertical += roundi(speed*delta)
	speed = move_toward(speed,0,2400*delta)
	if scroll_vertical == before or absf(speed) < 20:
		speed = 0
		set_process(false)

func cancel_gesture() -> void:
	if finger >= 0: propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
	if dragging: scroll_ended.emit()
	propagate_notification(Control.NOTIFICATION_SCROLL_END)
	finger = -1
	dragging = false
	speed = 0
	set_process(false)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_node_ready(): cancel_gesture()
