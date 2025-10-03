import SwiftUI

struct ResizeModifier: ViewModifier {
    var enabled: Bool
    @Binding var frame: CGRect
    var positions: [UnitPoint] = [
        .topLeading, .top, .topTrailing,
        .leading, .trailing,
        .bottomLeading, .bottom, .bottomTrailing
    ]

    func body(content: Content) -> some View {
        content
            .overlay {
                if enabled {
                    ForEach(positions, id: \.self) { point in
                        ResizeHandle(frame: $frame, point: point)
                    }
                }
            }
    }
}

struct ResizeHandle: View {
    @Binding var frame: CGRect
    @State var startPoint: CGPoint? = nil
    var point: UnitPoint
    var body: some View {
        Rectangle()
            .fill(.white)
            .stroke(Color.black)
            .frame(width: 6, height: 6)
            .position(frame[point])
            .gesture(DragGesture(minimumDistance: 0).onChanged({ value in
                guard let startPoint else {
                    startPoint = value.location
                    return
                }
                frame[point] = startPoint + value.translation
            }).onEnded { _ in
                startPoint = nil
            })
    }
}

struct NodeView: View {
    var node: Node
    var isSelected: Bool

    var body: some View {
        Rectangle()
            .fill(.background)
            .stroke(isSelected ? Color.accentColor : .primary, lineWidth: 2)
            .frame(width: node.frame.width, height: node.frame.height)
            .overlay {
//                Text(node.title)
                TextField("Title", text: .constant(node.title))
            }
    }
}

struct Edgeview: View {
    var edge: ResolvedEdge
    let minOffset: CGFloat = 50
    var body: some View {
        Path { p in
            p.move(to: edge.from)
            var cp1 = edge.from
            let diffX = max(minOffset, abs(edge.to.x - edge.from.x))
            cp1.x += diffX * 0.5
            var cp2 = edge.to
            cp2.x -= diffX * 0.5
            p.addCurve(to: edge.to, control1: cp1, control2: cp2)
        }
        .stroke(Color.accentColor, lineWidth: 2)
    }
}

extension Set {
    subscript(contains el: Element) -> Bool {
        get { contains(el) }
        set {
            if newValue { insert(el) } else { remove(el) }
        }
    }
}

extension Graph {
    func translated(translation: CGSize, selection: Set<Node.ID>) -> Self {
        var copy = self
        for node in selection {
            let ix = nodes.firstIndex { $0.id == node }!
            copy.nodes[ix].frame.origin += translation
        }
        return copy
    }
}

struct GraphView: View {
    @Binding var graph: Graph
    @State private var selection: Set<Node.ID> = []
    @State private var modifiers: EventModifiers = []
    @State private var dragTranslation: CGSize = .zero

    var isDragging: Bool { dragTranslation != .zero }

    var body: some View {
        let tempGraph = graph.translated(translation: dragTranslation, selection: selection)
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    selection = []
                }
            ForEach(tempGraph.edges) { edge in
                let resolved = tempGraph.resolve(edge)
                Edgeview(edge: resolved)
            }
            ForEach(tempGraph.nodes) { node in
                let nodeBinding = isDragging ? .constant(node) : $graph[node: node.id]
                NodeView(node: node, isSelected: selection[contains: node.id])
                    .offset(x: node.frame.minX, y: node.frame.minY)
                    .gesture(DragGesture().onChanged({ value in
                        if !selection.contains(node.id) {
                            selection = [node.id]
                        }
                        dragTranslation = value.translation
                    }).onEnded({ _ in
                        graph = tempGraph
                        dragTranslation = .zero
                    }))
                    .modifier(ResizeModifier(enabled: selection[contains: node.id], frame: nodeBinding.frame))
                    .onTapGesture {
                        if !modifiers.contains(.shift) {
                            selection.removeAll()
                        }
                        selection[contains: node.id].toggle()
                    }
            }
        }
        .onModifierKeysChanged { old, new in
            modifiers = new
        }
        .onKeyPress { press in
            if press.key == .tab {

                guard let nodeID = graph.node(after: selection) else { return .ignored}
                selection = [nodeID]
                return .handled
            }
            return .ignored
        }
    }
}

var exampleGraph: Graph {
    var result = Graph(nodes: [
        .init(title: "My First Node", frame: .init(origin: .zero, size: .init(width: 100, height: 40))),
        .init(title: "Another Node", frame: .init(origin: .init(x: 100, y: 80), size: .init(width: 120, height: 80))),
        .init(title: "Third Node", frame: .init(origin: .init(x: 100, y: 160), size: .init(width: 120, height: 80))),
    ], edges: [])
    result.edges.append(contentsOf: [
        .init(
            source: result.nodes[0].id,
            destination: result.nodes[1].id
        ),
        .init(
            source: result.nodes[0].id,
            destination: result.nodes[2].id
        ),
    ])
    return result
}

struct ContentView: View {
    @State var graph = exampleGraph
    var body: some View {
        GraphView(graph: $graph)
            .padding()
    }
}

#Preview {
    ContentView()
}
