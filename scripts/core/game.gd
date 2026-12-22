extends Node
## Autoload. Session-wide state: which mode is running and command-line options.

enum Mode { MENU, FREE_FLIGHT, TRAINING }

signal toast(text: String, seconds: float)

var mode := Mode.MENU
var args := {}


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func say(text: String, seconds := 2.5) -> void:
	toast.emit(text, seconds)
