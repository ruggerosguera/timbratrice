import SwiftUI

@main
struct TimbratriceApp: App {
    var body: some Scene {
        WindowGroup {
            PortalScreen()
                .ignoresSafeArea()
        }
    }
}

private struct PortalScreen: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> PortalViewController {
        PortalViewController()
    }

    func updateUIViewController(_ controller: PortalViewController, context: Context) {}
}
