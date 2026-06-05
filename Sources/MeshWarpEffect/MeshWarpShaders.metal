//
//  Shaders.metal
//  GenieEffect
//
//  Created by Chad Etzel on 1/13/26.
//

#include <metal_stdlib>
#include <SwiftUi/SwiftUI_Metal.h>
using namespace metal;

struct Face {
    uint i0;
    uint i1;
    uint i2;
    uint i3;
};

struct MeshUniforms {
    uint pointCount;
    uint faceCount;
};

float2 bilerp(
    float2 a,
    float2 b,
    float2 c,
    float2 d,
    float2 uv
) {
    float2 ab = mix(a, b, uv.x);
    float2 cd = mix(d, c, uv.x);
    return mix(ab, cd, uv.y);
}

// Check if uv is inside quad defined in source space
bool pointInQuad(float2 p, float2 a, float2 b, float2 c, float2 d) {
    float2 minP = min(min(a, b), min(c, d));
    float2 maxP = max(max(a, b), max(c, d));
    return all(p >= minP) && all(p <= maxP);
}

[[stitchable]]
float2 meshTransform(
    float2 position,
    float2 bounds,
    device const float2 *points,
    device const Face *faces,
    constant MeshUniforms &uniforms
) {
    float2 uv = position / bounds;

    for (uint i = 0; i < uniforms.faceCount; i++) {
        Face f = faces[i];

        float2 p0 = points[f.i0 * 2 + 0];
        float2 p1 = points[f.i1 * 2 + 0];
        float2 p2 = points[f.i2 * 2 + 0];
        float2 p3 = points[f.i3 * 2 + 0];

        if (!pointInQuad(uv, p0, p1, p2, p3)) {
            continue;
        }

        float2 quadMin = min(min(p0, p1), min(p2, p3));
        float2 quadMax = max(max(p0, p1), max(p2, p3));
        float2 localUV = (uv - quadMin) / (quadMax - quadMin);

        float2 d0 = points[f.i0 * 2 + 1];
        float2 d1 = points[f.i1 * 2 + 1];
        float2 d2 = points[f.i2 * 2 + 1];
        float2 d3 = points[f.i3 * 2 + 1];

        float2 warped = bilerp(d0, d1, d2, d3, localUV);
        return warped * bounds;
    }

    return position;
}

[[stitchable]]
float2 meshTransform2(
    float2 position,
    float2 bounds,
    device const void *points_data,
    int points_size_in_bytes,
    //device const Face *faces,
    device const void *faces_data,
    int faces_size_in_bytes,
//    constant MeshUniforms &uniforms
    float pointsCountF,
    float facesCountF
) {
    float2 uv = position / bounds;

    device const float2 *points = (device float2 *)points_data;
    device const Face *faces = (device Face *)faces_data;

    uint facesCount = (uint)facesCountF;

    for (uint i = 0; i < facesCount; i++) {
        Face f = faces[i];

        float2 p0 = points[f.i0 * 2 + 0];
        float2 p1 = points[f.i1 * 2 + 0];
        float2 p2 = points[f.i2 * 2 + 0];
        float2 p3 = points[f.i3 * 2 + 0];

        if (!pointInQuad(uv, p0, p1, p2, p3)) {
            continue;
        }

//        float2 quadMin = min(min(p0, p1), min(p2, p3));
//        float2 quadMax = max(max(p0, p1), max(p2, p3));
//        float2 localUV = (uv - quadMin) / (quadMax - quadMin);

        float2 quadMin = p0; //min(min(p0, p1), min(p2, p3));
        float2 quadMax = p2; //max(max(p0, p1), max(p2, p3));
        float2 localUV = (uv - quadMin) / (quadMax - quadMin);

//        float2 uAxis = p1 - p0;
//        float2 vAxis = p3 - p0;
//
//        float2 rel = uv - p0;
//
//        float u = dot(rel, uAxis) / dot(uAxis, uAxis);
//        float v = dot(rel, vAxis) / dot(vAxis, vAxis);
//
//        float2 localUV = clamp(float2(u, v), 0.0, 1.0);


        float2 d0 = points[f.i0 * 2 + 1];
        float2 d1 = points[f.i1 * 2 + 1];
        float2 d2 = points[f.i2 * 2 + 1];
        float2 d3 = points[f.i3 * 2 + 1];

        float2 warped = bilerp(d0, d1, d2, d3, localUV);
        return warped * bounds;
    }

    return position;
}


// // //

#if 1
float cross2(float2 a, float2 b) {
    return a.x * b.y - a.y * b.x;
}

bool sameSign(float a, float b) {
    return (a >= 0.0 && b >= 0.0) || (a <= 0.0 && b <= 0.0);
}

// Works for any consistently wound convex quad
bool pointInConvexQuad(
    float2 p,
    float2 a,
    float2 b,
    float2 c,
    float2 d
) {
    float s1 = cross2(b - a, p - a);
    float s2 = cross2(c - b, p - b);
    float s3 = cross2(d - c, p - c);
    float s4 = cross2(a - d, p - d);

    return sameSign(s1, s2) && sameSign(s2, s3) && sameSign(s3, s4);
}


// Simple quad containment (axis-aligned assumption)
bool pointInQuadAABB(float2 p, float2 a, float2 b, float2 c, float2 d) {
    float2 minP = min(min(a, b), min(c, d));
    float2 maxP = max(max(a, b), max(c, d));
    return all(p >= minP) && all(p <= maxP);
}


