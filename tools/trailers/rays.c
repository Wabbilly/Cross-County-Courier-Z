// Rays through a heap of triangles, for rig.py: how much light a corner gets, which triangles nobody can ever see, and where one could look into a model from behind.
//   gcc -O3 -march=native -ffast-math -shared -fPIC rays.c -o rays.so -lm
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef float f;
typedef struct { f lo[3], hi[3]; int a, n, l, r; } Node;
static const f *T; static int *ix; static f *mid; static Node *N; static int nn;
static int cmpax; static int cmp(const void *p, const void *q) { f a = mid[*(int*)p * 3 + cmpax], b = mid[*(int*)q * 3 + cmpax]; return a < b ? -1 : a > b; }
static int grow(int a, int n) {
    int me = nn++; Node *q = N + me; f clo[3], chi[3]; for (int k = 0; k < 3; k++) { q->lo[k] = clo[k] = 1e9f; q->hi[k] = chi[k] = -1e9f; }
    for (int i = a; i < a + n; i++) for (int c = 0; c < 3; c++) for (int k = 0; k < 3; k++) { f v = T[ix[i] * 9 + c * 3 + k]; if (v < q->lo[k]) q->lo[k] = v; if (v > q->hi[k]) q->hi[k] = v; }
    for (int i = a; i < a + n; i++) for (int k = 0; k < 3; k++) { f v = mid[ix[i] * 3 + k]; if (v < clo[k]) clo[k] = v; if (v > chi[k]) chi[k] = v; }
    q->a = a; q->n = n; q->l = q->r = -1; if (n <= 4) return me;
    int ax = 0; for (int k = 1; k < 3; k++) if (chi[k] - clo[k] > chi[ax] - clo[ax]) ax = k; if (chi[ax] - clo[ax] < 1e-7f) return me;
    cmpax = ax; qsort(ix + a, n, sizeof(int), cmp); int h = n / 2, l = grow(a, h), r = grow(a + h, n - h); N[me].l = l; N[me].r = r; return me;
}
void heap(int nt, const f *t) {
    free(ix); free(mid); free(N); f *copy = malloc(nt * 9 * sizeof(f)); memcpy(copy, t, nt * 9 * sizeof(f)); static f *old; free(old); old = copy; T = copy; ix = malloc(nt * sizeof(int)); mid = malloc(nt * 3 * sizeof(f)); N = malloc((nt * 2 + 2) * sizeof(Node)); nn = 0;
    for (int i = 0; i < nt; i++) { ix[i] = i; for (int k = 0; k < 3; k++) mid[i * 3 + k] = (t[i * 9 + k] + t[i * 9 + 3 + k] + t[i * 9 + 6 + k]) / 3; } if (nt) grow(0, nt);
}
static f shoot(const f *o, const f *d, f far_, int any, int *hit) {      // the nearest triangle, how far off (any = 1: whichever; 2: of two that lie on each other, the one that faces the ray)
    f inv[3]; for (int k = 0; k < 3; k++) inv[k] = 1 / (fabsf(d[k]) < 1e-9f ? 1e-9f : d[k]); int st[64], s = 0; st[s++] = 0; f best = far_; *hit = -1;
    while (s) { Node *q = N + st[--s]; f a = 0, b = best; for (int k = 0; k < 3; k++) { f x = (q->lo[k] - o[k]) * inv[k], y = (q->hi[k] - o[k]) * inv[k]; if (x > y) { f z = x; x = y; y = z; } if (x > a) a = x; if (y < b) b = y; } if (a > b * 1.00001f + 1e-6f) continue;
        if (q->l >= 0) { st[s++] = q->l; st[s++] = q->r; continue; }
        for (int i = q->a; i < q->a + q->n; i++) { const f *t = T + ix[i] * 9; f e1x = t[3]-t[0], e1y = t[4]-t[1], e1z = t[5]-t[2], e2x = t[6]-t[0], e2y = t[7]-t[1], e2z = t[8]-t[2];
            f hx = d[1]*e2z - d[2]*e2y, hy = d[2]*e2x - d[0]*e2z, hz = d[0]*e2y - d[1]*e2x, det = e1x*hx + e1y*hy + e1z*hz; if (fabsf(det) < 1e-12f) continue; f iv = 1 / det, sx = o[0]-t[0], sy = o[1]-t[1], sz = o[2]-t[2], u = iv * (sx*hx + sy*hy + sz*hz); if (u < 0 || u > 1) continue;
            f gx = sy*e1z - sz*e1y, gy = sz*e1x - sx*e1z, gz = sx*e1y - sy*e1x, w = iv * (d[0]*gx + d[1]*gy + d[2]*gz); if (w < 0 || u + w > 1) continue; f h = iv * (e2x*gx + e2y*gy + e2z*gz); if (det < 0 && any == 2) h += .002f; if (h > 1e-4f && h < best) { best = h; *hit = ix[i]; if (any == 1) return best; } } }
    return best;
}
static void around(const f *n, f e, f a, f *d) {      // a direction in the half ball over n, more of them straight up
    f ax = fabsf(n[0]) > .7f ? 0 : 1, ay = 1 - ax, ux = ay * n[2], uy = -ax * n[2], uz = ax * n[1] - ay * n[0], l = 1 / sqrtf(ux*ux + uy*uy + uz*uz + 1e-12f); ux *= l; uy *= l; uz *= l; f wx = n[1]*uz - n[2]*uy, wy = n[2]*ux - n[0]*uz, wz = n[0]*uy - n[1]*ux;
    f s = sqrtf(e), cz = sqrtf(1 - e), cx = cosf(a) * s, cy = sinf(a) * s; d[0] = ux*cx + wx*cy + n[0]*cz; d[1] = uy*cx + wy*cy + n[1]*cz; d[2] = uz*cx + wz*cy + n[2]*cz;
}
void light(int np, const f *p, const f *n, int rays, f far_, int ground, f *out) {      // 1 = open sky all round, 0 = shut in
    for (int i = 0; i < np; i++) { const f *m = n + i * 3; f o[3], got = 0; for (int k = 0; k < 3; k++) o[k] = p[i * 3 + k] + m[k] * .004f;
        for (int r = 0; r < rays; r++) { f d[3]; around(m, (r + .5f) / rays, r * 2.39996f + i * .7f, d); int hit; f h = shoot(o, d, far_, 0, &hit), see = hit < 0 ? 1 : .55f * h / far_; if (ground && d[1] < -.02f) { f g = -o[1] / d[1]; if (g > 0 && g < far_ && (hit < 0 || g < h)) see = .3f + .7f * g / far_; } got += see; }
        out[i] = got / rays; }
}
void seen(int np, const f *p, const f *n, int rays, f *out) {      // the share of directions in which it gets out into the open, where a camera may be: not from deep below
    for (int i = 0; i < np; i++) { const f *m = n + i * 3; f o[3], got = 0; for (int k = 0; k < 3; k++) o[k] = p[i * 3 + k] + m[k] * .002f;
        for (int r = 0; r < rays; r++) { f y = -.26f + 1.26f * (r + .5f) / rays, a = r * 2.39996f + i * .7f, q = sqrtf(1 - y * y); f d[3] = {cosf(a) * q, y, sinf(a) * q}; if (d[0] * m[0] + d[1] * m[1] + d[2] * m[2] < .004f) continue; int hit; shoot(o, d, 60, 1, &hit); if (hit < 0) { got += 1; break; } } out[i] = got; }
}
void look(int nr, const f *o, const f *d, int *hit, f *back, f *dist) {      // the first triangle on each ray; back > 0: it is seen from behind
    for (int i = 0; i < nr; i++) { dist[i] = shoot(o + i * 3, d + i * 3, 1e3f, 2, hit + i); back[i] = 0; if (hit[i] >= 0) { const f *t = T + hit[i] * 9; f a[3], b[3]; for (int k = 0; k < 3; k++) { a[k] = t[3+k] - t[k]; b[k] = t[6+k] - t[k]; } f nx = a[1]*b[2]-a[2]*b[1], ny = a[2]*b[0]-a[0]*b[2], nz = a[0]*b[1]-a[1]*b[0]; back[i] = nx * d[i*3] + ny * d[i*3+1] + nz * d[i*3+2]; } }
}
