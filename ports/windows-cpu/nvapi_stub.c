// nvapi64.dll for the CPU-rendered Windows build of TONY STANK.
//
// On PCs with an NVIDIA driver, Godot 4.8 saves a profile for the game in that
// driver's settings whenever it starts OpenGL. This build never uses the GPU
// and must leave driver settings alone, so this empty stand-in is found first,
// in the game's own folder, and tells the engine that NVAPI is not available.
#include <stddef.h>

__declspec(dllexport) void *nvapi_QueryInterface(unsigned int id) {
	(void)id;
	return NULL;
}
