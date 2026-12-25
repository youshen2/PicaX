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
                let size = model.usesRealCUGAN ? "2.6 MB" : "2.2 MB"
                Button("\(model.title)（\(size)）") {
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
