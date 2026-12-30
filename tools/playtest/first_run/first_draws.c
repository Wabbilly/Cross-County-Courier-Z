// Sits between Godot and the graphics driver and writes down what is drawn for the first time (P5, batch B14). Used by first_run.sh on Linux; nothing of it is in the game.
//   gcc -O2 -shared -fPIC -o first_draws.so first_draws.c -ldl;  FIRST_DRAWS=/tmp/log FIRST_DRAWS_MARK=/tmp/mark LD_PRELOAD=./first_draws.so godot ...
// One line for everything a draw call uses that no draw call has used before. That is the moment a phone has to get it ready:
//   P frame target program layout blend     a pipeline: this program, into this kind of target, from corners laid out like this. (Apple's driver finishes a shader for each of these)
//   N program words                         what kind of program that is: its switches, then the names of the numbers and pictures its material has. Once for each program
//   B frame target bytes what born index    a mesh: s its corners, l only another list of its triangles (a simpler version for further off), i the places of many at once,
//                                           d numbers that are written again and again. born: the frame in which it was sent to the chip. index: bytes of its list of triangles
//   T frame target bytes WxHxD born         a picture (not one that the chip itself has drawn, like the driver's mirror)
//   R frame bytes                           a picture that has been sent again since it was last drawn
//   U frame bytes                           everything sent to the graphics chip in that frame
//   M frame text                            whatever the game wrote into the mark file meanwhile
// target is the kind of picture that is drawn into: its colour and depth formats, xN if it has N samples a pixel.
// P, B and T end with "stage" when that picture is the small one of scripts/draw_ahead.gd and draw_garage.gd, which nobody sees (64 pixels wide, CFG.warm.draw.size).
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

typedef unsigned int u32; typedef int i32; typedef long isz; typedef unsigned char u8; typedef char ch;
#define MAXB 262144
#define MAXT 65536
#define MAXV 65536
#define MAXF 8192
#define MAXP 16384
#define ATTR 16
#define UNITS 40
typedef struct { isz size; u32 usage; u8 used; long born; } Buf;
typedef struct { isz bytes; int w, h, d; u32 fmt; u8 used, sent, target, own; long born; } Tex;
typedef struct { u32 vbo; int size; u32 type; int norm, stride, div; u8 on; } Att;
typedef struct { Att a[ATTR]; u32 ibo; } Vao;
typedef struct { char c[24], d[24], s[24]; } Fbo;
typedef struct { u32 fmt; int samples; } Rb;
typedef struct { u8 known, named; u32 again; int n; int unit[24]; u32 type[24]; char *sig; } Prog;
static Buf *buf; static Tex *tex; static Vao *vao; static Fbo *fbo; static Rb *rb; static Prog *prog;
static u32 cur_ab, cur_ub, cur_vao, cur_prog, cur_fbo, cur_rb, unit; static u32 bound[UNITS][4];
static int blend, bs_rgb = 1, bd_rgb, bs_a = 1, bd_a, beq = 0x8006; static u8 mask[4] = {1, 1, 1, 1};
static long frame; static isz sent_now; static FILE *out; static const char *mark; static struct timespec mark_t;
static uint64_t *seen; static long seen_n, draws; static char **shader_sig;
#define SEEN (1 << 20)

