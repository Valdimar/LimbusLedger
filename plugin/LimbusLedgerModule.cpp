// LimbusLedgerModule.cpp - the native side of LimbusLedger.
//
// Everything else (the hook, the renderer, the shared texture cache, the Lua API) comes from nui,
// compiled in beside this file from plugin/nui (an unchanged copy of github.com/jintawk/nui, see
// NUI-VERSION and NUI-LICENSE). build.bat / build.sh turn it into libs/_limbusledger.dll.
#include <windows.h>

#include "host.hpp"

namespace {
// "name" is the client name nui reports in status() (15 characters at most).
nui::HostConfig const kConfig {"limbusledger", "2.1"};
}  // namespace

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    // host_detach() touches no Direct3D, takes no lock and waits on nothing, so it is safe here.
    if (reason == DLL_PROCESS_DETACH) nui::host_detach();
    return TRUE;
}

extern "C" __declspec(dllexport) int __cdecl luaopen__limbusledger(lua_State* L) {
    return nui::host_open(L, kConfig);
}
