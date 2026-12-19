// Soft shadow in corners: for every corner of a model, how much of the sky it sees. gcc -O3 -march=native -ffast-math -shared -fPIC ao.c -o ao.so -lm
#include <math.h>
#include <stdlib.h>
typedef float f;
void ao(int nv, const f *p, const f *n, int nt, const f *t, const f *op, int rays, f far_, int ground, f *out) {
    // triangles: precompute edges and bounding spheres
    f *c = malloc(nt * 4 * sizeof(f));
    for (int i = 0; i < nt; i++) { const f *q = t + i * 9; f x = (q[0] + q[3] + q[6]) / 3, y = (q[1] + q[4] + q[7]) / 3, z = (q[2] + q[5] + q[8]) / 3, r = 0;
        for (int k = 0; k < 3; k++) { f a = q[k*3] - x, b = q[k*3+1] - y, d = q[k*3+2] - z; f s = a*a + b*b + d*d; if (s > r) r = s; } c[i*4] = x; c[i*4+1] = y; c[i*4+2] = z; c[i*4+3] = sqrtf(r); }
    int *near_ = malloc(nt * sizeof(int));
    for (int v = 0; v < nv; v++) {
        f nx = n[v*3], ny = n[v*3+1], nz = n[v*3+2], ox = p[v*3] + nx * .012f, oy = p[v*3+1] + ny * .012f, oz = p[v*3+2] + nz * .012f;
        int m = 0;
        for (int i = 0; i < nt; i++) { f a = c[i*4] - ox, b = c[i*4+1] - oy, d = c[i*4+2] - oz, r = far_ + c[i*4+3]; if (a*a + b*b + d*d < r*r && a*nx + b*ny + d*nz > -c[i*4+3]) near_[m++] = i; }
        f ax = fabsf(nx) > .7f ? 0 : 1, ay = fabsf(nx) > .7f ? 1 : 0; f ux = ay * nz, uy = -ax * nz, uz = ax * ny - ay * nx, l = 1 / sqrtf(ux*ux + uy*uy + uz*uz + 1e-9f); ux *= l; uy *= l; uz *= l;
        f wx = ny * uz - nz * uy, wy = nz * ux - nx * uz, wz = nx * uy - ny * ux, got = 0;
        for (int r = 0; r < rays; r++) {
            f e = (r + .5f) / rays, a = r * 2.39996f + v * .7f, s = sqrtf(e), cz = sqrtf(1 - e), cx = cosf(a) * s, cy = sinf(a) * s;
            f dx = ux * cx + wx * cy + nx * cz, dy = uy * cx + wy * cy + ny * cz, dz = uz * cx + wz * cy + nz * cz, see = 1;
            if (ground && dy < -.02f && -oy / dy < far_ && oy > 0) { f q = -oy / dy / far_; see *= .35f + .65f * q; }
            for (int k = 0; k < m && see > .05f; k++) { const f *q = t + near_[k] * 9; f e1x = q[3]-q[0], e1y = q[4]-q[1], e1z = q[5]-q[2], e2x = q[6]-q[0], e2y = q[7]-q[1], e2z = q[8]-q[2];
                f hx = dy*e2z - dz*e2y, hy = dz*e2x - dx*e2z, hz = dx*e2y - dy*e2x, det = e1x*hx + e1y*hy + e1z*hz; if (fabsf(det) < 1e-9f) continue; f inv = 1 / det, sx = ox-q[0], sy = oy-q[1], sz = oz-q[2], u = inv * (sx*hx + sy*hy + sz*hz); if (u < 0 || u > 1) continue;
                f gx = sy*e1z - sz*e1y, gy = sz*e1x - sx*e1z, gz = sx*e1y - sy*e1x, w = inv * (dx*gx + dy*gy + dz*gz); if (w < 0 || u + w > 1) continue; f h = inv * (e2x*gx + e2y*gy + e2z*gz); if (h > .004f && h < far_) see *= 1 - op[near_[k]] * (1 - .6f * h / far_); }
            got += see;
        }
        out[v] = got / rays;
    }
    free(c); free(near_);
}
