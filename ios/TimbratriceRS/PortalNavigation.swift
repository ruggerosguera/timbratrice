import Foundation

enum PortalNavigation {
    enum Destination: Equatable {
        case portal
        case external
        case download
        case blocked
    }

    static let home = URL(string: "https://timbratrice-rs-v1.web.app/app/")!
    static let account = URL(string: "/account.html", relativeTo: home)!.absoluteURL
    static let ownerPath = "/portale_titolare.html"
    static let employeePath = "/timbratura.html"
    static let lastPortalKey = "lastTimbratricePortal"

    static func trusts(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https"
            && url.host?.lowercased() == home.host
            && (url.port == nil || url.port == 443)
            && url.user == nil && url.password == nil
    }

    static func destination(for url: URL, userInitiated: Bool, download: Bool) -> Destination {
        if trusts(url) {
            return download ? .download : .portal
        }
        if download, url.scheme == "blob", let origin = URL(string: String(url.absoluteString.dropFirst(5))),
           trusts(origin) {
            return .download
        }
        if userInitiated, let scheme = url.scheme?.lowercased(),
           ["https", "mailto", "tel"].contains(scheme), url.user == nil, url.password == nil {
            return .external
        }
        return .blocked
    }

    static func restoredPortal(path: String?) -> URL {
        guard let path, [ownerPath, employeePath].contains(path),
              var components = URLComponents(url: home, resolvingAgainstBaseURL: false) else {
            return home
        }
        components.path = path
        components.queryItems = [URLQueryItem(name: "app", value: "1")]
        return components.url ?? home
    }
}
