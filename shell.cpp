// "Convert with ZeeConvert-AIO" right-click item. Native so Windows 11's main menu can load it from the app package.
#include <windows.h>
#include <shobjidl_core.h>
#include <shlwapi.h>
#include <new>
#include <stdio.h>
#pragma comment(lib, "shlwapi.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(linker, "/export:DllGetClassObject,PRIVATE")
#pragma comment(linker, "/export:DllCanUnloadNow,PRIVATE")

// {41C4AF67-6D69-4C6F-879B-6F6E37A9D7D1}, also in AppxManifest and ZeeConvert-AIO.ps1.
static const CLSID CLSID_ZeeConvert = { 0x41c4af67, 0x6d69, 0x4c6f, { 0x87, 0x9b, 0x6f, 0x6e, 0x37, 0xa9, 0xd7, 0xd1 } };
static HMODULE g_module;
static LONG g_refs;

static void FileNextToDll(const wchar_t* name, wchar_t* out) {
    GetModuleFileNameW(g_module, out, MAX_PATH);
    PathRemoveFileSpecW(out);
    PathAppendW(out, name);
}

class Command : public IExplorerCommand {
    LONG ref = 1;
public:
    Command() { InterlockedIncrement(&g_refs); }
    virtual ~Command() { InterlockedDecrement(&g_refs); }
    IFACEMETHODIMP QueryInterface(REFIID riid, void** ppv) {
        if (riid == IID_IUnknown || riid == __uuidof(IExplorerCommand)) { *ppv = static_cast<IExplorerCommand*>(this); AddRef(); return S_OK; }
        *ppv = nullptr; return E_NOINTERFACE;
    }
    IFACEMETHODIMP_(ULONG) AddRef() { return InterlockedIncrement(&ref); }
    IFACEMETHODIMP_(ULONG) Release() { LONG r = InterlockedDecrement(&ref); if (!r) delete this; return r; }
    IFACEMETHODIMP GetTitle(IShellItemArray*, LPWSTR* title) { return SHStrDupW(L"Convert with ZeeConvert-AIO", title); }
    IFACEMETHODIMP GetIcon(IShellItemArray*, LPWSTR* icon) { wchar_t p[MAX_PATH]; FileNextToDll(L"ZeeConvert-AIO.ico", p); return SHStrDupW(p, icon); }
    IFACEMETHODIMP GetToolTip(IShellItemArray*, LPWSTR* tip) { *tip = nullptr; return E_NOTIMPL; }
    IFACEMETHODIMP GetCanonicalName(GUID* guid) { *guid = CLSID_ZeeConvert; return S_OK; }
    IFACEMETHODIMP GetState(IShellItemArray* items, BOOL, EXPCMDSTATE* state) {
        DWORD count = 1;
        if (items) items->GetCount(&count);
        *state = count == 1 ? ECS_ENABLED : ECS_HIDDEN;  // the format chooser handles one file
        return S_OK;
    }
    IFACEMETHODIMP GetFlags(EXPCMDFLAGS* flags) { *flags = ECF_DEFAULT; return S_OK; }
    IFACEMETHODIMP EnumSubCommands(IEnumExplorerCommand** e) { *e = nullptr; return E_NOTIMPL; }
    IFACEMETHODIMP Invoke(IShellItemArray* items, IBindCtx*) {
        DWORD count = 0;
        if (!items || FAILED(items->GetCount(&count)) || count != 1) return S_OK;
        IShellItem* item;
        if (FAILED(items->GetItemAt(0, &item))) return E_FAIL;
        LPWSTR path;
        HRESULT hr = item->GetDisplayName(SIGDN_FILESYSPATH, &path);
        item->Release();
        if (FAILED(hr)) return hr;
        wchar_t script[MAX_PATH], cmd[4 * MAX_PATH];
        FileNextToDll(L"ZeeConvert-AIO.ps1", script);
        // _TRUNCATE instead of swprintf_s: a too-long path must fail, not terminate Explorer.
        int n = _snwprintf_s(cmd, _TRUNCATE, L"powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"%s\" -Chooser -Path \"%s\"", script, path);
        CoTaskMemFree(path);
        if (n < 0) return HRESULT_FROM_WIN32(ERROR_FILENAME_EXCED_RANGE);
        STARTUPINFOW si = { sizeof si };
        PROCESS_INFORMATION pi;
        if (!CreateProcessW(nullptr, cmd, nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, nullptr, &si, &pi))
            return HRESULT_FROM_WIN32(GetLastError());
        CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
        return S_OK;
    }
};

class Factory : public IClassFactory {
public:
    IFACEMETHODIMP QueryInterface(REFIID riid, void** ppv) {
        if (riid == IID_IUnknown || riid == IID_IClassFactory) { *ppv = static_cast<IClassFactory*>(this); return S_OK; }
        *ppv = nullptr; return E_NOINTERFACE;
    }
    IFACEMETHODIMP_(ULONG) AddRef() { return 2; }   // static object
    IFACEMETHODIMP_(ULONG) Release() { return 1; }
    IFACEMETHODIMP CreateInstance(IUnknown* outer, REFIID riid, void** ppv) {
        *ppv = nullptr;
        if (outer) return CLASS_E_NOAGGREGATION;
        Command* c = new (std::nothrow) Command();
        if (!c) return E_OUTOFMEMORY;
        HRESULT hr = c->QueryInterface(riid, ppv);
        c->Release();
        return hr;
    }
    IFACEMETHODIMP LockServer(BOOL lock) { lock ? InterlockedIncrement(&g_refs) : InterlockedDecrement(&g_refs); return S_OK; }
};
static Factory g_factory;

STDAPI DllGetClassObject(REFCLSID clsid, REFIID riid, void** ppv) {
    if (clsid != CLSID_ZeeConvert) { *ppv = nullptr; return CLASS_E_CLASSNOTAVAILABLE; }
    return g_factory.QueryInterface(riid, ppv);
}
STDAPI DllCanUnloadNow() { return g_refs ? S_FALSE : S_OK; }
BOOL WINAPI DllMain(HINSTANCE h, DWORD reason, void*) {
    if (reason == DLL_PROCESS_ATTACH) { g_module = h; DisableThreadLibraryCalls(h); }
    return TRUE;
}
