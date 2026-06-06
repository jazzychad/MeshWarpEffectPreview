//
//  Shaders.metal
//  MeshWarpEffect
//
//  Created by Chad Etzel on 1/13/26.
//

#include <metal_stdlib>
#include <SwiftUi/SwiftUI_Metal.h>
using namespace metal;


struct TriFace {
    uint i0;
    uint i1;
    uint i2;
};

bool pointInTriangle(
    float2 p,
    float2 a,
    float2 b,
    float2 c,
    thread float3 &bary
) {
    float2 v0 = b - a;
    float2 v1 = c - a;
    float2 v2 = p - a;

    float d00 = dot(v0, v0);
    float d01 = dot(v0, v1);
    float d11 = dot(v1, v1);
    float d20 = dot(v2, v0);
    float d21 = dot(v2, v1);

    float denom = d00 * d11 - d01 * d01;
    if (abs(denom) < 1e-6) {
        return false;
    }

    float v = (d11 * d20 - d01 * d21) / denom;
    float w = (d00 * d21 - d01 * d20) / denom;
    float u = 1.0 - v - w;

    bary = float3(u, v, w);

    const float EPS = -1e-5;
    return u >= EPS && v >= EPS && w >= EPS;
}

inline bool invertBilinear(
    float2 p,
    float2 a,
    float2 b,
    float2 c,
    float2 d,
    thread float2 &uv
) {
    // Coefficients
    float2 A = a - b - d + c;
    float2 B = b - a;
    float2 C = d - a;
    float2 D = a - p;

    // Quadratic coefficients for v
    float a2 = A.x * C.y - A.y * C.x;
    float b2 = A.x * D.y - A.y * D.x + B.x * C.y - B.y * C.x;
    float c2 = B.x * D.y - B.y * D.x;

    constexpr float eps = 1e-6;

    float v;

    if (abs(a2) < eps) {
        // Linear case
        if (abs(b2) < eps) {
            return false;
        }
        v = -c2 / b2;
    } else {
        float disc = b2 * b2 - 4.0 * a2 * c2;
        if (disc < 0.0) {
            return false;
        }

        float sqrtDisc = sqrt(disc);
        float v1 = (-b2 + sqrtDisc) / (2.0 * a2);
        float v2 = (-b2 - sqrtDisc) / (2.0 * a2);

        // Prefer solution in [0,1]
        if (v1 >= 0.0 && v1 <= 1.0) {
            v = v1;
        } else {
            v = v2;
        }
    }

    // Solve for u
    float denomX = A.x * v + B.x;
    float denomY = A.y * v + B.y;

    float u;
    if (abs(denomX) > abs(denomY)) {
        u = (-C.x * v - D.x) / denomX;
    } else {
        u = (-C.y * v - D.y) / denomY;
    }

    uv = float2(u, v);
    return true;
}
//
//
inline float2 bilinearMap(
    float2 uv,
    float2 a,
    float2 b,
    float2 c,
    float2 d
) {
    float u = uv.x;
    float v = uv.y;

    float w0 = (1.0 - u) * (1.0 - v);
    float w1 = u * (1.0 - v);
    float w2 = u * v;
    float w3 = (1.0 - u) * v;

    return
          w0 * a
        + w1 * b
        + w2 * c
        + w3 * d;
}
//
//
inline bool mapPointBetweenQuadsBilinear(
    float2 p,
    float2 a, float2 b, float2 c, float2 d,
    float2 w, float2 x, float2 y, float2 z,
    thread float2 &outPoint
) {
    float2 uv;
    if (!invertBilinear(p, a, b, c, d, uv)) {
        return false;
    }

    outPoint = bilinearMap(uv, w, x, y, z);
    return true;
}

[[stitchable]]
float2 meshTransformTrisQuads(
                              float2 position,
                              float2 bounds,
                              device const void *points_data,
                              int points_size_in_bytes,
                              device const void *tris_data,
                              int tris_size_in_bytes,
                              float pointsCountF,
                              float trisCountF
) {
    float2 dstUV = position / bounds;

    device const float2 *points = (device float2 *)points_data;
    device const TriFace *tris = (device TriFace *)tris_data;

    uint trisCount = (uint)trisCountF;

    int triIdx = -1;

    for (uint i = 0; i < trisCount; i++) {
        TriFace t = tris[i];

        // Destination triangle
        float2 d0 = points[t.i0 * 2 + 1];
        float2 d1 = points[t.i1 * 2 + 1];
        float2 d2 = points[t.i2 * 2 + 1];

        float3 bary;
        if (!pointInTriangle(dstUV, d0, d1, d2, bary)) {
            continue;
        }

        triIdx = (int)i;
    }

    if (triIdx == -1) {
        // not found
        return float2(0, 0);
    }

    float2 qd0, qd1, qd2, qd3;
    float2 qs0, qs1, qs2, qs3;
    TriFace t1;
    TriFace t2;
    if (!(triIdx % 2)) {
        t1 = tris[triIdx];
        t2 = tris[triIdx + 1];
    } else {
        t1 = tris[triIdx - 1];
        t2 = tris[triIdx];
    }
    qd0 = points[t1.i0 * 2 + 1];
    qd1 = points[t1.i1 * 2 + 1];
    qd2 = points[t1.i2 * 2 + 1];
    qd3 = points[t2.i2 * 2 + 1];

    qs0 = points[t1.i0 * 2 + 0];
    qs1 = points[t1.i1 * 2 + 0];
    qs2 = points[t1.i2 * 2 + 0];
    qs3 = points[t2.i2 * 2 + 0];

    float2 sourceUV;
    bool ok = mapPointBetweenQuadsBilinear(dstUV, qd0, qd1, qd2, qd3, qs0, qs1, qs2, qs3, sourceUV);

    if (ok) {
        return sourceUV * bounds;
    }

    // fallback
    return float2(0, 0);

}
