import SwiftUI

struct ComicCommentsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: ComicListItem
    let service: ComicContentService
    let account: PlatformAccount?
    @StateObject private var viewModel: ComicCommentsViewModel
    @State private var composeContext: CommentComposeContext?

    init(item: ComicListItem, service: ComicContentService, account: PlatformAccount?) {
        self.item = item
        self.service = service
        self.account = account
        _viewModel = StateObject(wrappedValue: ComicCommentsViewModel(item: item, service: service, account: account))
    }

    var body: some View {
        PicaxNavigationContainer {
            Group {
                switch viewModel.state {
                case .idle, .loading:
                    LoadingStateView(title: "正在加载评论")
                case .loaded(let comments):
                    if comments.isEmpty {
                        ContentUnavailableView("暂无评论", systemImage: "text.bubble")
                    } else {
                        List {
                            ForEach(comments) { comment in
                                ComicCommentRow(comment: comment)
                            }
                        }
                        .listStyle(.plain)
                        .refreshable {
                            await viewModel.load(force: true)
                        }
                    }
                case .failed(let message):
                    ContentUnavailableView {
                        Label("加载失败", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("重试") {
                            Task { await viewModel.load(force: true) }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("评论")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                    if service.supportsCommentPosting(platform: item.platform) {
                        Button {
                            composeContext = CommentComposeContext(item: item)
                        } label: {
                            Image(systemName: "square.and.pencil")
                        }
                        .accessibilityLabel("写评论")
                    }

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
            .task {
                await viewModel.load()
            }
            .sheet(item: $composeContext) { _ in
                CommentComposeSheet(viewModel: viewModel)
                    .picaxPresentationDetents([.medium])
                    .picaxMacSheetFrame(width: 460, height: 340, minWidth: 400, minHeight: 280)
                    .interactiveDismissDisabled(viewModel.isPosting)
            }
        }
        .picaxMacSheetFrame(width: 540, height: 560)
    }
}

private struct CommentComposeContext: Identifiable {
    let item: ComicListItem
    var id: String { "\(item.platform.id)-\(item.id)-compose" }
}

private struct CommentComposeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: ComicCommentsViewModel

    private var postErrorBinding: Binding<Bool> {
        Binding {
            viewModel.postErrorMessage != nil
        } set: { isPresented in
            if !isPresented {
                viewModel.postErrorMessage = nil
            }
        }
    }

    var body: some View {
        PicaxNavigationContainer {
            List {
                Section {
                    commentEditor
                }
            }
            .picaxInsetGroupedListStyle()
            .navigationTitle("写评论")
            .picaxNavigationBarTitleDisplayModeInline()
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task {
                        let posted = await viewModel.post()
                        if posted {
                            AppHaptics.success()
                            dismiss()
                        } else if viewModel.postErrorMessage != nil {
                            AppHaptics.error()
                        }
                    }
                } label: {
                    if viewModel.isPosting {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("发送")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(viewModel.isPosting || viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.bar)
            }
            .toolbar {
                ToolbarItem(placement: .picaxTopBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .disabled(viewModel.isPosting)
                    .accessibilityLabel("关闭")
                }
            }
            .alert("发送失败", isPresented: postErrorBinding) {
                Button("好", role: .cancel) {}
            } message: {
                Text(viewModel.postErrorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var commentEditor: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            TextField("写评论", text: $viewModel.draft, axis: .vertical)
                .lineLimit(4...10)
                .disabled(viewModel.isPosting)
        } else {
            TextEditor(text: $viewModel.draft)
                .frame(minHeight: 96, maxHeight: 220)
                .disabled(viewModel.isPosting)
        }
    }
}

private struct ComicCommentRow: View {
    let comment: ComicComment

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                CachedRemoteImageView(
                    url: comment.avatarURL,
                    accentColor: .secondary,
                    contentMode: .fill,
                    maxPixelSize: 128,
                    placeholderSystemImage: "person.crop.circle"
                )
                .frame(width: 42, height: 42)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(comment.author)
                        .font(.subheadline.weight(.semibold))
                    if let timeText = comment.timeText, !timeText.isEmpty {
                        Text(timeText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
            }

            Text(comment.content)
                .font(.subheadline)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                if let likesCount = comment.likesCount {
                    Label("\(likesCount)", systemImage: "heart")
                }
                if let replyCount = comment.replyCount {
                    Label("\(replyCount)", systemImage: "text.bubble")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !comment.replies.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(comment.replies) { reply in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(reply.author)
                                .font(.caption.weight(.semibold))
                            Text(reply.content)
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(10)
                .background(AppColor.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.vertical, 8)
    }
}
