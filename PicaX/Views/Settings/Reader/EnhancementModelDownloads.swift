import SwiftUI

@MainActor @ViewBuilder
func enhancementModelDownloads(_ library: EnhancementModelLibrary) -> some View {
    if let model = library.downloading {
        HStack {
            ProgressView()
            Text("正在安装 \(model.title)…")
        }
    } else if !library.remaining.isEmpty {
        Menu {
            ForEach(library.remaining, id: \.self) { model in
                let note = model == .mangaJaNai ? "，仅限非商业使用" : ""
                Button("\(model.title)（\(model.downloadSize)\(note)）") {
                    Task { await library.download(model) }
                }
            }
        } label: {
            Label("下载增强模型", systemImage: "arrow.down.circle")
        }
        if let message = library.errorMessage {
            Text(message).font(.footnote).foregroundStyle(.red)
        }
    }
}
