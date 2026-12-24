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

// Stands in for the methods that only tell something. x64 leaves the arguments to the caller.
static HRESULT STDMETHODCALLTYPE ignore(IFileOperationProgressSink *me) { return S_OK; }

// Without RECYCLE_IF_POSSIBLE the shell deletes for good, and with FOF_NOCONFIRMATION it does not ask.
// When the bin cannot take a folder, the shell asks a second time, for what is in it.
static HRESULT STDMETHODCALLTYPE before(IFileOperationProgressSink *me, DWORD flags, IShellItem *item) {
    Watch *w = (Watch *)me;
    if (w->asked++ == 0 && (flags & TSF_DELETE_RECYCLE_IF_POSSIBLE)) return S_OK;
    w->refused = 1;
    return E_ABORT;
}

static HRESULT STDMETHODCALLTYPE after(IFileOperationProgressSink *me, DWORD flags, IShellItem *item, HRESULT result, IShellItem *in_bin) {
    Watch *w = (Watch *)me;
    w->result = result;
    w->moved = in_bin != NULL;
    return S_OK;
}

static IFileOperationProgressSinkVtbl methods = {
    .QueryInterface = query, .AddRef = keep, .Release = keep, .PreDeleteItem = before, .PostDeleteItem = after,
    .StartOperations = (void *)ignore, .FinishOperations = (void *)ignore, .PreRenameItem = (void *)ignore, .PostRenameItem = (void *)ignore,
    .PreMoveItem = (void *)ignore, .PostMoveItem = (void *)ignore, .PreCopyItem = (void *)ignore, .PostCopyItem = (void *)ignore,
    .PreNewItem = (void *)ignore, .PostNewItem = (void *)ignore, .UpdateProgress = (void *)ignore, .ResetTimer = (void *)ignore,
    .PauseTimer = (void *)ignore, .ResumeTimer = (void *)ignore,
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
