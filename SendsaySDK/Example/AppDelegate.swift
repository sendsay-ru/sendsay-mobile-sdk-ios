//
//  AppDelegate.swift
//  Example
//
//  Created by Dominik Hadl on 01/05/2018.
//  Copyright © 2018 Sendsay. All rights reserved.
//

import UIKit
import SendsaySDK
import UserNotifications
import IQKeyboardManagerSwift
import Firebase

// This protocol is used queried using reflection by native iOS SDK to see if SDK is used by our example app
@objc(IsSendsayExampleApp)
protocol IsSendsayExampleApp {}

@UIApplicationMain
class AppDelegate: SendsayAppDelegate {

    static let memoryLogger = MemoryLogger()
    private var pendingAlerts: [AlertMessage] = []
    private weak var sceneDelegate: SceneDelegate?

    struct AlertMessage {
        let title: String
        let message: String
    }

    let discoverySegmentsCallback = SegmentCallbackData(
        category: .discovery(),
        isIncludeFirstLoad: false
    ) { newSegments in
        notifyNewSegments(categoryName: "discovery", segments: newSegments)
    }
    let contentSegmentsCallback = SegmentCallbackData(
        category: .content(),
        isIncludeFirstLoad: false
    ) { newSegments in
        notifyNewSegments(categoryName: "content", segments: newSegments)
    }
    let merchandisingSegmentsCallback = SegmentCallbackData(
        category: .merchandising(),
        isIncludeFirstLoad: false
    ) { newSegments in
        notifyNewSegments(categoryName: "merchandising", segments: newSegments)
    }

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        super.application(application, didFinishLaunchingWithOptions: launchOptions)
        Sendsay.logger = AppDelegate.memoryLogger
        Sendsay.logger.logLevel = .verbose
        SegmentationManager.shared.addCallback(callbackData: discoverySegmentsCallback)
        SegmentationManager.shared.addCallback(callbackData: contentSegmentsCallback)
        SegmentationManager.shared.addCallback(callbackData: merchandisingSegmentsCallback)
        
        DispatchQueue.main.async {
            IQKeyboardManager.shared.isEnabled = true
            IQKeyboardManager.shared.resignOnTouchOutside = true
            //        IQKeyboardManager.shared.layoutIfNeededOnUpdate = true
        }

        FirebaseApp.configure()
//        Messaging.messaging().delegate = self

        UITabBar.appearance().tintColor = .darkText
        UINavigationBar.appearance().backgroundColor = UIColor.colorAccent
        UIBarButtonItem.appearance().tintColor = UIColor.colorPrimary
        UINavigationBar.appearance().titleTextAttributes = [
            NSAttributedString.Key.foregroundColor: UIColor.colorPrimaryDark
        ]
        UINavigationBar.appearance().inputViewController?.tabBarController?.moreNavigationController
            .navigationBar.topItem?.rightBarButtonItem?.title = ""
        UINavigationBar.appearance().inputViewController?.tabBarController?.moreNavigationController
            .navigationBar.topItem?.rightBarButtonItem?.isEnabled = false

        application.applicationIconBadgeNumber = 0

        // Set legacy sendsay categories
        let category1 = UNNotificationCategory(identifier: "EXAMPLE_LEGACY_CATEGORY_1",
                                              actions: [
            SendsayNotificationAction.createNotificationAction(type: .openApp, title: "Hardcoded open app", index: 0),
            SendsayNotificationAction.createNotificationAction(type: .deeplink, title: "Hardcoded deeplink", index: 1)
            ], intentIdentifiers: [], options: [])

        let category2 = UNNotificationCategory(identifier: "EXAMPLE_LEGACY_CATEGORY_2",
                                               actions: [
            SendsayNotificationAction.createNotificationAction(type: .browser, title: "Hardcoded browser", index: 0)
            ], intentIdentifiers: [], options: [])
        
        

        UNUserNotificationCenter.current().setNotificationCategories([category1, category2])
        
        UNUserNotificationCenter.current().delegate = self

        let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
          options: authOptions,
          completionHandler: { _, _ in }
        )

        application.registerForRemoteNotifications()

        return true
    }

    private static func notifyNewSegments(categoryName: String, segments: [SegmentDTO]) {
        Sendsay.logger.log(
            .verbose,
            message: "Segments: New for category \(categoryName) with IDs: [" + segments.map {
                return "{ segmentation_id=\($0.segmentationId), id=\($0.id) }"
            }.joined() + "]"
        )
    }

    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
            super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
        }
}

extension AppDelegate {
    func showAlert(_ title: String, _ message: String?) {
        enqueueAlerts([
            AlertMessage(title: title, message: message ?? "no body")
        ])
    }

    /// Change routes SDK alerts to the single scene, retaining pre-connection events.
    private func enqueueAlerts(_ alerts: [AlertMessage]) {
        onMain {
            if let sceneDelegate = self.sceneDelegate {
                sceneDelegate.enqueueAlerts(alerts)
            } else {
                self.pendingAlerts.append(contentsOf: alerts)
            }
        }
    }

    /// Transfers alerts received before UIKit connected the scene.
    func attachScene(_ sceneDelegate: SceneDelegate) {
        self.sceneDelegate = sceneDelegate
        let alerts = pendingAlerts
        pendingAlerts.removeAll()
        sceneDelegate.enqueueAlerts(alerts)
    }

