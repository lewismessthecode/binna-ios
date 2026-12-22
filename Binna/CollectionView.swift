import SwiftUI

struct CollectionView: View {
  @Binding var face: Face
  let metric: Bool
  @Environment(\.dismiss) var dismiss
  var body: some View {
    NavigationStack {
      ScrollViewReader { reader in
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 18) {
          ForEach(Face.allCases, id: \.self) { item in
            Button {
              face = item
              dismiss()
            } label: {
              VStack(alignment: .leading, spacing: 12) {
                Panel(face: item, sample: Sample(mph: 66, gear: "D", power: 46), metric: metric, distance: 0.3).foregroundStyle(
                  .white
                ).background(.black).scaleEffect(0.33).frame(width: 297, height: 132).clipShape(
                  RoundedRectangle(cornerRadius: 16)
                ).overlay(
                  RoundedRectangle(cornerRadius: 16).stroke(
                    item == face ? item.accent : .white.opacity(0.15), lineWidth: 1.5))
                HStack {
                  Text(item.name).font(.headline)
                  Spacer()
                  if face == item {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(item.accent)
                  }
                }.padding(.horizontal, 6)
              }.frame(width: 297)
            }.buttonStyle(.plain).accessibilityLabel(item.name).id(item.rawValue)
          }
        }.scrollTargetLayout().padding(.horizontal, 22)
      }.scrollTargetBehavior(.viewAligned).onAppear { reader.scrollTo(face.rawValue, anchor: .center) }
      }.navigationTitle("Choose a dashboard")
        .navigationBarTitleDisplayMode(.inline).toolbar { Button("Close") { dismiss() } }
    }
  }
}