static void start(void) {
    if (buf) return;
    buf = calloc(MAXB, sizeof *buf); tex = calloc(MAXT, sizeof *tex); vao = calloc(MAXV, sizeof *vao); fbo = calloc(MAXF, sizeof *fbo); rb = calloc(MAXF, sizeof *rb); prog = calloc(MAXP, sizeof *prog); seen = calloc(SEEN, 8); shader_sig = calloc(MAXP, sizeof(char *));
    const char *p = getenv("FIRST_DRAWS"); out = fopen(p ? p : "/tmp/first_draws.log", "w"); mark = getenv("FIRST_DRAWS_MARK");
}
static uint64_t mix(uint64_t h, uint64_t v) { h ^= v + 0x9e3779b97f4a7c15ull + (h << 6) + (h >> 2); return h * 0xff51afd7ed558ccdull; }
static int first(uint64_t h) {
    if (!h) h = 1;
    for (long i = h & (SEEN - 1);; i = (i + 1) & (SEEN - 1)) { if (seen[i] == h) return 0; if (!seen[i]) { seen[i] = h; seen_n++; return 1; } }
}
static int tt(u32 target) { switch (target) { case 0x0DE1: return 0; case 0x8C1A: return 1; case 0x806F: return 2; default: return 3; } }      // 2D, 2D array, 3D, cube
static int st(u32 type) { switch (type) { case 0x8DC1: case 0x8DC4: case 0x8DCF: case 0x8DD7: return 1; case 0x8B5F: case 0x8DCB: case 0x8DD3: return 2; case 0x8B60: case 0x8DC5: case 0x8DCC: case 0x8DD4: return 3; default: return 0; } }
static const char *fmt(u32 f, char *b) {
    switch (f) { case 0x8058: return "RGBA8"; case 0x8059: return "RGB10A2"; case 0x881A: return "RGBA16F"; case 0x81A6: return "D24"; case 0x81A5: return "D16"; case 0x88F0: return "D24S8"; case 0x8CAC: return "D32F"; case 0x8051: return "RGB8"; case 0x8229: return "R8"; case 0x8C43: return "SRGB8A8"; case 0x8C3A: return "R11G11B10F"; }
    sprintf(b, "%x", f); return b;
}

#define REAL(ret, name, args) static ret (*r_##name) args
REAL(void, glBindBuffer, (u32, u32)); REAL(void, glBufferData, (u32, isz, const void *, u32)); REAL(void, glBufferSubData, (u32, isz, isz, const void *)); REAL(void *, glMapBufferRange, (u32, isz, isz, u32));
REAL(void, glDeleteBuffers, (int, const u32 *)); REAL(void, glBindVertexArray, (u32)); REAL(void, glDeleteVertexArrays, (int, const u32 *));
REAL(void, glVertexAttribPointer, (u32, int, u32, u8, int, const void *)); REAL(void, glVertexAttribIPointer, (u32, int, u32, int, const void *)); REAL(void, glEnableVertexAttribArray, (u32)); REAL(void, glDisableVertexAttribArray, (u32)); REAL(void, glVertexAttribDivisor, (u32, u32));
REAL(void, glUseProgram, (u32)); REAL(void, glLinkProgram, (u32)); REAL(void, glDeleteProgram, (u32)); REAL(void, glGetProgramiv, (u32, u32, int *)); REAL(void, glGetActiveUniform, (u32, u32, int, int *, int *, u32 *, ch *)); REAL(int, glGetUniformLocation, (u32, const ch *)); REAL(void, glGetUniformiv, (u32, int, int *));
REAL(void, glShaderSource, (u32, int, const ch *const *, const int *)); REAL(void, glAttachShader, (u32, u32));
REAL(void, glActiveTexture, (u32)); REAL(void, glBindTexture, (u32, u32)); REAL(void, glDeleteTextures, (int, const u32 *)); REAL(void, glGenerateMipmap, (u32));
REAL(void, glTexImage2D, (u32, int, int, int, int, int, u32, u32, const void *)); REAL(void, glTexImage3D, (u32, int, int, int, int, int, int, u32, u32, const void *));
REAL(void, glTexSubImage2D, (u32, int, int, int, int, int, u32, u32, const void *)); REAL(void, glTexSubImage3D, (u32, int, int, int, int, int, int, int, u32, u32, const void *));
REAL(void, glTexStorage2D, (u32, int, u32, int, int)); REAL(void, glTexStorage3D, (u32, int, u32, int, int, int));
REAL(void, glCompressedTexImage2D, (u32, int, u32, int, int, int, int, const void *)); REAL(void, glCompressedTexImage3D, (u32, int, u32, int, int, int, int, int, const void *)); REAL(void, glCompressedTexSubImage2D, (u32, int, int, int, int, int, u32, int, const void *)); REAL(void, glCompressedTexSubImage3D, (u32, int, int, int, int, int, int, int, u32, int, const void *));
REAL(void, glBindFramebuffer, (u32, u32)); REAL(void, glDeleteFramebuffers, (int, const u32 *)); REAL(void, glFramebufferTexture2D, (u32, u32, u32, u32, int)); REAL(void, glFramebufferTextureLayer, (u32, u32, u32, int, int)); REAL(void, glFramebufferRenderbuffer, (u32, u32, u32, u32));
REAL(void, glFramebufferTexture2DMultisampleEXT, (u32, u32, u32, u32, int, int)); REAL(void, glBindRenderbuffer, (u32, u32)); REAL(void, glRenderbufferStorage, (u32, u32, int, int)); REAL(void, glRenderbufferStorageMultisample, (u32, int, u32, int, int)); REAL(void, glRenderbufferStorageMultisampleEXT, (u32, int, u32, int, int));
REAL(void, glEnable, (u32)); REAL(void, glDisable, (u32)); REAL(void, glBlendFunc, (u32, u32)); REAL(void, glBlendFuncSeparate, (u32, u32, u32, u32)); REAL(void, glBlendEquation, (u32)); REAL(void, glColorMask, (u8, u8, u8, u8));
REAL(void, glViewport, (int, int, int, int)); REAL(void, glDrawArrays, (u32, int, int)); REAL(void, glDrawElements, (u32, int, u32, const void *)); REAL(void, glDrawArraysInstanced, (u32, int, int, int)); REAL(void, glDrawElementsInstanced, (u32, int, u32, const void *, int)); REAL(void, glDrawRangeElements, (u32, u32, u32, int, u32, const void *));
REAL(u32, eglSwapBuffers, (void *, void *)); REAL(void, glXSwapBuffers, (void *, unsigned long));

