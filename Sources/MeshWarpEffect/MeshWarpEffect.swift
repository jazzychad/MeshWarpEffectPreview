// The Swift Programming Language
// https://docs.swift.org/swift-book

import Foundation
import SwiftUI

public struct MeshPointPair: Sendable {
    let from: CGPoint
    let to: CGPoint

    public init(from: CGPoint, to: CGPoint) {
        self.from = from
        self.to = to
    }
}

public struct MeshFace: Sendable {
    var i0: UInt32
    var i1: UInt32
    var i2: UInt32
    var i3: UInt32

    public init(i0: UInt32, i1: UInt32, i2: UInt32, i3: UInt32) {
        self.i0 = i0
        self.i1 = i1
        self.i2 = i2
        self.i3 = i3
    }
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

    public init(pointPairs: [MeshPointPair], faces: [MeshFace], maxSampleOffset: CGSize) {
        self.pointPairs = pointPairs
        self.faces = faces
        self.maxSampleOffset = maxSampleOffset
    }

    public func body(content: Content) -> some View {
        // Compute shader arguments here on the main actor and capture them as
        // Sendable values (Data/Float/ShaderFunction), since the visualEffect
        // closure is @Sendable and may run off the main actor.
        let function = ShaderFunction(library: .bundle(.module), name: "meshTransformTrisQuads")
        let pointsData = self.pointsData
        let trisData = self.trisData
        let pointCount = Float(pointPairs.count * 2)
        let triCount = Float(faces.count * 2)

        return content
            .visualEffect { v, proxy in
                v.distortionEffect(
                    .init(
                        function: function,
                        arguments: [
                            .float2(.init(x: proxy.size.width, y: proxy.size.height)),
                            .data(pointsData),
                            .data(trisData),
                            .float(pointCount),
                            .float(triCount),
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
            points.append(SIMD2<Float>.init(Float(pair.from.x), Float(pair.from.y)))
            points.append(SIMD2<Float>.init(Float(pair.to.x), Float(pair.to.y)))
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

extension View {
    /// Warps the view by mapping each mesh vertex from its original (`from`)
    /// position to its warped (`to`) position. Vertex positions are in
    /// normalized [0, 1] UV space of the view. Faces are quads of vertex
    /// indices into `pointPairs`, listed in perimeter order.
    public func meshWarpEffect(
        pointPairs: [MeshPointPair],
        faces: [MeshFace],
        maxSampleOffset: CGSize
    ) -> some View {
        modifier(
            MeshWarpEffectModifier(
                pointPairs: pointPairs,
                faces: faces,
                maxSampleOffset: maxSampleOffset
            )
        )
    }
}