    /// Keeps undismissed alerts if UIKit disconnects and later restores the UI.
    func detachScene(
        _ sceneDelegate: SceneDelegate,
        pendingAlerts: [AlertMessage]
    ) {
        guard self.sceneDelegate === sceneDelegate else { return }
        self.sceneDelegate = nil
        self.pendingAlerts.insert(contentsOf: pendingAlerts, at: 0)
    }
}

extension AppDelegate: PushNotificationManagerDelegate {
    func pushNotificationOpened(
        with action: SendsayNotificationActionType,
        value: String?,
        extraData: [AnyHashable: Any]?
    ) {
        showPushPayload("Push attributes", payload: extraData)
    }

    func pushNotificationOpened(
        with action: SendsayNotificationActionType,
        value: String?,
        extraData: [AnyHashable: Any]?,
        payload: [AnyHashable: Any]?
    ) {
        showPushPayload("Push notification opened", payload: payload)
    }

    func silentPushNotificationReceived(extraData: [AnyHashable: Any]?) {
        showPushPayload("Silent push attributes", payload: extraData)
    }

    func silentPushNotificationReceived(
        extraData: [AnyHashable: Any]?,
        payload: [AnyHashable: Any]?
    ) {
        showPushPayload("Silent push received", payload: payload)
    }

    private func showPushPayload(
        _ title: String,
        payload: [AnyHashable: Any]?
    ) {
        var alerts: [AlertMessage] = []
        var displayPayload = payload
        if let diagnostics = payload?["_sendsay_debug"] as? [String: Any],
           let imageError = diagnostics["image_error"] as? [String: Any] {
            let stage = imageError["stage"] as? String ?? "unknown"
            let domain = imageError["domain"] as? String ?? "unknown"
            let code = (imageError["code"] as? NSNumber)?.stringValue ?? "—"
            let description = imageError["message"] as? String
                ?? "Описание ошибки отсутствует."
            alerts.append(AlertMessage(
                title: "Ошибка изображения в пуше",
                message: "Этап: \(stage)\nДомен: \(domain)\n" +
                    "Код: \(code)\n\n\(description)"
            ))
            // Strip diagnostics only from the copy shown to the user.
            displayPayload?.removeValue(forKey: "_sendsay_debug")
        }

        let message: String
        if let displayPayload = displayPayload {
            do {
                message = try PushPayloadFormatter.string(from: displayPayload)
            } catch {
                Sendsay.logger.log(
                    .error,
                    message: "Push payload JSON formatting failed: \(error)"
                )
                message = "Unable to format push payload as JSON."
            }
        } else {
            message = "Push payload is unavailable."
        }
        Sendsay.logger.log(.verbose, message: "\(title): \(message)")
        alerts.append(AlertMessage(title: title, message: message))
        // Enqueue the pair together so other pushes cannot separate the alerts.
        enqueueAlerts(alerts)
    }
}

/// Formats the complete payload without changing its JSON value types.
private enum PushPayloadFormatter {
    enum FormattingError: Error {
        case invalidJSONObject
    }

    static func string(from payload: [AnyHashable: Any]) throws -> String {
        guard JSONSerialization.isValidJSONObject(payload) else {
            throw FormattingError.invalidJSONObject
        }
        let data = try JSONSerialization.data(
            withJSONObject: payload,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        return String(decoding: data, as: UTF8.self)
    }
}

class InAppDelegate: InAppMessageActionDelegate {
    let overrideDefaultBehavior: Bool
    let trackActions: Bool

    init(
        overrideDefaultBehavior: Bool,
        trackActions: Bool
    ) {
        self.overrideDefaultBehavior = overrideDefaultBehavior
        self.trackActions = trackActions
    }

    func inAppMessageClickAction(message: SendsaySDK.InAppMessage, button: SendsaySDK.InAppMessageButton) {
        Sendsay.logger.log(
            .verbose,
            message: "In app action performed, messageId: \(message.id), button: \(String(describing: button))"
        )
        (UIApplication.shared.delegate as? AppDelegate)?.showAlert(
            "In app action performed",
            "messageId: \(message.id), button: \(String(describing: button))"
        )
        Sendsay.shared.trackInAppMessageClick(message: message, buttonText: button.text, buttonLink: button.url)
    }

    func inAppMessageCloseAction(message: SendsaySDK.InAppMessage, button: SendsaySDK.InAppMessageButton?, interaction: Bool) {
        Sendsay.logger.log(
            .verbose,
            message: "In app action performed, messageId: \(message.id),"
            + " interaction: \(interaction), button: \(String(describing: button))"
        )
        (UIApplication.shared.delegate as? AppDelegate)?.showAlert(
            "In app action performed",
            "messageId: \(message.id), interaction: \(interaction), button: \(String(describing: button))"
        )
        Sendsay.shared.trackInAppMessageClose(message: message, buttonText: button?.text, isUserInteraction: false)
    }

    func inAppMessageShown(message: SendsaySDK.InAppMessage) {
        Sendsay.logger.log(.verbose, message: "In app message \(message.name) has been shown")
    }

    func inAppMessageError(message: SendsaySDK.InAppMessage?, errorMessage: String) {
        Sendsay.logger.log(
            .verbose,
            message: "Error occurred '\(errorMessage)' while showing in app message \(message?.name ?? "<no_name>")"
        )
    }
}