static u32 *which(u32 target) { return target == 0x8892 ? &cur_ab : target == 0x8893 ? &vao[cur_vao % MAXV].ibo : &cur_ub; }
static void w_glBindBuffer(u32 t, u32 id) { *which(t) = id; r_glBindBuffer(t, id); }
static void w_glBufferData(u32 t, isz n, const void *p, u32 use) { Buf *b = &buf[*which(t) % MAXB]; b->size = n; b->usage = use; b->born = frame; if (p) sent_now += n; r_glBufferData(t, n, p, use); }
static void w_glBufferSubData(u32 t, isz o, isz n, const void *p) { sent_now += n; r_glBufferSubData(t, o, n, p); }
static void *w_glMapBufferRange(u32 t, isz o, isz n, u32 a) { if (a & 2) sent_now += n; return r_glMapBufferRange(t, o, n, a); }
static void w_glDeleteBuffers(int n, const u32 *ids) { for (int i = 0; i < n; i++) memset(&buf[ids[i] % MAXB], 0, sizeof(Buf)); r_glDeleteBuffers(n, ids); }
static void w_glBindVertexArray(u32 id) { cur_vao = id; r_glBindVertexArray(id); }
static void w_glDeleteVertexArrays(int n, const u32 *ids) { for (int i = 0; i < n; i++) memset(&vao[ids[i] % MAXV], 0, sizeof(Vao)); r_glDeleteVertexArrays(n, ids); }
static void att(u32 i, int s, u32 t, int nrm, int stride) { if (i < ATTR) { Att *a = &vao[cur_vao % MAXV].a[i]; a->vbo = cur_ab; a->size = s; a->type = t; a->norm = nrm; a->stride = stride; } }
static void w_glVertexAttribPointer(u32 i, int s, u32 t, u8 n, int st_, const void *p) { att(i, s, t, n, st_); r_glVertexAttribPointer(i, s, t, n, st_, p); }
static void w_glVertexAttribIPointer(u32 i, int s, u32 t, int st_, const void *p) { att(i, s, t, 2, st_); r_glVertexAttribIPointer(i, s, t, st_, p); }
static void w_glEnableVertexAttribArray(u32 i) { if (i < ATTR) vao[cur_vao % MAXV].a[i].on = 1; r_glEnableVertexAttribArray(i); }
static void w_glDisableVertexAttribArray(u32 i) { if (i < ATTR) vao[cur_vao % MAXV].a[i].on = 0; r_glDisableVertexAttribArray(i); }
static void w_glVertexAttribDivisor(u32 i, u32 d) { if (i < ATTR) vao[cur_vao % MAXV].a[i].div = d; r_glVertexAttribDivisor(i, d); }
static void w_glUseProgram(u32 p) { cur_prog = p; r_glUseProgram(p); }
static void w_glLinkProgram(u32 p) { prog[p % MAXP].known = 0; r_glLinkProgram(p); }
static void w_glDeleteProgram(u32 p) { Prog *x = &prog[p % MAXP]; free(x->sig); x->sig = NULL; x->known = x->named = 0; x->again++; r_glDeleteProgram(p); }      // (the next one may get its number)
// What a shader is, out of its own text: the switches it was built with, and the names its material's numbers and pictures have.
static void w_glShaderSource(u32 id, int n, const ch *const *text, const int *len) {
    char *sig = calloc(1, 700); int at = 0, words = 0; const char *t = text[0]; const char *end = t + (len ? len[0] : (int)strlen(t)); int defs = 1;
    while (t < end && at < 640) {
        const char *nl = memchr(t, '\n', end - t); int l = nl ? (int)(nl - t) : (int)(end - t); char line[200]; int k = l < 199 ? l : 199; memcpy(line, t, k); line[k] = 0;
        if (strstr(line, "precision highp float")) defs = 0;
        char w[128];
        if (defs && sscanf(line, "#define %127s", w) == 1) { if (strcmp(w, "samplerExternalOES") && strcmp(w, "ViewIndex") && strcmp(w, "MAX_VIEWS") && !strstr(w, "MAX_") && !strstr(w, "SHADOWS") && strcmp(w, "MATERIAL_UNIFORMS_USED")) at += snprintf(sig + at, 700 - at, "%s ", w); }
        else if (!defs && words < 14) { char *m = strstr(line, " m_"); if (m && (strstr(line, "uniform") || strchr(line, ';')) && !strchr(line, '=') && !strchr(line, '(')) { if (sscanf(m + 3, "%127[a-zA-Z0-9_]", w) == 1) { at += snprintf(sig + at, 700 - at, "%s%s", words ? "," : ": ", w); words++; } } }
        if (!nl) break; t = nl + 1;
    }
    free(shader_sig[id % MAXP]); shader_sig[id % MAXP] = sig; r_glShaderSource(id, n, text, len);
}
static void w_glAttachShader(u32 p, u32 s) { if (shader_sig[s % MAXP]) { Prog *x = &prog[p % MAXP]; if (!x->sig || strlen(x->sig) < strlen(shader_sig[s % MAXP])) { free(x->sig); x->sig = strdup(shader_sig[s % MAXP]); } } r_glAttachShader(p, s); }
static void w_glActiveTexture(u32 t) { unit = t - 0x84C0; r_glActiveTexture(t); }
static void w_glBindTexture(u32 t, u32 id) { if (unit < UNITS) bound[unit][tt(t)] = id; tex[id % MAXT].target = tt(t); r_glBindTexture(t, id); }
static void w_glDeleteTextures(int n, const u32 *ids) { for (int i = 0; i < n; i++) memset(&tex[ids[i] % MAXT], 0, sizeof(Tex)); r_glDeleteTextures(n, ids); }
static Tex *now(u32 t) { return &tex[(unit < UNITS ? bound[unit][tt(t)] : 0) % MAXT]; }
static int per(u32 f, u32 type) { int c = f == 0x1903 || f == 0x1902 || f == 0x8D94 ? 1 : f == 0x8227 || f == 0x8228 ? 2 : f == 0x1907 ? 3 : 4; return type == 0x1406 || type == 0x1405 || type == 0x1404 ? c * 4 : type == 0x140B || type == 0x1403 || type == 0x1402 ? c * 2 : type == 0x8368 || type == 0x8C3B ? 4 : type == 0x8033 || type == 0x8034 || type == 0x8363 ? 2 : c; }
static void size(Tex *x, int lv, int w, int h, int d, u32 f) { if (lv == 0) { x->born = frame; x->w = w; x->h = h; x->d = d; x->fmt = f; x->bytes = 0; } }
static void sent(Tex *x, isz n, const void *p) { x->bytes += n; if (p) { sent_now += n; x->sent = x->own = 1; } }
static void w_glTexImage2D(u32 t, int l, int i, int w, int h, int b, u32 f, u32 y, const void *p) { Tex *x = now(t); size(x, l, w, h, 1, i); sent(x, (isz)w * h * per(f, y), p); r_glTexImage2D(t, l, i, w, h, b, f, y, p); }
static void w_glTexImage3D(u32 t, int l, int i, int w, int h, int d, int b, u32 f, u32 y, const void *p) { Tex *x = now(t); size(x, l, w, h, d, i); sent(x, (isz)w * h * d * per(f, y), p); r_glTexImage3D(t, l, i, w, h, d, b, f, y, p); }
static void again(u32 t, isz n) { Tex *x = now(t); sent_now += n; x->sent = x->own = 1; if (x->bytes < n) x->bytes = n; }
static void w_glTexSubImage2D(u32 t, int l, int x, int y, int w, int h, u32 f, u32 ty, const void *p) { again(t, (isz)w * h * per(f, ty)); r_glTexSubImage2D(t, l, x, y, w, h, f, ty, p); }
static void w_glTexSubImage3D(u32 t, int l, int x, int y, int z, int w, int h, int d, u32 f, u32 ty, const void *p) { again(t, (isz)w * h * d * per(f, ty)); r_glTexSubImage3D(t, l, x, y, z, w, h, d, f, ty, p); }
static void w_glTexStorage2D(u32 t, int n, u32 f, int w, int h) { size(now(t), 0, w, h, 1, f); r_glTexStorage2D(t, n, f, w, h); }
static void w_glTexStorage3D(u32 t, int n, u32 f, int w, int h, int d) { size(now(t), 0, w, h, d, f); r_glTexStorage3D(t, n, f, w, h, d); }
static void w_glCompressedTexImage2D(u32 t, int l, u32 i, int w, int h, int b, int n, const void *p) { Tex *x = now(t); size(x, l, w, h, 1, i); sent(x, n, p); r_glCompressedTexImage2D(t, l, i, w, h, b, n, p); }
static void w_glCompressedTexImage3D(u32 t, int l, u32 i, int w, int h, int d, int b, int n, const void *p) { Tex *x = now(t); size(x, l, w, h, d, i); sent(x, n, p); r_glCompressedTexImage3D(t, l, i, w, h, d, b, n, p); }
static void w_glCompressedTexSubImage2D(u32 t, int l, int x, int y, int w, int h, u32 f, int n, const void *p) { again(t, n); r_glCompressedTexSubImage2D(t, l, x, y, w, h, f, n, p); }
static void w_glCompressedTexSubImage3D(u32 t, int l, int x, int y, int z, int w, int h, int d, u32 f, int n, const void *p) { again(t, n); r_glCompressedTexSubImage3D(t, l, x, y, z, w, h, d, f, n, p); }
static void w_glBindFramebuffer(u32 t, u32 id) { if (t != 0x8CA8) cur_fbo = id; r_glBindFramebuffer(t, id); }
static u32 read_fbo_skip(u32 t) { return t == 0x8CA8; }
static void hang(u32 at, u32 f, int n) { Fbo *x = &fbo[cur_fbo % MAXF]; char b[16], s[24]; snprintf(s, sizeof s, n > 1 ? "%sx%d" : "%s", fmt(f, b), n); if (at == 0x8CE0) strcpy(x->c, s); else if (at == 0x8D00 || at == 0x821A) strcpy(x->d, s); }
static void w_glFramebufferTexture2D(u32 t, u32 at, u32 tt_, u32 id, int l) { if (!read_fbo_skip(t)) hang(at, tex[id % MAXT].fmt, 1); r_glFramebufferTexture2D(t, at, tt_, id, l); }
static void w_glFramebufferTexture2DMultisampleEXT(u32 t, u32 at, u32 tt_, u32 id, int l, int n) { if (!read_fbo_skip(t)) hang(at, tex[id % MAXT].fmt, n); r_glFramebufferTexture2DMultisampleEXT(t, at, tt_, id, l, n); }
static void w_glFramebufferTextureLayer(u32 t, u32 at, u32 id, int l, int y) { if (!read_fbo_skip(t)) hang(at, tex[id % MAXT].fmt, 1); r_glFramebufferTextureLayer(t, at, id, l, y); }
static void w_glFramebufferRenderbuffer(u32 t, u32 at, u32 rt, u32 id) { if (!read_fbo_skip(t)) hang(at, rb[id % MAXF].fmt, rb[id % MAXF].samples); r_glFramebufferRenderbuffer(t, at, rt, id); }
static void w_glDeleteFramebuffers(int n, const u32 *ids) { for (int i = 0; i < n; i++) memset(&fbo[ids[i] % MAXF], 0, sizeof(Fbo)); r_glDeleteFramebuffers(n, ids); }
static void w_glBindRenderbuffer(u32 t, u32 id) { cur_rb = id; r_glBindRenderbuffer(t, id); }
static void w_glRenderbufferStorage(u32 t, u32 f, int w, int h) { rb[cur_rb % MAXF].fmt = f; rb[cur_rb % MAXF].samples = 1; r_glRenderbufferStorage(t, f, w, h); }
static void w_glRenderbufferStorageMultisample(u32 t, int n, u32 f, int w, int h) { rb[cur_rb % MAXF].fmt = f; rb[cur_rb % MAXF].samples = n; r_glRenderbufferStorageMultisample(t, n, f, w, h); }
static void w_glRenderbufferStorageMultisampleEXT(u32 t, int n, u32 f, int w, int h) { rb[cur_rb % MAXF].fmt = f; rb[cur_rb % MAXF].samples = n; r_glRenderbufferStorageMultisampleEXT(t, n, f, w, h); }
static int unseen = 0;      // nothing gets drawn, the corners are only moved (whoever hangs on a skeleton): what is left of the last blend does not matter
static void w_glEnable(u32 c) { if (c == 0x0BE2) blend = 1; if (c == 0x8C89) unseen = 1; r_glEnable(c); }
static void w_glDisable(u32 c) { if (c == 0x0BE2) blend = 0; if (c == 0x8C89) unseen = 0; r_glDisable(c); }
static void w_glBlendFunc(u32 s, u32 d) { bs_rgb = bs_a = s; bd_rgb = bd_a = d; r_glBlendFunc(s, d); }
static void w_glBlendFuncSeparate(u32 s, u32 d, u32 sa, u32 da) { bs_rgb = s; bd_rgb = d; bs_a = sa; bd_a = da; r_glBlendFuncSeparate(s, d, sa, da); }
static void w_glBlendEquation(u32 e) { beq = e; r_glBlendEquation(e); }
static void w_glColorMask(u8 r, u8 g, u8 b, u8 a) { mask[0] = r; mask[1] = g; mask[2] = b; mask[3] = a; r_glColorMask(r, g, b, a); }

