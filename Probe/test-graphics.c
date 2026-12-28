// Linux unit tests of the Windows probe decisions with simulated Direct3D responses.
#include <stdlib.h>
#include <assert.h>
#include <string.h>
#include "graphics-check.c"
static int mode, released, destroyed, cleared, presented;
static Object device,context,swap,texture,view;
static char window;
static U32 release_object(Object *o) { assert(o); ++released; return 0; }
static HRESULT get_buffer(Object *s,U32 n,const GUID *g,Object **p) {
    assert(s==&swap && n==0 && g->first==0x6f15aaf2);
    if(mode==44) return -1;
    *p=&texture;
    return 0;
}
static HRESULT render_view(Object *d,Object *t,const void *fmt,Object **v) {
    assert(d==&device && t==&texture && !fmt);
    if(mode==46) return -1;
    *v=&view;
    return 0;
}
static void clear(Object *c,Object *v,const float *color) {
    assert(c==&context && v==&view && color[3]==1.f);
    ++cleared;
}
static HRESULT present(Object *s,U32 sync,U32 flags) {
    assert(s==&swap && sync==1 && !flags && cleared==presented+1);
    ++presented;
    return mode==47 ? -1 : 0;
}
static const Methods devops={.release=release_object,.slot9.render_view=render_view};
static const Methods ctxops={.release=release_object,.clear=clear};
static const Methods swops={.release=release_object,.slot9.get_buffer=get_buffer,.present=present};
HRESULT D3D11CreateDeviceAndSwapChain(void *a,U32 driver,void *b,U32 flags,const U32 *levels,U32 count,U32 sdk,const SwapDesc *desc,Object **s,Object **d,U32 *level,Object **c) {
    assert(!a && driver==1 && !b && !flags && count==1 && *levels==0xb000 && sdk==7);
    assert(desc->window==&window && desc->usage==0x20 && desc->format==28 && desc->windowed==1);
    if(mode==41) return -1;
    device.methods=texture.methods=view.methods=&devops;
    swap.methods=&swops;
    context.methods=&ctxops;
    *d=&device; *c=&context; *s=&swap; *level=mode==42 ? 0xa000 : 0xb000;
    return 0;
}
void *CreateWindowExA(U32 a,const char *cl,const char *name,U32 flags,int x,int y,int w,int h,void *m,void *n,void *j,void *k) {
    assert(!a && !strcmp(cl,"STATIC") && name && flags && x>0 && y>0 && w>0 && h>0 && !m && !n && !j && !k);
    return mode==45 ? NULL : &window;
}
int UpdateWindow(void *w) { assert(w==&window); return 1; }
int DestroyWindow(void *w) { assert(w==&window); ++destroyed; return 1; }
void Sleep(U32 t) { assert(t==350); }
void *GetModuleHandleA(const char *name) { assert(!strcmp(name,"winemetal.dll")); return mode==43 ? NULL : &device; }
void ExitProcess(U32 status) { exit(status); }
int main(void) {
    const int counts[]={0,3,3,3,0,4,5};
    for(mode=41;mode<=47;mode++) {
        released=destroyed=presented=cleared=0;
        assert(check()==(U32)mode);
        assert(released==counts[mode-41] && destroyed==(mode==45 ? 0:1));
    }
    mode=73; released=destroyed=presented=cleared=0;
    assert(check()==73 && released==5 && destroyed==1 && presented==4 && cleared==4);
    return 0;
}
