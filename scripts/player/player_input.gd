class_name PlayerInput
extends RefCounted
## Input from the touch controls (and tests), merged by Player with the keyboard, mouse and gamepad.

## Movement stick, x = right, y = back (like Input.get_vector); length 0..1.
var move := Vector2.ZERO
## Run (touch: stick pushed to the edge).
var sprint := false
## Camera turn collected since the last frame, in radians (x = yaw, y = pitch).
var look := Vector2.ZERO
## Jump requested (cleared by Player when used).
var jump := false


## Returns the collected camera turn and starts collecting anew.
func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l
## Fighting: light and heavy attack, roll (one press each, cleared when used) and block (held).
var attack := false
var heavy := false
var dodge := false
var block := false