static int wide = 9999;
static void w_glViewport(int x, int y, int w, int h) { wide = w; r_glViewport(x, y, w, h); }
#define ON (wide <= 64 ? " stage" : "")

static void draw(int indexed) {
    draws++;
    Prog *p = &prog[cur_prog % MAXP]; Vao *v = &vao[cur_vao % MAXV]; char where[64];
    if (cur_fbo == 0) strcpy(where, "screen"); else snprintf(where, sizeof where, "%s+%s", fbo[cur_fbo % MAXF].c[0] ? fbo[cur_fbo % MAXF].c : "-", fbo[cur_fbo % MAXF].d[0] ? fbo[cur_fbo % MAXF].d : "-");
    if (!p->known && cur_prog) {
        int n = 0; p->known = 1; p->n = 0; r_glGetProgramiv(cur_prog, 0x8B86, &n);
        for (int i = 0; i < n && p->n < 24; i++) { char name[256]; int len, sz; u32 ty; r_glGetActiveUniform(cur_prog, i, 256, &len, &sz, &ty, name);
            if ((ty >= 0x8B5E && ty <= 0x8B62) || (ty >= 0x8DC1 && ty <= 0x8DD7)) { int u = 0; r_glGetUniformiv(cur_prog, r_glGetUniformLocation(cur_prog, name), &u); p->unit[p->n] = u; p->type[p->n++] = ty; } }
    }
    uint64_t h = 7, l = 11; for (const char *c = where; *c; c++) h = mix(h, *c);
    for (int i = 0; i < ATTR; i++) if (v->a[i].on) { Att *a = &v->a[i]; l = mix(mix(mix(mix(l, i * 64 + a->size), a->type), a->norm * 4096 + a->stride), a->div); }
    uint64_t b = blend ? mix(mix(mix(bs_rgb, bd_rgb), mix(bs_a, bd_a)), beq) : 3; b = mix(b, mask[0] | mask[1] << 1 | mask[2] << 2 | mask[3] << 3);
    if (unseen) b = 5;
    if (!p->named && cur_prog) { p->named = 1; fprintf(out, "N %u.%u %s\n", cur_prog, p->again, p->sig ? p->sig : "?"); }
    if (first(mix(mix(mix(mix(h, cur_prog), p->again), l), b))) fprintf(out, "P %ld %s %u.%u %llx %s%s\n", frame, where, cur_prog, p->again, (unsigned long long)(l & 0xffffff), blend ? "blend" : "solid", ON);
    isz fresh = 0; long born = 0; int corners = 0; isz list = 0;
    for (int i = 0; i < ATTR; i++) if (v->a[i].on && v->a[i].vbo) { Buf *x = &buf[v->a[i].vbo % MAXB]; if (x->used) continue; x->used = 1;
        if (v->a[i].div || x->usage != 0x88E4) fprintf(out, "B %ld %s %ld %c %ld 0%s\n", frame, where, x->size, v->a[i].div ? 'i' : 'd', x->born, ON);
        else { fresh += x->size; corners = 1; if (x->born > born) born = x->born; } }
    if (indexed && v->ibo) { Buf *x = &buf[v->ibo % MAXB]; if (!x->used) { x->used = 1; if (x->usage == 0x88E4) { fresh += x->size; list = x->size; if (x->born > born) born = x->born; } } }
    if (fresh) fprintf(out, "B %ld %s %ld %c %ld %ld%s\n", frame, where, fresh, corners ? 's' : 'l', born, list, ON);
    for (int i = 0; i < p->n; i++) if (p->unit[i] < UNITS) { u32 id = bound[p->unit[i]][st(p->type[i])]; Tex *x = &tex[id % MAXT]; if (!id) continue;
        if (!x->used) { x->used = 1; x->sent = 0; if (x->own) fprintf(out, "T %ld %s %ld %dx%dx%d %ld%s\n", frame, where, x->bytes, x->w, x->h, x->d, x->born, ON); }
        else if (x->sent) { x->sent = 0; fprintf(out, "R %ld %ld %dx%dx%d\n", frame, x->bytes, x->w, x->h, x->d); } }
}
static void w_glDrawArrays(u32 m, int f, int n) { draw(0); r_glDrawArrays(m, f, n); }
static void w_glDrawElements(u32 m, int n, u32 t, const void *p) { draw(1); r_glDrawElements(m, n, t, p); }
static void w_glDrawArraysInstanced(u32 m, int f, int n, int k) { draw(0); r_glDrawArraysInstanced(m, f, n, k); }
static void w_glDrawElementsInstanced(u32 m, int n, u32 t, const void *p, int k) { draw(1); r_glDrawElementsInstanced(m, n, t, p, k); }
static void w_glDrawRangeElements(u32 m, u32 a, u32 b, int n, u32 t, const void *p) { draw(1); r_glDrawRangeElements(m, a, b, n, t, p); }

