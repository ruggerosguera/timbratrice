import UIKit

#if TIMBRATRICE_WITH_ADS
import GoogleMobileAds
import UserMessagingPlatform

@MainActor
final class TestBanner: NSObject, BannerViewDelegate {
    let container = UIView()
    var privacyControlChanged: ((Bool) -> Void)?

    private weak var presenter: UIViewController?
    private let adUnitID: String?
    private var banner: BannerView?
    private var requestedConsent = false
    private var consentIsCurrent = false
    private var applyingPrivacyOptions = false
    private var startedSDK = false
    private var fits = false
    private var displayAllowed = false

    init(presenter: UIViewController) {
        self.presenter = presenter
        let bundle = Bundle.main
        let configuredUnit = bundle.object(forInfoDictionaryKey: "TimbratriceBannerAdUnit") as? String
        let adsEnabled = bundle.object(forInfoDictionaryKey: "TimbratriceAdsEnabled") as? String == "YES"
        adUnitID = adsEnabled && configuredUnit?.hasPrefix("ca-app-pub-") == true ? configuredUnit : nil
        super.init()
        container.isHidden = true
        container.accessibilityIdentifier = "timbratrice-test-banner"
    }

    func prepareConsent() {
        guard adUnitID != nil, !requestedConsent else { return }
        requestedConsent = true
        Task {
            do {
                try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
                consentIsCurrent = true
            } catch {
                consentIsCurrent = false
            }
            updatePrivacyControl()
            requestIfEligible()
        }
    }

    func update(width: CGFloat, onPortal: Bool) {
        let nowFits = width >= 320
        let becameEligible = (!fits || !displayAllowed) && nowFits && onPortal
        fits = nowFits
        displayAllowed = onPortal
        if !fits || !displayAllowed {
            container.isHidden = true
            banner?.removeFromSuperview()
            banner = nil
        } else if becameEligible {
            requestIfEligible()
        }
    }

    func presentPrivacy() {
        guard adUnitID != nil, let presenter, !applyingPrivacyOptions else { return }
        applyingPrivacyOptions = true
        container.isHidden = true
        banner?.removeFromSuperview()
        banner = nil
        Task {
            do {
                if ConsentInformation.shared.consentStatus == .required {
                    try await ConsentForm.loadAndPresentIfRequired(from: presenter)
                } else {
                    try await ConsentForm.presentPrivacyOptionsForm(from: presenter)
                }
            } catch {
                consentIsCurrent = false
            }
            applyingPrivacyOptions = false
            updatePrivacyControl()
            requestIfEligible()
        }
    }

    private func updatePrivacyControl() {
        let consent = ConsentInformation.shared
        privacyControlChanged?(consent.consentStatus == .required || consent.privacyOptionsRequirementStatus == .required)
    }

    private func requestIfEligible() {
        guard let adUnitID, let presenter, consentIsCurrent, ConsentInformation.shared.canRequestAds,
              fits, displayAllowed, !applyingPrivacyOptions, banner == nil else { return }
        if !startedSDK {
            startedSDK = true
            MobileAds.shared.start()
        }
        let view = BannerView(adSize: AdSizeBanner)
        view.adUnitID = adUnitID
        view.rootViewController = presenter
        view.delegate = self
        banner = view

        let request = Request()
        let extras = Extras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        view.load(request)
    }

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        guard bannerView === banner else { return }
        guard bannerView.superview == nil else { return }
        bannerView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(bannerView)
        NSLayoutConstraint.activate([
            bannerView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            bannerView.topAnchor.constraint(equalTo: container.topAnchor),
            bannerView.widthAnchor.constraint(equalToConstant: 320),
            bannerView.heightAnchor.constraint(equalToConstant: 50)
        ])
        container.isHidden = false
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        guard bannerView === banner else { return }
        container.isHidden = true
        bannerView.removeFromSuperview()
        banner = nil
    }
}
#else
@MainActor
final class TestBanner {
    let container = UIView()
    var privacyControlChanged: ((Bool) -> Void)?

    init(presenter: UIViewController) { container.isHidden = true }
    func prepareConsent() {}
    func update(width: CGFloat, onPortal: Bool) {}
    func presentPrivacy() {}
}
#endif
