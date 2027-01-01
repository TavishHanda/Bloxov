// Small ray tracer for baking: share of open directions over a point's hemisphere.
// cc -O3 -march=native -fopenmp -shared -fPIC tracer.c -o tracer.so -lm   (paintkit.py does this itself)
#include <stdlib.h>
#include <math.h>
#include <string.h>
typedef struct { float lo[3], hi[3]; int left, right, first, count; } Node;
typedef struct { Node *n; int nn; int *idx; float *t; int nt; } BVH;
static BVH B;
static float cen(int i, int a) { return (B.t[i*9+a] + B.t[i*9+3+a] + B.t[i*9+6+a]) / 3; }
static int build(int first, int count) {
    int me = B.nn++; Node *n = &B.n[me];
    for (int a = 0; a < 3; a++) { n->lo[a] = 1e30f; n->hi[a] = -1e30f; }
    for (int i = first; i < first + count; i++) for (int v = 0; v < 3; v++) for (int a = 0; a < 3; a++) {
        float x = B.t[B.idx[i]*9+v*3+a];
        if (x < n->lo[a]) n->lo[a] = x;
        if (x > n->hi[a]) n->hi[a] = x;
    }
    n->first = first; n->count = count; n->left = n->right = -1;
    if (count <= 4) return me;
    int ax = 0; float best = -1;
    for (int a = 0; a < 3; a++) if (n->hi[a] - n->lo[a] > best) { best = n->hi[a] - n->lo[a]; ax = a; }
    float mid = (n->lo[ax] + n->hi[ax]) / 2; int m = first;
    for (int i = first; i < first + count; i++) if (cen(B.idx[i], ax) < mid) { int s = B.idx[i]; B.idx[i] = B.idx[m]; B.idx[m++] = s; }
    if (m == first || m == first + count) m = first + count / 2;
    int l = build(first, m - first), r = build(m, first + count - m);
    B.n[me].left = l; B.n[me].right = r; return me;
}
void scene(const float *tris, int nt) {
    free(B.n); free(B.idx); free(B.t);
    B.t = malloc(sizeof(float) * 9 * (nt + 1)); memcpy(B.t, tris, sizeof(float) * 9 * nt);
    B.idx = malloc(sizeof(int) * (nt + 1)); for (int i = 0; i < nt; i++) B.idx[i] = i;
    B.n = malloc(sizeof(Node) * (2 * nt + 2)); B.nn = 0; B.nt = nt; if (nt) build(0, nt);
}
static float hit_id(const float *o, const float *d, float far, int *id);
static float hit(const float *o, const float *d, float far) { int id; return hit_id(o, d, far, &id); }
static float hit_id(const float *o, const float *d, float far, int *id) {
    *id = -1;
    if (!B.nt) return far;
    int st[128], sp = 0; st[sp++] = 0; float inv[3];
    for (int a = 0; a < 3; a++) inv[a] = 1.0f / (fabsf(d[a]) < 1e-9f ? 1e-9f : d[a]);
    while (sp) {
        Node *n = &B.n[st[--sp]]; float t0 = 0, t1 = far;
        for (int a = 0; a < 3; a++) {
            float x = (n->lo[a] - o[a]) * inv[a], y = (n->hi[a] - o[a]) * inv[a];
            if (x > y) { float s = x; x = y; y = s; }
            if (x > t0) t0 = x;
            if (y < t1) t1 = y;
        }
        if (t0 > t1 + 1e-6f) continue;
        if (n->left >= 0) { st[sp++] = n->left; st[sp++] = n->right; continue; }
        for (int i = n->first; i < n->first + n->count; i++) {
            float *p = &B.t[B.idx[i]*9], e1[3], e2[3], q[3], s[3], r[3];
            for (int a = 0; a < 3; a++) { e1[a] = p[3+a] - p[a]; e2[a] = p[6+a] - p[a]; s[a] = o[a] - p[a]; }
            q[0] = d[1]*e2[2] - d[2]*e2[1]; q[1] = d[2]*e2[0] - d[0]*e2[2]; q[2] = d[0]*e2[1] - d[1]*e2[0];
            float det = e1[0]*q[0] + e1[1]*q[1] + e1[2]*q[2]; if (fabsf(det) < 1e-12f) continue;
            float f = 1 / det, u = f * (s[0]*q[0] + s[1]*q[1] + s[2]*q[2]); if (u < 0 || u > 1) continue;
            r[0] = s[1]*e1[2] - s[2]*e1[1]; r[1] = s[2]*e1[0] - s[0]*e1[2]; r[2] = s[0]*e1[1] - s[1]*e1[0];
            float v = f * (d[0]*r[0] + d[1]*r[1] + d[2]*r[2]); if (v < 0 || u + v > 1) continue;
            float t = f * (e2[0]*r[0] + e2[1]*r[1] + e2[2]*r[2]); if (t > 1e-5f && t < far) { far = t; *id = B.idx[i]; }
        }
    }
    return far;
}
// open share per point: a hit at distance t counts as (t / reach) open
void openness(const float *p, const float *n, int np, int rays, float reach, float lift, float *out) {
    #pragma omp parallel for schedule(dynamic, 64)
    for (int k = 0; k < np; k++) {
        const float *N = n + k*3; float T[3], U[3], W[3];
        if (fabsf(N[0]) < 0.9f) { T[0] = 1; T[1] = 0; T[2] = 0; } else { T[0] = 0; T[1] = 0; T[2] = 1; }
        U[0] = N[1]*T[2]-N[2]*T[1]; U[1] = N[2]*T[0]-N[0]*T[2]; U[2] = N[0]*T[1]-N[1]*T[0];
        float L = sqrtf(U[0]*U[0]+U[1]*U[1]+U[2]*U[2]); for (int a = 0; a < 3; a++) U[a] /= L;
        W[0] = U[1]*N[2]-U[2]*N[1]; W[1] = U[2]*N[0]-U[0]*N[2]; W[2] = U[0]*N[1]-U[1]*N[0];
        float o[3], sum = 0; for (int a = 0; a < 3; a++) o[a] = p[k*3+a] + N[a]*lift;
        for (int i = 0; i < rays; i++) {
            float r = sqrtf((i + 0.5f) / rays), an = i * 2.39996323f, y = sqrtf(1 - r*r), x = r*cosf(an), z = r*sinf(an), d[3];
            for (int a = 0; a < 3; a++) d[a] = U[a]*x + N[a]*y + W[a]*z;
            sum += hit(o, d, reach) / reach;
        }
        out[k] = sum / rays;
    }
}

void cast(const float *o, const float *d, int n, float *t, int *id) {
    #pragma omp parallel for schedule(dynamic, 256)
    for (int k = 0; k < n; k++) t[k] = hit_id(o + k*3, d + k*3, 1e30f, id + k);
}