static void turn(void) {
    if (sent_now) fprintf(out, "U %ld %ld %ld\n", frame, sent_now, draws);
    sent_now = 0; draws = 0; frame++;
    struct stat s;
    if (mark && stat(mark, &s) == 0 && (s.st_mtim.tv_nsec != mark_t.tv_nsec || s.st_mtim.tv_sec != mark_t.tv_sec)) {
        mark_t = s.st_mtim; FILE *f = fopen(mark, "r"); char b[512];
        if (f) { while (fgets(b, sizeof b, f)) { b[strcspn(b, "\n")] = 0; if (b[0]) fprintf(out, "M %ld %s\n", frame - 1, b); } fclose(f); }      // (written before the picture that has just gone out was drawn)
    }
    if (frame % 30 == 0) fflush(out);
}
static u32 w_eglSwapBuffers(void *d, void *s) { u32 r = r_eglSwapBuffers(d, s); turn(); return r; }
static void w_glXSwapBuffers(void *d, unsigned long w) { r_glXSwapBuffers(d, w); turn(); }

typedef struct { const char *name; void *mine; void **real; } Hook;
#define H(n) {#n, (void *)w_##n, (void **)&r_##n}
#define K(n) {#n, NULL, (void **)&r_##n}
static Hook hooks[] = {H(glBindBuffer), H(glBufferData), H(glBufferSubData), H(glMapBufferRange), H(glDeleteBuffers), H(glBindVertexArray), H(glDeleteVertexArrays), H(glVertexAttribPointer), H(glVertexAttribIPointer), H(glEnableVertexAttribArray), H(glDisableVertexAttribArray), H(glVertexAttribDivisor),
    H(glUseProgram), H(glLinkProgram), H(glDeleteProgram), K(glGetProgramiv), K(glGetActiveUniform), K(glGetUniformLocation), K(glGetUniformiv), H(glShaderSource), H(glAttachShader), H(glActiveTexture), H(glBindTexture), H(glDeleteTextures), H(glTexImage2D), H(glTexImage3D), H(glTexSubImage2D), H(glTexSubImage3D), H(glTexStorage2D), H(glTexStorage3D),
    H(glCompressedTexImage2D), H(glCompressedTexImage3D), H(glCompressedTexSubImage2D), H(glCompressedTexSubImage3D), H(glBindFramebuffer), H(glDeleteFramebuffers), H(glFramebufferTexture2D), H(glFramebufferTexture2DMultisampleEXT), H(glFramebufferTextureLayer), H(glFramebufferRenderbuffer), H(glBindRenderbuffer), H(glRenderbufferStorage), H(glRenderbufferStorageMultisample), H(glRenderbufferStorageMultisampleEXT),
    H(glEnable), H(glDisable), H(glBlendFunc), H(glBlendFuncSeparate), H(glBlendEquation), H(glColorMask), H(glViewport), H(glDrawArrays), H(glDrawElements), H(glDrawArraysInstanced), H(glDrawElementsInstanced), H(glDrawRangeElements), H(eglSwapBuffers), H(glXSwapBuffers), {NULL, NULL, NULL}};
