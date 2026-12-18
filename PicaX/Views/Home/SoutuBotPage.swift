import Combine
import SwiftUI
import WebKit
#if os(macOS)
import UniformTypeIdentifiers
#endif

struct SoutuBotPage: View {
    let service: ComicContentService
    @Environment(\.openURL) private var openURL
    @ObservedObject private var proxySettings = AppProxySettings.shared
    @StateObject private var browser = SoutuBotBrowser()

    var body: some View {
        Group {
            if let error = browser.error {
                ContentUnavailableView {
                    Label("搜图页面加载失败", systemImage: "network")
                } description: {
                    Text(error)
                } actions: {
                    Button("重试") { Task { await load() } }
                }
            } else if let webView = browser.webView {
                SoutuBotWebView(webView: webView)
                    .id(ObjectIdentifier(webView))
                    .overlay {
                        if browser.isLoading { ProgressView() }
                    }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("搜图bot酱")
        .picaxNavigationBarTitleDisplayModeInline()
        .picaxNavigationDestination(item: $browser.detail) { request in
            ComicDetailPage(item: request.item, service: service)
                .picaxHidesTabBar()
        }
        .task(id: proxySettings.appProxyRevision) {
            if browser.revision != proxySettings.appProxyRevision {
                await load()
            }
        }
    }

    private func load() async {
        await browser.load(revision: proxySettings.appProxyRevision, openURL: openURL)
    }
}

@MainActor
private final class SoutuBotBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published private(set) var webView: WKWebView?
    @Published private(set) var error: String?
    @Published private(set) var isLoading = true
    @Published var detail: HomeToolDetailRequest?
    private(set) var revision: Int?
    private var proxyLease: AppLocalProxyLease?
    private var openURL: OpenURLAction?

    func load(revision: Int, openURL: OpenURLAction) async {
        webView?.stopLoading()
        webView = nil
        error = nil
        isLoading = true
        proxyLease = nil
        self.openURL = openURL
        do {
            let configuration = WKWebViewConfiguration()
            let store = WKWebsiteDataStore.nonPersistent()
            if case .proxy(let route) = try AppProxyNetwork.shared.currentRoute() {
                guard #available(iOS 17.0, macOS 14.0, *) else {
                    throw AppProxyError.localBridgeUnavailable("通过应用代理搜图需要 iOS 17 或更高版本。")
                }
                let lease = try await AppLocalProxyLease.start(route: route)
                guard !Task.isCancelled else { return }
                store.proxyConfigurations = [try lease.networkConfiguration()]
                proxyLease = lease
            }
            configuration.websiteDataStore = store
            let view = WKWebView(frame: .zero, configuration: configuration)
            view.navigationDelegate = self
            view.uiDelegate = self
            self.revision = revision
            webView = view
            view.load(URLRequest(url: URL(string: "https://soutubot.moe/")!))
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard action.targetFrame?.isMainFrame != false, let url = action.request.url else { return .allow }
        if let item = HomeToolLinkParser.nhentaiGallery(from: url) {
            detail = HomeToolDetailRequest(item: item)
            return .cancel
        }
        if action.targetFrame == nil {
            if action.navigationType == .linkActivated, let scheme = url.scheme, ["http", "https"].contains(scheme) {
                openURL?(url)
            }
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFail: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView, !error.isTaskCancellation else { return }
        self.error = error.localizedDescription
    }

    #if os(macOS)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        return await panel.begin() == .OK ? panel.urls : nil
    }
    #endif
}

private struct SoutuBotWebView {
    let webView: WKWebView
}

#if os(macOS)
extension SoutuBotWebView: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
extension SoutuBotWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif
