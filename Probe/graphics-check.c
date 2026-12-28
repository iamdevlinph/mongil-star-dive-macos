// Standalone x64 Direct3D 11 test. No network, file I/O or game code.
// Minimal Windows SDK declarations. COM slots are from d3d11.h and dxgi.h.
// The Windows x64 ABI is selected by build-probe.sh.
#include <stddef.h>
typedef unsigned int U32;
typedef int HRESULT;
typedef struct { U32 width,height,hz,divisor,format,scan,scaling,count,quality,usage,buffers;
                 void *window; U32 windowed,effect,flags; } SwapDesc;
typedef struct { U32 first; unsigned short second,third; unsigned char bytes[8]; } GUID;
typedef struct Object Object;
struct Object { const struct Methods *methods; };
typedef struct Methods {
    void *unused[2];
    U32 (*release)(Object *);
    void *padding[5];
    HRESULT (*present)(Object *,U32,U32);
    union {
        HRESULT (*get_buffer)(Object *,U32,const GUID *,Object **);
        HRESULT (*render_view)(Object *,Object *,const void *,Object **);
    } slot9;
    void *skip[40];
    void (*clear)(Object *,Object *,const float *);
} Methods;

_Static_assert(sizeof(SwapDesc)==72 && offsetof(SwapDesc,window)==48,"DXGI x64 layout");
_Static_assert(offsetof(Methods,clear)==50*8 && offsetof(Methods,slot9)==9*8,"D3D11 x64 layout");
extern HRESULT D3D11CreateDeviceAndSwapChain(void *,U32,void *,U32,const U32 *,U32,U32,
                                               const SwapDesc *,Object **,Object **,U32 *,Object **);
extern void *CreateWindowExA(U32,const char *,const char *,U32,int,int,int,int,void *,void *,void *,void *);
extern int UpdateWindow(void *);
extern int DestroyWindow(void *);
extern void *GetModuleHandleA(const char *);
extern void Sleep(U32);
extern void ExitProcess(U32) __attribute__((noreturn));

static U32 draw(void *window) {
    Object *dev=0, *context=0, *swap=0, *texture=0, *view=0;
    U32 request=0xb000, level=0;  // D3D_FEATURE_LEVEL_11_0
    const SwapDesc desc={384,160,60,1,28,0,0,1,0,0x20,2,window,1,0,0};
    // Hardware device, SDK version 7, RGBA8 render target, windowed swap chain.
    HRESULT hr=D3D11CreateDeviceAndSwapChain(0,1,0,0,&request,1,7,&desc,&swap,&dev,&level,&context);
    if(hr<0 || !dev || !context || !swap) return 41;
    static const GUID texture2d={0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}};
    static const float teal[]={0.043f,0.71f,0.68f,1.f};
    U32 result;
    if(level<request) result=42;
    else if(!GetModuleHandleA("winemetal.dll")) result=43;
    else if(swap->methods->slot9.get_buffer(swap,0,&texture2d,&texture)<0 || !texture) result=44;
    else if(dev->methods->slot9.render_view(dev,texture,0,&view)<0 || !view) result=46;
    else {
        result=47;
        for(int i=0;i<4;i++) {
            context->methods->clear(context,view,teal);
            hr=swap->methods->present(swap,1,0);
            if(hr<0) {result=47; break;}
            if(hr==0) result=73;
            Sleep(350);
        }
    }
    if(view) view->methods->release(view);
    if(texture) texture->methods->release(texture);
    swap->methods->release(swap);
    context->methods->release(context);
    dev->methods->release(dev);
    return result;
}
static U32 check(void) {
    void *w=CreateWindowExA(0,"STATIC","Mongil  /  DirectX 11 check",0x10cf0000,96,96,400,200,0,0,0,0);
    if(!w) return 45;
    UpdateWindow(w);
    U32 result=draw(w);
    DestroyWindow(w);
    return result;
}
void probe_start(void) { ExitProcess(check()); } // 73 is a positive result. Wine exiting with 0 is inconclusive.
