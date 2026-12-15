import Foundation
import XCTest
@testable import TimbratriceRS

final class PortalNavigationTests: XCTestCase {
    func testRealPortalAndDeepLinksStayInside() {
        for path in ["/app/", "/login_dipendente.html?app=1", "/login_registrazione_Azienda.html?app=1", "/timbratura.html"] {
            let url = URL(string: "https://timbratrice-rs-v1.web.app" + path)!
            XCTAssertEqual(PortalNavigation.destination(for: url, userInitiated: true, download: false), .portal)
        }
        XCTAssertEqual(PortalNavigation.account.path, "/account.html")
        XCTAssertEqual(PortalNavigation.destination(for: PortalNavigation.account, userInitiated: true, download: false), .portal)
    }

    func testExternalSitesRequireAnIntentionalLink() {
        let outside = URL(string: "https://www.cnel.it/")!
        XCTAssertEqual(PortalNavigation.destination(for: outside, userInitiated: true, download: false), .external)
        XCTAssertEqual(PortalNavigation.destination(for: outside, userInitiated: false, download: false), .blocked)
        let imitation = URL(string: "https://timbratrice-rs-v1.web.app.example.org/")!
        XCTAssertFalse(PortalNavigation.trusts(imitation))
        let credentials = URL(string: "https://login:password@timbratrice-rs-v1.web.app/")!
        XCTAssertFalse(PortalNavigation.trusts(credentials))
    }

    func testCSVExportRequiresATrustedBlob() {
        let portalBlob = URL(string: "blob:https://timbratrice-rs-v1.web.app/report")!
        let externalBlob = URL(string: "blob:https://example.org/report")!
        XCTAssertEqual(PortalNavigation.destination(for: portalBlob, userInitiated: false, download: true), .download)
        XCTAssertEqual(PortalNavigation.destination(for: externalBlob, userInitiated: false, download: true), .blocked)
    }

    func testRestoreOnlyRecognizedPortalPaths() {
        XCTAssertEqual(PortalNavigation.restoredPortal(path: PortalNavigation.employeePath).query, "app=1")
        XCTAssertEqual(PortalNavigation.restoredPortal(path: PortalNavigation.ownerPath).path, PortalNavigation.ownerPath)
        XCTAssertEqual(PortalNavigation.restoredPortal(path: "/cambio_password.html"), PortalNavigation.home)
        XCTAssertEqual(PortalNavigation.restoredPortal(path: nil), PortalNavigation.home)
    }
}
