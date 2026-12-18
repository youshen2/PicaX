import Foundation

enum EhentaiImageHost {
    case gallery(EhentaiSite)
    case publicCDN

    nonisolated init?(_ url: URL) {
        guard url.scheme == "https", let host = url.host?.lowercased() else { return nil }
        if host == "exhentai.org" || host.hasSuffix(".exhentai.org") {
            self = .gallery(.exhentai)
        } else if host == "e-hentai.org" || host.hasSuffix(".e-hentai.org") {
            self = .gallery(.eHentai)
        } else if host == "ehgt.org" || host.hasSuffix(".ehgt.org") {
            self = .publicCDN
        } else {
            return nil
        }
    }

    @MainActor
    func headers(account: PlatformAccount?) -> [String: String] {
        let service = ComicContentService()
        switch self {
        case .gallery(let site):
            var headers = service.ehentaiRequestHeaders(account: account, referer: site.rawValue + "/")
            headers["Accept"] = "image/*,*/*;q=0.8"
            return headers
        case .publicCDN:
            return [
                "Referer": service.ehentaiBaseURL + "/",
                "User-Agent": PlatformWebUserAgent.normalized(account?.credential.userAgent)
            ]
        }
    }
}
