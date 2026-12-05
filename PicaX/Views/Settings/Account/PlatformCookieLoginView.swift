import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct PlatformCookieLoginView: View {
    private enum EhentaiInputMode: String, CaseIterable, Identifiable {
        case fields
        case rawText

        var id: String { rawValue }

        var title: String {
            switch self {
            case .fields:
                "快捷字段"
            case .rawText:
                "整段 Cookie"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var platformAccounts: PlatformAccountService

    let platform: ComicPlatform
    private let service = ComicContentService()

    @State private var ehentaiInputMode: EhentaiInputMode = .fields
    @State private var rawCookieText = ""
    @State private var ehentaiMemberID = ""
    @State private var ehentaiPassHash = ""
    @State private var ehentaiIgneous = ""
    @State private var ehentaiSK = ""
    @State private var extraEhentaiEntries = [ParsedCookieEntry]()

    @State private var customUsername = ""
    @State private var customUserAgent = ""
    @State private var verifiesOnline = true
    @State private var showsAdvancedOptions = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var toastMessage: PicaxToastMessage?
    @State private var didPrefill = false

    var body: some View {
        List {
            if platform == .eHentai {
                Section {
                    Picker("输入方式", selection: $ehentaiInputMode) {
                        ForEach(EhentaiInputMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("支持逐项填写或直接粘贴浏览器导出的 Cookie 字符串、多行键值、Netscape cookies.txt 或 JSON 数组。")
                }
            }

            if platform == .eHentai && ehentaiInputMode == .fields {
                ehentaiFieldsSection
            } else {
                rawCookieInputSection
            }

            parsedPreviewSection

            Section {
                DisclosureGroup("高级选项", isExpanded: $showsAdvancedOptions) {
                    TextField("备注账号名（可选）", text: $customUsername)
                        .picaxDisablesTextAutocapitalization()
                        .autocorrectionDisabled()
                        .disabled(isSubmitting)

                    TextField("自定义 User-Agent（可选）", text: $customUserAgent)
                        .picaxDisablesTextAutocapitalization()
                        .autocorrectionDisabled()
                        .disabled(isSubmitting)

                    if platform.supportsOnlineCookieVerification {
                        Toggle("保存前联网验证", isOn: $verifiesOnline)
                            .disabled(isSubmitting)
                    }
                }
            } footer: {
                Text(advancedFooterText)
            }

            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button(action: beginSave) {
                    if isSubmitting {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(verifiesOnline && platform.supportsOnlineCookieVerification ? "正在验证 Cookie…" : "正在保存…")
                        }
                    } else {
                        Label(
                            platformAccounts.isLoggedIn(platform) ? "更新 Cookie 并保存" : "保存并登录",
                            systemImage: "checkmark.circle.fill"
                        )
                    }
                }
                .disabled(isSubmitting || currentParsedEntries.isEmpty)
            }
        }
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        .navigationTitle("\(platform.title) Cookie 登录")
        .picaxNavigationBarTitleDisplayModeInline()
        .picaxHidesTabBar()
        .picaxToast($toastMessage)
        .onAppear(perform: prefillExistingAccountIfNeeded)
        .picaxOnChange(of: ehentaiInputMode) { oldMode, newMode in
            guard platform == .eHentai, oldMode != newMode else { return }
            syncEhentaiModeTransition(from: oldMode, to: newMode)
        }
    }

    private var ehentaiFieldsSection: some View {
        Section {
            TextField("ipb_member_id（必需）", text: $ehentaiMemberID)
                .picaxKeyboardType(.asciiCapable)
                .picaxDisablesTextAutocapitalization()
                .autocorrectionDisabled()
                .disabled(isSubmitting)

            TextField("ipb_pass_hash（必需）", text: $ehentaiPassHash)
                .picaxKeyboardType(.asciiCapable)
                .picaxDisablesTextAutocapitalization()
                .autocorrectionDisabled()
                .disabled(isSubmitting)

            TextField("igneous（ExHentai 里站可选）", text: $ehentaiIgneous)
                .picaxKeyboardType(.asciiCapable)
                .picaxDisablesTextAutocapitalization()
                .autocorrectionDisabled()
                .disabled(isSubmitting)

            TextField("sk（可选）", text: $ehentaiSK)
                .picaxKeyboardType(.asciiCapable)
                .picaxDisablesTextAutocapitalization()
                .autocorrectionDisabled()
                .disabled(isSubmitting)

            pasteAndClearButtons
        } header: {
            Text("E-Hentai / ExHentai Cookie")
        } footer: {
            Text("登录 E-Hentai 表站需要 ipb_member_id 与 ipb_pass_hash；如需访问 ExHentai 里站，请同时填写 igneous，并在“漫画源设置”中切换前端地址。")
        }
    }

    private var rawCookieInputSection: some View {
        Section {
            ZStack(alignment: .topLeading) {
                if rawCookieText.isEmpty {
                    Text(rawInputPlaceholder)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $rawCookieText)
                    .font(.footnote.monospaced())
                    .picaxDisablesTextAutocapitalization()
                    .autocorrectionDisabled()
                    .frame(minHeight: 132)
                    .disabled(isSubmitting)
            }

            pasteAndClearButtons
        } header: {
            Text("Cookie 内容")
        } footer: {
            Text(platformCookieGuideText)
        }
    }

    @ViewBuilder
    private var pasteAndClearButtons: some View {
        HStack {
            Button {
                pasteFromClipboard()
            } label: {
                Label("从剪贴板粘贴", systemImage: "doc.on.clipboard")
            }
            .disabled(isSubmitting)

            Spacer()

            if !currentParsedEntries.isEmpty || !rawCookieText.isEmpty {
                Button("清空", role: .destructive) {
                    clearInputs()
                }
                .disabled(isSubmitting)
            }
        }
        .buttonStyle(.borderless)
    }

    private var parsedPreviewSection: some View {
        let entries = currentParsedEntries
        let names = Set(entries.map(\.name))
        let missingNames = PlatformCookieLoginParser.missingRequiredCookieNames(
            for: platform,
            presentNames: names
        )
        let highlightedNames = PlatformCookieLoginParser.highlightedCookieNames(for: platform)
        let prioritized = entries.sorted { lhs, rhs in
            let lhsRank = highlightedNames.firstIndex(of: lhs.name) ?? Int.max
            let rhsRank = highlightedNames.firstIndex(of: rhs.name) ?? Int.max
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }
            return lhs.name < rhs.name
        }

        return Section {
            if entries.isEmpty {
                Text("尚未识别到有效 Cookie")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent("已识别数量", value: "\(entries.count) 项")

                if !missingNames.isEmpty {
                    Label(
                        "缺少必需项：\(missingNames.joined(separator: "、"))",
                        systemImage: "exclamationmark.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.orange)
                }

                ForEach(prioritized.prefix(8), id: \.name) { entry in
                    LabeledContent {
                        Text(PlatformCookieLoginParser.maskedValue(entry.value))
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                    } label: {
                        HStack(spacing: 6) {
                            if highlightedNames.contains(entry.name) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.caption)
                                    .foregroundStyle(platform.accentColor)
                            }
                            Text(entry.name)
                                .font(.footnote.monospaced())
                        }
                    }
                }

                if prioritized.count > 8 {
                    Text("以及另外 \(prioritized.count - 8) 项 Cookie")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("识别预览")
        }
    }

    private var currentParsedEntries: [ParsedCookieEntry] {
        if platform == .eHentai && ehentaiInputMode == .fields {
            return buildEhentaiFieldEntries()
        }
        return PlatformCookieLoginParser.parse(rawCookieText)
    }

    private func buildEhentaiFieldEntries() -> [ParsedCookieEntry] {
        var entries = extraEhentaiEntries
        let structured: [(String, String)] = [
            ("ipb_member_id", ehentaiMemberID),
            ("ipb_pass_hash", ehentaiPassHash),
            ("igneous", ehentaiIgneous),
            ("sk", ehentaiSK)
        ]
        for (name, rawValue) in structured {
            let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            entries.removeAll { $0.name == name }
            if !trimmed.isEmpty {
                entries.append(ParsedCookieEntry(name: name, value: trimmed))
            }
        }
        return entries
    }

    private func applyParsedEntriesToEhentaiFields(_ entries: [ParsedCookieEntry]) {
        var remaining = [ParsedCookieEntry]()
        var memberID = ""
        var passHash = ""
        var igneous = ""
        var sk = ""

        for entry in entries {
            switch entry.name {
            case "ipb_member_id":
                memberID = entry.value
            case "ipb_pass_hash":
                passHash = entry.value
            case "igneous":
                igneous = entry.value
            case "sk":
                sk = entry.value
            default:
                remaining.append(entry)
            }
        }

        ehentaiMemberID = memberID
        ehentaiPassHash = passHash
        ehentaiIgneous = igneous
        ehentaiSK = sk
        extraEhentaiEntries = remaining
    }

    private func syncEhentaiModeTransition(from oldMode: EhentaiInputMode, to newMode: EhentaiInputMode) {
        switch (oldMode, newMode) {
        case (.fields, .rawText):
            let entries = buildEhentaiFieldEntries()
            rawCookieText = entries.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
        case (.rawText, .fields):
            let entries = PlatformCookieLoginParser.parse(rawCookieText)
            applyParsedEntriesToEhentaiFields(entries)
        default:
            break
        }
    }

    private func prefillExistingAccountIfNeeded() {
        guard !didPrefill else { return }
        didPrefill = true
        guard let account = platformAccounts.account(for: platform) else { return }

        if let nickname = account.credential.profile?.nickname, !nickname.isEmpty {
            customUsername = nickname
        }
        if let savedUA = account.credential.userAgent,
           !savedUA.isEmpty,
           savedUA != PlatformWebUserAgent.defaultBrowser {
            customUserAgent = savedUA
        }

        let formatted = PlatformCookieLoginParser.formatHeaderString(from: account.credential.cookies)
        guard !formatted.isEmpty else { return }
        rawCookieText = formatted
        if platform == .eHentai {
            applyParsedEntriesToEhentaiFields(PlatformCookieLoginParser.parse(formatted))
        }
    }

    private func pasteFromClipboard() {
        guard let text = readPasteboardString()?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            toastMessage = PicaxToastMessage("剪贴板为空", systemImage: "clipboard")
            return
        }

        errorMessage = nil
        let parsed = PlatformCookieLoginParser.parse(text)
        if platform == .eHentai && ehentaiInputMode == .fields {
            if !parsed.isEmpty {
                applyParsedEntriesToEhentaiFields(parsed)
                rawCookieText = text
                AppHaptics.selection()
                toastMessage = PicaxToastMessage("已识别 \(parsed.count) 项 Cookie", systemImage: "checkmark.circle.fill")
            } else {
                rawCookieText = text
                ehentaiInputMode = .rawText
            }
        } else {
            rawCookieText = text
            AppHaptics.selection()
            if !parsed.isEmpty {
                toastMessage = PicaxToastMessage("已识别 \(parsed.count) 项 Cookie", systemImage: "checkmark.circle.fill")
            }
        }
    }

    private func clearInputs() {
        rawCookieText = ""
        ehentaiMemberID = ""
        ehentaiPassHash = ""
        ehentaiIgneous = ""
        ehentaiSK = ""
        extraEhentaiEntries = []
        errorMessage = nil
    }

    private func beginSave() {
        Task {
            await saveCookieLogin()
        }
    }

    @MainActor
    private func saveCookieLogin() async {
        guard !isSubmitting else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        let entries = currentParsedEntries
        guard !entries.isEmpty else {
            errorMessage = PlatformCookieLoginError.emptyInput.localizedDescription
            return
        }

        do {
            let account = try await service.validateCookieLogin(
                platform: platform,
                entries: entries,
                userAgent: customUserAgent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : customUserAgent,
                customUsername: customUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : customUsername,
                verifiesOnline: verifiesOnline
            )
            try platformAccounts.saveValidatedAccount(account)
            AppHaptics.success()
            dismiss()
        } catch {
            AppHaptics.error()
            errorMessage = error.localizedDescription
        }
    }

    private var rawInputPlaceholder: String {
        switch platform {
        case .eHentai:
            "ipb_member_id=...; ipb_pass_hash=...; igneous=..."
        case .nhentai:
            "access_token=...; refresh_token=...; cf_clearance=..."
        case .jmComic:
            "AVS=..."
        case .htManga:
            "PHPSESSID=...; remember=..."
        case .hitomi:
            "name=value; name2=value2"
        case .picacg, .local:
            "name=value"
        }
    }

    private var platformCookieGuideText: String {
        switch platform {
        case .eHentai:
            "支持粘贴请求头中的 Cookie 字符串、多行 key=value、DevTools 复制表格、Netscape cookies.txt 或 EditThisCookie JSON。必需：ipb_member_id、ipb_pass_hash；里站额外需要 igneous。"
        case .nhentai:
            "必需包含 access_token（推荐同时包含 refresh_token 以便自动续期）或 sessionid；若站点开启 Cloudflare 校验，可一并粘贴 cf_clearance 并在高级选项填写对应浏览器 User-Agent。"
        case .jmComic:
            "必需包含 AVS 会话 Cookie，支持粘贴完整请求头 Cookie 或 JSON 导出。"
        case .htManga:
            "请粘贴在绅士漫画网页登录后获得的完整 Cookie（如 PHPSESSID 等）。"
        case .hitomi:
            "可粘贴用于浏览的站点 Cookie（如 cf_clearance 等）。"
        case .picacg, .local:
            "当前平台不支持 Cookie 登录。"
        }
    }

    private var advancedFooterText: String {
        if platform.supportsOnlineCookieVerification {
            return "若导入了 Cloudflare 的 cf_clearance，建议填入导出 Cookie 时使用的浏览器 User-Agent。如网络受限，也可临时关闭“保存前联网验证”直接保存。"
        }
        return "可自定义显示名称及请求时携带的 User-Agent。"
    }

    private func readPasteboardString() -> String? {
        #if os(iOS)
        UIPasteboard.general.string
        #elseif os(macOS)
        NSPasteboard.general.string(forType: .string)
        #else
        nil
        #endif
    }
}
