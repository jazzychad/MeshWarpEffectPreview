import SwiftUI
import MeshWarpEffect

public struct MeshWarpDemoView: View {
    private static let side: CGFloat = 320
    private static let gridDivisions = 2 // 2x2 quads, 3x3 vertices

    /// The undeformed grid of mesh vertices in normalized [0, 1] UV space,
    /// row-major.
    static let originalPoints: [CGPoint] = {
        var points: [CGPoint] = []
        for row in 0...gridDivisions {
            for col in 0...gridDivisions {
                points.append(CGPoint(
                    x: CGFloat(col) / CGFloat(gridDivisions),
                    y: CGFloat(row) / CGFloat(gridDivisions)
                ))
            }
        }
        return points
    }()

    /// One quad per grid cell, corners in perimeter order
    /// (top-left, top-right, bottom-right, bottom-left).
    private static let faces: [MeshFace] = {
        var faces: [MeshFace] = []
        let stride = UInt32(gridDivisions + 1)
        for row in 0..<gridDivisions {
            for col in 0..<gridDivisions {
                let topLeft = UInt32(row) * stride + UInt32(col)
                let bottomLeft = topLeft + stride
                faces.append(MeshFace(
                    i0: topLeft,
                    i1: topLeft + 1,
                    i2: bottomLeft + 1,
                    i3: bottomLeft
                ))
            }
        }
        return faces
    }()

    @State private var warpedPoints: [CGPoint]

    public init() {
        self.init(initialWarpedPoints: Self.originalPoints)
    }

    init(initialWarpedPoints: [CGPoint]) {
        _warpedPoints = State(initialValue: initialWarpedPoints)
    }

    public var body: some View {
        VStack(spacing: 24) {
            Text("Drag the control points to warp the mesh")
                .font(.headline)

            checkerboard
                .frame(width: Self.side, height: Self.side)
                // A transparent corner pixel keeps regions outside the warped
                // mesh transparent (the shader samples (0, 0) there).
//                .clipShape(RoundedRectangle(cornerRadius: 24))
                .padding(1)
                .meshWarpEffect(
                    pointPairs: zip(Self.originalPoints, warpedPoints)
                        .map { MeshPointPair(from: $0, to: $1) },
                    faces: Self.faces,
                    maxSampleOffset: CGSize(width: Self.side, height: Self.side)
                )
                .overlay { controlPoints }
                .coordinateSpace(.named("mesh"))

            Button("Reset") {
                warpedPoints = Self.originalPoints
            }
        }
        .padding(48)
    }

    private var checkerboard: some View {
        Canvas { context, size in
            let cells = 8
            let cell = size.width / CGFloat(cells)
            for row in 0..<cells {
                for col in 0..<cells {
                    let rect = CGRect(
                        x: CGFloat(col) * cell,
                        y: CGFloat(row) * cell,
                        width: cell,
                        height: cell
                    )
                    let isEven = (row + col).isMultiple(of: 2)
                    context.fill(Path(rect), with: .color(isEven ? .indigo : .orange))
                }
            }
        }
    }

    private var controlPoints: some View {
        ZStack {
            ForEach(warpedPoints.indices, id: \.self) { index in
                Circle()
                    .strokeBorder(.blue, lineWidth: 2)
                    .background(Circle().fill(.white))
                    .frame(width: 20, height: 20)
                    .position(
                        x: warpedPoints[index].x * Self.side,
                        y: warpedPoints[index].y * Self.side
                    )
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("mesh"))
                            .onChanged { value in
                                warpedPoints[index] = CGPoint(
                                    x: value.location.x / Self.side,
                                    y: value.location.y / Self.side
                                )
                            }
                    )
            }
        }
    }
}

#Preview("Identity") {
    MeshWarpDemoView()
}

#Preview("Warped") {
    var points = MeshWarpDemoView.originalPoints
    points[4] = CGPoint(x: 0.7, y: 0.65) // pull the center vertex
    return MeshWarpDemoView(initialWarpedPoints: points)
}
