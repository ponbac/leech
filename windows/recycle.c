// Moves a folder to the Recycle Bin with the file operation of File Explorer.
#define COBJMACROS
#include <windows.h>
#include <shobjidl.h>
#include <stdint.h>

#pragma comment(lib, "ole32")
#pragma comment(lib, "shell32")
#pragma comment(lib, "uuid")

#define CANNOT_TAKE 1

typedef struct {
    IFileOperationProgressSink base;
    int asked, refused, moved;
    HRESULT result;
} Watch;

static HRESULT STDMETHODCALLTYPE query(IFileOperationProgressSink *me, REFIID id, void **out) {
    int known = IsEqualIID(id, &IID_IUnknown) || IsEqualIID(id, &IID_IFileOperationProgressSink);
    *out = known ? me : NULL;
    return known ? S_OK : E_NOINTERFACE;
}

// The object is on the stack of the call that waits for the operation.
static ULONG STDMETHODCALLTYPE keep(IFileOperationProgressSink *me) { return 1; }

// Methods that only tell something.
#define IGNORE(name, ...) static HRESULT STDMETHODCALLTYPE name(IFileOperationProgressSink *me __VA_OPT__(,) __VA_ARGS__) { return S_OK; }
IGNORE(tick)
IGNORE(finish, HRESULT)
IGNORE(progress, UINT, UINT)
IGNORE(pre_name, DWORD, IShellItem *, LPCWSTR)
IGNORE(post_name, DWORD, IShellItem *, LPCWSTR, HRESULT, IShellItem *)
IGNORE(pre_place, DWORD, IShellItem *, IShellItem *, LPCWSTR)
IGNORE(post_place, DWORD, IShellItem *, IShellItem *, LPCWSTR, HRESULT, IShellItem *)
IGNORE(post_new, DWORD, IShellItem *, LPCWSTR, LPCWSTR, DWORD, HRESULT, IShellItem *)

// Without RECYCLE_IF_POSSIBLE the shell deletes for good, and with FOF_NOCONFIRMATION it does not ask.
// When the bin cannot take a folder, the shell asks a second time.
static HRESULT STDMETHODCALLTYPE before(IFileOperationProgressSink *me, DWORD flags, IShellItem *item) {
    Watch *w = (Watch *)me;
    if (w->asked++ == 0 && (flags & TSF_DELETE_RECYCLE_IF_POSSIBLE)) return S_OK;
    w->refused = 1;
    return E_ABORT;
}

static HRESULT STDMETHODCALLTYPE after(IFileOperationProgressSink *me, DWORD flags, IShellItem *item, HRESULT result, IShellItem *in_bin) {
    Watch *w = (Watch *)me;
    w->result = result;
    w->moved = SUCCEEDED(result) && in_bin != NULL;
    return S_OK;
}

static IFileOperationProgressSinkVtbl methods = {
    .QueryInterface = query, .AddRef = keep, .Release = keep, .PreDeleteItem = before, .PostDeleteItem = after,
    .StartOperations = tick, .ResetTimer = tick, .PauseTimer = tick, .ResumeTimer = tick, .FinishOperations = finish, .UpdateProgress = progress,
    .PreRenameItem = pre_name, .PostRenameItem = post_name, .PreMoveItem = pre_place, .PostMoveItem = post_place,
    .PreCopyItem = pre_place, .PostCopyItem = post_place, .PreNewItem = pre_name, .PostNewItem = post_new,
};

// 0 when the folder is in the bin, CANNOT_TAKE, or the error. Without a 0 it is still in its place.
int32_t leech_recycle(const uint16_t *path) {
    HRESULT hr = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    if (FAILED(hr)) return hr;
    Watch watch = { .base.lpVtbl = &methods };
    IFileOperation *op = NULL;
    IShellItem *item = NULL;
    hr = CoCreateInstance(&CLSID_FileOperation, NULL, CLSCTX_INPROC_SERVER, &IID_IFileOperation, (void **)&op);
    if (SUCCEEDED(hr)) hr = IFileOperation_SetOperationFlags(op, FOF_NO_UI | FOF_ALLOWUNDO | FOFX_RECYCLEONDELETE | FOFX_EARLYFAILURE);
    if (SUCCEEDED(hr)) hr = SHCreateItemFromParsingName((PCWSTR)path, NULL, &IID_IShellItem, (void **)&item);
    if (SUCCEEDED(hr)) hr = IFileOperation_DeleteItem(op, item, &watch.base);
    if (SUCCEEDED(hr)) hr = IFileOperation_PerformOperations(op);
    if (item) IShellItem_Release(item);
    if (op) IFileOperation_Release(op);
    CoUninitialize();
    if (watch.refused) return CANNOT_TAKE;
    if (watch.moved) return 0;
    return FAILED(watch.result) ? watch.result : FAILED(hr) ? hr : E_FAIL;
}