static void *swap(const char *name, void *p) {
    if (!p || !name) return p;
    for (Hook *h = hooks; h->name; h++) if (!strcmp(h->name, name)) { start(); *h->real = p; return h->mine ? h->mine : p; }
    return p;
}
static void *(*r_glx)(const u8 *), *(*r_egl)(const char *);
static void *my_glx(const u8 *n) { return swap((const char *)n, r_glx(n)); }
static void *my_egl(const char *n) { return swap(n, r_egl(n)); }
void *dlsym(void *lib, const char *name) {
    static void *(*real)(void *, const char *);
    if (!real) { real = dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.34"); if (!real) real = dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.2.5"); }
    void *p = real(lib, name);
    if (!p || !name) return p;
    Dl_info who; int godot = dladdr(__builtin_return_address(0), &who) && who.dli_fname && strstr(who.dli_fname, "godot");      // only what the game itself asks for: the driver's own parts look functions up as well
    if (!godot) return p;
    if (!strcmp(name, "glXGetProcAddressARB") || !strcmp(name, "glXGetProcAddress")) { r_glx = p; return my_glx; }
    if (!strcmp(name, "eglGetProcAddress")) { r_egl = p; return my_egl; }
    return swap(name, p);
}
__attribute__((destructor)) static void end(void) { if (out) { fprintf(out, "E %ld\n", frame); fclose(out); out = NULL; } }
