// opengl32.dll for the CPU-rendered Windows build of TONY STANK.
//
// Loads Mesa's LLVMpipe software rasteriser from this folder and forwards every
// OpenGL call to it. Nothing here touches a GPU driver. Two things differ from
// using Mesa's opengl32.dll directly:
//
// 1. Godot 4.8 sets a window's pixel format twice. Windows drivers accept the
//    repeated identical call, Mesa refuses it and the engine then gives up on
//    OpenGL. wglSetPixelFormat below reports success when the format is already
//    the requested one.
// 2. It pins Mesa to LLVMpipe before Mesa starts, so a stray environment
//    variable or a D3D12-capable GPU can never switch it to hardware.
//
// The forwarders for the other entry points are generated into a .def file by
// build.py from Mesa's own export table.
#include <windows.h>

typedef BOOL(WINAPI *SetFn)(HDC, int, const PIXELFORMATDESCRIPTOR *);
typedef int(WINAPI *GetFn)(HDC);

static FARPROC mesa(const char *name) {
	static HMODULE lib;
	if (!lib) {
		wchar_t path[MAX_PATH];
		HMODULE self;
		GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCWSTR)&mesa, &self);
		DWORD n = GetModuleFileNameW(self, path, MAX_PATH);
		while (n && path[n - 1] != L'\\') {
			n--;
		}
		lstrcpynW(path + n, L"mesagl32.dll", MAX_PATH - n);
		lib = LoadLibraryW(path);
	}
	return lib ? GetProcAddress(lib, name) : NULL;
}

BOOL WINAPI shim_wglSetPixelFormat(HDC dc, int format, const PIXELFORMATDESCRIPTOR *pfd) {
	SetFn set = (SetFn)mesa("wglSetPixelFormat");
	GetFn get = (GetFn)mesa("wglGetPixelFormat");
	if (!set || !get) {
		return FALSE;
	}
	return get(dc) == format || set(dc, format, pfd);
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID reserved) {
	if (reason == DLL_PROCESS_ATTACH) {
		SetEnvironmentVariableW(L"GALLIUM_DRIVER", L"llvmpipe");
		SetEnvironmentVariableW(L"LIBGL_ALWAYS_SOFTWARE", L"1");
	}
	return TRUE;
}
