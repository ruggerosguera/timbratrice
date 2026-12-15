import UIKit
import WebKit

@MainActor
final class PortalViewController: UIViewController {
    private let defaults = UserDefaults.standard
    private let navigationBar = UIToolbar()
    private let privacyButton = UIBarButtonItem(title: "Privacy annunci", style: .plain, target: nil, action: nil)
    private let backButton = UIBarButtonItem(title: "Indietro", style: .plain, target: nil, action: nil)
    private let portalsButton = UIBarButtonItem(title: "Portali", style: .plain, target: nil, action: nil)
    private let accountButton = UIBarButtonItem(title: "Account", style: .plain, target: nil, action: nil)
    private let notice = UILabel()
    private let retryButton = UIButton(type: .system)
    private let webView: WKWebView
    private lazy var testBanner = TestBanner(presenter: self)
    private var noticePanel: UIStackView!
    private var hasContent = false
    private var retryURL = PortalNavigation.home
    private var downloads: [ObjectIdentifier: URL] = [:]

    init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init()") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        makeInterface()
        configureWebView()
        open(PortalNavigation.restoredPortal(path: defaults.string(forKey: PortalNavigation.lastPortalKey)))
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        testBanner.prepareConsent()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateBanner()
    }

    private func makeInterface() {
        backButton.target = self
        backButton.action = #selector(goBack)
        backButton.isEnabled = false
        portalsButton.target = self
        portalsButton.action = #selector(goToPortalSelection)
        accountButton.target = self
        accountButton.action = #selector(goToAccount)
        privacyButton.target = self
        privacyButton.action = #selector(showAdPrivacy)
        setToolbar(privacy: false)
        testBanner.privacyControlChanged = { [weak self] required in self?.setToolbar(privacy: required) }

        notice.font = .preferredFont(forTextStyle: .body)
        notice.adjustsFontForContentSizeCategory = true
        notice.textAlignment = .center
        notice.numberOfLines = 0
        retryButton.setTitle("Riprova", for: .normal)
        retryButton.addTarget(self, action: #selector(retry), for: .touchUpInside)
        noticePanel = UIStackView(arrangedSubviews: [notice, retryButton])
        noticePanel.axis = .vertical
        noticePanel.spacing = 8
        noticePanel.layoutMargins = UIEdgeInsets(top: 12, left: 16, bottom: 8, right: 16)
        noticePanel.isLayoutMarginsRelativeArrangement = true
        noticePanel.isHidden = true

        let content = UIStackView(arrangedSubviews: [testBanner.container, noticePanel, webView, navigationBar])
        content.axis = .vertical
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(content)
        let safeArea = view.safeAreaLayoutGuide
        let bannerHeight = testBanner.container.heightAnchor.constraint(equalToConstant: 50)
        bannerHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: safeArea.topAnchor),
            content.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor),
            bannerHeight
        ])
    }

    private func setToolbar(privacy: Bool) {
        var items = [backButton, UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil), accountButton, portalsButton]
        if privacy {
            items += [UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil), privacyButton]
        }
        navigationBar.items = items
    }

    private func configureWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        let messages = webView.configuration.userContentController
        messages.add(PrintMessageHandler(controller: self), name: "timbratricePrint")
        messages.addUserScript(WKUserScript(source: """
            if (location.origin === 'https://timbratrice-rs-v1.web.app' && location.pathname === '/portale_titolare.html') {
                window.print = () => window.webkit.messageHandlers.timbratricePrint.postMessage(null);
                document.addEventListener('DOMContentLoaded', () => {
                    document.querySelector('[data-owner-view="billing"]')?.remove();
                });
            }
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func open(_ url: URL) {
        retryURL = url
        noticePanel.isHidden = true
        webView.load(URLRequest(url: url))
    }

    private func updateBanner() {
        let onPortal = hasContent && webView.url.map(PortalNavigation.trusts) == true && noticePanel.isHidden
        testBanner.update(width: view.safeAreaLayoutGuide.layoutFrame.width, onPortal: onPortal)
    }

    @objc private func goBack() { webView.goBack() }

    @objc private func goToPortalSelection() {
        defaults.removeObject(forKey: PortalNavigation.lastPortalKey)
        open(PortalNavigation.home)
    }

    @objc private func showAdPrivacy() { testBanner.presentPrivacy() }
    @objc private func goToAccount() { open(PortalNavigation.account) }
    @objc private func retry() { open(retryURL) }

    private func showConnectionProblem(_ error: Error) {
        let failure = error as NSError
        if failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled { return }
        notice.text = hasContent
            ? "Pagina non raggiungibile. Il portale aperto resta disponibile."
            : "Collegati a Internet per aprire il portale. Poi tocca Riprova."
        noticePanel.isHidden = false
        updateBanner()
    }

    fileprivate func printReport(message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let source = message.frameInfo.request.url, PortalNavigation.trusts(source),
              source.path == PortalNavigation.ownerPath, webView.url?.path == PortalNavigation.ownerPath,
              UIPrintInteractionController.isPrintingAvailable else { return }
        let printer = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "Foglio ore Timbratrice RS"
        printer.printInfo = info
        printer.printFormatter = webView.viewPrintFormatter()
        printer.present(animated: true) { [weak self] _, _, _ in
            self?.webView.evaluateJavaScript("window.dispatchEvent(new Event('afterprint'))", completionHandler: nil)
        }
    }
}

extension PortalViewController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        let isMainFrame = action.targetFrame?.isMainFrame ?? true
        if !isMainFrame {
            decisionHandler(PortalNavigation.trusts(url) ? .allow : .cancel)
            return
        }
        let destination = PortalNavigation.destination(for: url,
            userInitiated: action.sourceFrame.isMainFrame && action.navigationType == .linkActivated,
            download: action.shouldPerformDownload)
        switch destination {
        case .portal:
            if action.targetFrame == nil {
                decisionHandler(.cancel)
                view.load(action.request)
            } else {
                if action.request.httpMethod == "GET" { retryURL = url }
                decisionHandler(.allow)
            }
        case .external:
            decisionHandler(.cancel)
            UIApplication.shared.open(url)
        case .download:
            decisionHandler(.download)
        case .blocked:
            decisionHandler(.cancel)
        }
    }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = view.url, PortalNavigation.trusts(url) else { return }
        hasContent = true
        noticePanel.isHidden = true
        backButton.isEnabled = view.canGoBack
        if url.path == PortalNavigation.ownerPath || url.path == PortalNavigation.employeePath {
            defaults.set(url.path, forKey: PortalNavigation.lastPortalKey)
        } else if ["/login_dipendente.html", "/login_registrazione_Azienda.html"].contains(url.path) {
            defaults.removeObject(forKey: PortalNavigation.lastPortalKey)
        }
        updateBanner()
    }

    func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showConnectionProblem(error)
    }

    func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showConnectionProblem(error)
    }

    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
        hasContent = false
        notice.text = "La pagina è stata chiusa da iOS. Tocca Riprova per riaprire il portale."
        noticePanel.isHidden = false
        updateBanner()
    }

    func webView(_ view: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        guard allowsPortalDialog(frame) else { completionHandler(); return }
        let alert = UIAlertController(title: "Timbratrice RS", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard allowsPortalDialog(frame) else { completionHandler(false); return }
        let alert = UIAlertController(title: "Timbratrice RS", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Annulla", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "Conferma", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    private func allowsPortalDialog(_ frame: WKFrameInfo) -> Bool {
        frame.isMainFrame && frame.request.url.map(PortalNavigation.trusts) == true && presentedViewController == nil
    }
}

extension PortalViewController: WKDownloadDelegate {
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let name = (suggestedFilename as NSString).lastPathComponent
        guard !name.isEmpty, name != ".", name != ".." else { completionHandler(nil); return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                    attributes: [.protectionKey: FileProtectionType.complete])
            let file = folder.appendingPathComponent(name)
            downloads[ObjectIdentifier(download)] = file
            completionHandler(file)
        } catch { completionHandler(nil) }
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = downloads.removeValue(forKey: ObjectIdentifier(download)) else { return }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = navigationBar
        sheet.completionWithItemsHandler = { _, _, _, _ in
            try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
        }
        present(sheet, animated: true)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        if let file = downloads.removeValue(forKey: ObjectIdentifier(download)) {
            try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
        }
        let alert = UIAlertController(title: "Esportazione non riuscita", message: "Riprova dal foglio ore.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

@MainActor
private final class PrintMessageHandler: NSObject, WKScriptMessageHandler {
    weak var controller: PortalViewController?

    init(controller: PortalViewController) { self.controller = controller }

    func userContentController(_ contentController: WKUserContentController, didReceive message: WKScriptMessage) {
        controller?.printReport(message: message)
    }
}
