import UIKit
import SendsaySDK

/// Owns the native example's windows and handles its UI lifecycle.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private var alertWindow: UIWindow?
    private var pendingAlerts: [AppDelegate.AlertMessage] = []
    private var currentAlert: AppDelegate.AlertMessage?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard scene is UIWindowScene else { return }
        // UIKit creates the window and initial controller from scene storyboard.
        (UIApplication.shared.delegate as? AppDelegate)?.attachScene(self)

        for userActivity in connectionOptions.userActivities {
            handleUserActivity(userActivity)
        }
        for context in connectionOptions.urlContexts {
            handleURL(context.url)
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        presentNextAlert()
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        var remainingAlerts = pendingAlerts
        if let currentAlert = currentAlert {
            remainingAlerts.insert(currentAlert, at: 0)
        }
        pendingAlerts.removeAll()
        currentAlert = nil
        alertWindow?.isHidden = true
        alertWindow = nil
        (UIApplication.shared.delegate as? AppDelegate)?.detachScene(
            self,
            pendingAlerts: remainingAlerts
        )
        window = nil
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        handleUserActivity(userActivity)
    }

    func scene(
        _ scene: UIScene,
        openURLContexts URLContexts: Set<UIOpenURLContext>
    ) {
        for context in URLContexts {
            handleURL(context.url)
        }
    }

    /// Adds each diagnostic group atomically, retaining order while inactive.
    func enqueueAlerts(_ alerts: [AppDelegate.AlertMessage]) {
        pendingAlerts.append(contentsOf: alerts)
        presentNextAlert()
    }

    private func handleUserActivity(_ userActivity: NSUserActivity) {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else { return }
        Sendsay.shared.trackCampaignClick(url: url, timestamp: nil)
        if let type = DeeplinkType(input: url.absoluteString) {
            DeeplinkManager.manager.setDeeplinkType(type: type)
        }
    }

    private func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "sendsay" else { return }
        if let type = DeeplinkType(input: url.absoluteString) {
            DeeplinkManager.manager.setDeeplinkType(type: type)
        } else {
            enqueueAlerts([
                AppDelegate.AlertMessage(
                    title: "Deeplink received",
                    message: url.absoluteString
                )
            ])
        }
    }

    private func presentNextAlert() {
        guard currentAlert == nil else { return }
        guard let windowScene = window?.windowScene,
              windowScene.activationState == .foregroundActive else { return }
        guard !pendingAlerts.isEmpty else {
            let wasKeyWindow = alertWindow?.isKeyWindow == true
            alertWindow?.isHidden = true
            alertWindow = nil
            if wasKeyWindow {
                window?.makeKeyAndVisible()
            }
            return
        }

        if alertWindow == nil {
            let newWindow = UIWindow(windowScene: windowScene)
            newWindow.rootViewController = UIViewController()
            newWindow.windowLevel = .alert + 1
            alertWindow = newWindow
        }
        guard let presenter = alertWindow?.rootViewController else { return }

        let next = pendingAlerts.removeFirst()
        let alert = UIAlertController(
            title: next.title,
            message: next.message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(
            title: "ОК",
            style: .default,
            handler: { [weak self, weak alert] _ in
                guard let self = self, let alert = alert else { return }
                alert.dismiss(animated: true) { [weak self] in
                    self?.currentAlert = nil
                    self?.presentNextAlert()
                }
            }
        ))
        currentAlert = next
        alertWindow?.makeKeyAndVisible()
        presenter.present(alert, animated: true)
    }
}
