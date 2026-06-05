// The Swift Programming Language
// https://docs.swift.org/swift-book

import Foundation
import SwiftUI

public struct MeshPointPair {
    let a: CGPoint
    let b: CGPoint
}

public struct MeshFace {
    var i0: UInt32
    var i1: UInt32
    var i2: UInt32
    var i3: UInt32
}

private struct TriFace {
    var i0: UInt32
    var i1: UInt32
    var i2: UInt32
}

public struct MeshWarpEffectModifier: ViewModifier {

    let pointPairs: [MeshPointPair]
    let faces: [MeshFace]
    let maxSampleOffset: CGSize


    public func body(content: Content) -> some View {
        content
            .visualEffect { v, proxy in
                v.distortionEffect(
                    .init(
                        function: .init(library: .default, name: "meshTransformTrisQuads"),
                        arguments: [
                            .float2(.init(x: proxy.size.width, y: proxy.size.height)),
                            .data(pointsData),
                            .data(trisData),
                            .float(Float(pointPairs.count * 2)),
                            .float(Float(tris.count)),
                        ]
                    ),
                    maxSampleOffset: maxSampleOffset
                )
            }
    }

    private var tris: [TriFace] {
        var tris: [TriFace] = []
        tris.reserveCapacity(self.faces.count * 2)

        for q in self.faces {
            // (i0, i1, i2)
            tris.append(TriFace(i0: q.i0, i1: q.i1, i2: q.i2))
            // (i0, i2, i3)
            tris.append(TriFace(i0: q.i0, i1: q.i2, i2: q.i3))
        }

        return tris
    }

    var pointsData: Data {
        var points: [SIMD2<Float>] = []
        for pair in pointPairs {
            points.append(SIMD2<Float>.init(Float(pair.a.x), Float(pair.a.y)))
            points.append(SIMD2<Float>.init(Float(pair.b.x), Float(pair.b.y)))
        }

        let d: Data = points.withUnsafeBufferPointer { unsafePtr in
            return Data(buffer: unsafePtr)
        }
        return d
    }

    var trisData: Data {

        let d: Data = tris.withUnsafeBufferPointer { unsafePtr in
            return Data(buffer: unsafePtr)
        }
        return d
    }
}

