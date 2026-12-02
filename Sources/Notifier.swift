import Foundation
import UserNotifications

/// Notificações do macOS (Central de Notificações). Só funciona dentro do .app.
@MainActor
enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }

    /// Pede permissão se ainda não foi decidida e diz se pode notificar.
    static func authorize() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    /// Envia na hora. Devolve false se não houver permissão ou se o envio falhar.
    @discardableResult
    static func send(title: String, body: String) async -> Bool {
        guard await authorize() else { return false }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }
}