[[stitchable]]
float2 meshTransform3(
                      float2 position,
                      float2 bounds,
                      device const void *points_data,
                      int points_size_in_bytes,
                      //device const Face *faces,
                      device const void *faces_data,
                      int faces_size_in_bytes,
                  //    constant MeshUniforms &uniforms
                      float pointsCountF,
                      float facesCountF
) {
    // Destination UV
    float2 dstUV = position / bounds;

    device const float2 *points = (device float2 *)points_data;
    device const Face *faces = (device Face *)faces_data;

    uint facesCount = (uint)facesCountF;

    //for (uint i = 0; i < uniforms.faceCount; i++) {
    for (uint i = 0; i < facesCount; i++) {
        Face f = faces[i];

        // Destination quad
        float2 d0 = points[f.i0 * 2 + 1];
        float2 d1 = points[f.i1 * 2 + 1];
        float2 d2 = points[f.i2 * 2 + 1];
        float2 d3 = points[f.i3 * 2 + 1];

//        if (!pointInQuadAABB(dstUV, d0, d1, d2, d3)) {
//            continue;
//        }
        if (!pointInConvexQuad(dstUV, d0, d1, d2, d3)) {
                    continue;
                }

        // Compute (u, v) in destination quad space
        float2 uAxis = d1 - d0;
        float2 vAxis = d3 - d0;
        float2 rel = dstUV - d0;

        float u = dot(rel, uAxis) / dot(uAxis, uAxis);
        float v = dot(rel, vAxis) / dot(vAxis, vAxis);
        float2 uv = clamp(float2(u, v), 0.0, 1.0);

        // Source quad
        float2 s0 = points[f.i0 * 2 + 0];
        float2 s1 = points[f.i1 * 2 + 0];
        float2 s2 = points[f.i2 * 2 + 0];
        float2 s3 = points[f.i3 * 2 + 0];

        // Map back to source
        float2 srcUV = bilerp(s0, s1, s2, s3, uv);
        return srcUV * bounds;
    }

    // No face hit → identity
//    return position;
    return float2(0, 0);
}
#endif

// MARK: -

struct TriFace {
    uint i0;
    uint i1;
    uint i2;
};


//float cross2(float2 a, float2 b) {
//    return a.x * b.y - a.y * b.x;
//}

#if 0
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
    if (abs(denom) < 1e-8) {
        return false;
    }

    float v = (d11 * d20 - d01 * d21) / denom;
    float w = (d00 * d21 - d01 * d20) / denom;
    float u = 1.0 - v - w;

    bary = float3(u, v, w);
    return u >= 0.0 && v >= 0.0 && w >= 0.0;
}
#endif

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


[[stitchable]]
float2 meshTransformTris(
    float2 position,
    float2 bounds,
//    device const float2 *points,
//    device const TriFace *tris,
//    constant MeshUniforms &uniforms
                     device const void *points_data,
                     int points_size_in_bytes,
                     //device const Face *faces,
                     device const void *tris_data,
                     int tris_size_in_bytes,
                 //    constant MeshUniforms &uniforms
                     float pointsCountF,
                     float trisCountF
) {
    float2 dstUV = position / bounds;

    device const float2 *points = (device float2 *)points_data;
    device const TriFace *tris = (device TriFace *)tris_data;

    uint trisCount = (uint)trisCountF;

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

        // Source triangle
        float2 s0 = points[t.i0 * 2 + 0];
        float2 s1 = points[t.i1 * 2 + 0];
        float2 s2 = points[t.i2 * 2 + 0];

        float2 srcUV =
            bary.x * s0 +
            bary.y * s1 +
            bary.z * s2;

        return srcUV * bounds;
    }

    // not found in face
    return float2(0, 0);
//    return position;
}



// MARK: -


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
//    device const float2 *points,
//    device const TriFace *tris,
//    constant MeshUniforms &uniforms
                     device const void *points_data,
                     int points_size_in_bytes,
                     //device const Face *faces,
                     device const void *tris_data,
                     int tris_size_in_bytes,
                 //    constant MeshUniforms &uniforms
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

//        // Source triangle
//        float2 s0 = points[t.i0 * 2 + 0];
//        float2 s1 = points[t.i1 * 2 + 0];
//        float2 s2 = points[t.i2 * 2 + 0];
//
//        float2 srcUV =
//            bary.x * s0 +
//            bary.y * s1 +
//            bary.z * s2;
//
//        return srcUV * bounds;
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
//        tris.append(TriFace(i0: q.i0, i1: q.i1, i2: q.i2))
//        // (i0, i2, i3)
//        tris.append(TriFace(i0: q.i0, i1: q.i2, i2: q.i3))
        t1 = tris[triIdx];
        t2 = tris[triIdx + 1];
//        qd0 = points[t1.i0 * 2 + 1];
//        qd1 = points[t1.i1 * 2 + 1];
//        qd2 = points[t1.i2 * 2 + 1];
//        qd3 = points[t2.i2 * 2 + 1];
    } else {
        t1 = tris[triIdx - 1];
        t2 = tris[triIdx];
//        qd0 = points[t1.i0 * 2 + 1];
//        qd1 = points[t1.i1 * 2 + 1];
//        qd2 = points[t1.i2 * 2 + 1];
//        qd3 = points[t2.i2 * 2 + 1];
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
