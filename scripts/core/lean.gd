class_name Lean
extends RefCounted
## Switches for drawing on the CPU. A software rasteriser shades pixels on every
## core but transforms vertices on one, so the lean path spends its effort on
## fewer triangles: same layout, same collisions, same handling, coarser detail.
## Off on every machine with a graphics processor, where nothing changes.

static var on := false
static var _shaders := {}

const SOFTWARE := ["llvmpipe", "softpipe", "lavapipe", "swiftshader", "basic render"]


static func detect(forced: bool) -> void:
	on = forced or OS.has_feature("windows_cpu") or is_software(RenderingServer.get_video_adapter_name())


static func is_software(adapter: String) -> bool:
	var a := adapter.to_lower()
	return SOFTWARE.any(func(s: String) -> bool: return a.contains(s))


## Side count for round things.
static func sides(n: int) -> int:
	return n if not on or n <= 8 else maxi(8, ceili(n * 0.55))


## The same shader, compiled with CPU_RENDER defined in lean mode.
static func shader(s: Shader) -> Shader:
	if not on:
		return s
	if not _shaders.has(s.resource_path):
		var c := Shader.new()
		var at := s.code.find(";") + 1
		c.code = s.code.substr(0, at) + "\n#define CPU_RENDER\n" + s.code.substr(at)
		_shaders[s.resource_path] = c
	return _shaders[s.resource_path]
