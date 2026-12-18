import SwiftUI

@MainActor
func downloadEnhancementPicker(selection: Binding<String>) -> some View {
    Picker("下载时增强", selection: selection) {
        Text("关闭").tag("")
        ForEach(ImageEnhancementModel.allCases, id: \.self) { model in
            Text(model.title).tag(model.rawValue)
        }
    }
}
