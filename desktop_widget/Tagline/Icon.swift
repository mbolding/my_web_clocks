// The Tagline app icon: a desk of Acme's pale yellow windows under their pale blue tags,
// in two columns, with a word in one of them swept red to run.

import SwiftUI

struct IconFace: View {
    private let paper = Color(red: 1, green: 1, blue: 0.918), tag = Color(red: 0.82, green: 0.97, blue: 0.98)
    private let box = Color(red: 0.53, green: 0.53, blue: 0.8), bar = Color(red: 0.6, green: 0.6, blue: 0.3)
    private let ink = Color(white: 0.2)

    var body: some View {
        VStack(spacing: 12) {
            // The desk's own tag, which also keeps the first box clear of the round corner.
            tag.frame(height: 92)
                .overlay(alignment: .leading) { Capsule().fill(ink).frame(width: 330, height: 20).padding(.leading, 84) }
            HStack(spacing: 12) {
                VStack(spacing: 12) {
                    pane(lines: [0.8, 0.55, 0.9, 0.4, 0.7], run: 3, dirty: true)
                    pane(lines: [0.6, 0.85], run: nil, dirty: false).frame(height: 220)
                }
                VStack(spacing: 12) {
                    pane(lines: [0.7, 0.45], run: nil, dirty: false).frame(height: 250)
                    pane(lines: [0.5, 0.8, 0.65, 0.3], run: nil, dirty: false)
                }
                .frame(width: 330)
            }
        }
        .frame(width: 824, height: 824)
        .background(ink)
    }

    private func pane(lines: [CGFloat], run: Int?, dirty: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Rectangle().fill(dirty ? Color(red: 0, green: 0, blue: 0.6) : tag)
                    .padding(10)
                    .background(box)
                    .frame(width: 62)
                Capsule().fill(ink).frame(width: 150, height: 20).padding(.leading, 22)
                Spacer()
            }
            .frame(height: 74)
            .background(tag)

            GeometryReader { space in
                HStack(spacing: 0) {
                    Rectangle().fill(bar).frame(width: 40)
                        .overlay(alignment: .top) { Rectangle().fill(paper).frame(height: space.size.height * 0.45).padding(.trailing, 5) }
                    VStack(alignment: .leading, spacing: 30) {
                        ForEach(lines.indices, id: \.self) { index in
                            if index == run {
                                RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.72, green: 0, blue: 0))
                                    .frame(width: 210, height: 48)
                                    .overlay { Capsule().fill(.white).frame(width: 160, height: 18) }
                                    .padding(.vertical, -14)
                            } else {
                                Capsule().fill(ink.opacity(0.75)).frame(width: (space.size.width - 90) * lines[index], height: 18)
                            }
                        }
                    }
                    .padding(.leading, 24)
                    .padding(.top, 34)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .background(paper)
            .clipped()
        }
    }
}
