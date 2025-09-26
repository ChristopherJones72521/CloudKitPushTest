// ContentView.swift - CLEAN VERSION for CloudKitPushTest app
// Copy this into your CloudKitPushTest project's ContentView.swift

import SwiftUI
import CloudKit
import UserNotifications
import Combine

struct ContentView: View {
    @StateObject private var manager = NotificationManager()

    var body: some View {
        VStack(spacing: 20) {
            Text("CloudKit Push Test")
                .font(.largeTitle)
                .padding()

            VStack(alignment: .leading, spacing: 10) {
                Text("Status: \(manager.statusMessage)")
                    .font(.caption)
                Text("User ID: \(manager.userID)")
                    .font(.caption.monospaced())
                Text("Subscription: \(manager.subscriptionStatus)")
                    .font(.caption)
            }
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(10)

            Button("1. Request Permissions") {
                Task {
                    await manager.requestPermissions()
                }
            }
            .buttonStyle(.borderedProminent)

            Button("2. Create Subscription") {
                Task {
                    await manager.createSubscription()
                }
            }
            .buttonStyle(.borderedProminent)

            Button("3. Create Test Record") {
                Task {
                    await manager.createTestRecord()
                }
            }
            .buttonStyle(.borderedProminent)

            HStack {
                Button("Check") {
                    Task {
                        await manager.checkSubscription()
                    }
                }

                Button("Delete") {
                    Task {
                        await manager.deleteSubscription()
                    }
                }
                .foregroundColor(.red)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(manager.logs, id: \.self) { log in
                        Text(log)
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
            .background(Color.black.opacity(0.05))
            .cornerRadius(10)

            Spacer()
        }
        .padding()
    }
}

class NotificationManager: ObservableObject {
    @Published var statusMessage = "Not started"
    @Published var subscriptionStatus = "Unknown"
    @Published var userID = "Unknown"
    @Published var logs: [String] = []

    let container = CKContainer(identifier: "iCloud.Wunderkind.StrikeForceApp")
    let subscriptionID = "test-minimal-notification"

    private func addLog(_ message: String) {
        let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        DispatchQueue.main.async {
            self.logs.append("\(time): \(message)")
        }
    }

    @MainActor
    func requestPermissions() async {
        do {
            let center = UNUserNotificationCenter.current()
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])

            if granted {
                UIApplication.shared.registerForRemoteNotifications()
                statusMessage = "✅ Permissions granted"
                addLog("Permissions granted")
            } else {
                statusMessage = "❌ Permissions denied"
                addLog("Permissions denied")
            }
        } catch {
            statusMessage = "❌ Error: \(error.localizedDescription)"
            addLog("Permission error: \(error)")
        }
    }

    @MainActor
    func createSubscription() async {
        // Get user ID first
        do {
            let recordID = try await container.userRecordID()
            userID = String(recordID.recordName.prefix(20)) + "..."
            addLog("Got user ID")
        } catch {
            userID = "Error"
            addLog("Failed to get user ID: \(error)")
            return
        }

        // Delete existing subscription
        await deleteSubscription()

        // Create new subscription
        let subscription = CKQuerySubscription(
            recordType: "TestMinimalRecord",
            predicate: NSPredicate(value: true),
            subscriptionID: subscriptionID,
            options: .firesOnRecordCreation
        )

        let notification = CKSubscription.NotificationInfo()
        notification.alertBody = "Test notification!"
        notification.shouldBadge = true
        notification.soundName = "default"
        notification.shouldSendContentAvailable = true

        subscription.notificationInfo = notification

        do {
            _ = try await container.publicCloudDatabase.save(subscription)
            subscriptionStatus = "✅ Created"
            statusMessage = "✅ Subscription created"
            addLog("Subscription created")
        } catch {
            subscriptionStatus = "❌ Failed"
            statusMessage = "❌ Subscription failed"
            addLog("Subscription failed: \(error)")
        }
    }

    @MainActor
    func createTestRecord() async {
        let record = CKRecord(recordType: "TestMinimalRecord")
        record["message"] = "Test at \(Date())"
        record["timestamp"] = Date()

        do {
            _ = try await container.publicCloudDatabase.save(record)
            statusMessage = "✅ Record created - check for notification!"
            addLog("Record created - PUT APP IN BACKGROUND NOW!")
        } catch {
            statusMessage = "❌ Failed to create record"
            addLog("Failed to create record: \(error)")
        }
    }

    @MainActor
    func checkSubscription() async {
        do {
            _ = try await container.publicCloudDatabase.subscription(for: subscriptionID)
            subscriptionStatus = "✅ Exists"
            addLog("Subscription exists")
        } catch {
            subscriptionStatus = "❌ Not found"
            addLog("Subscription not found")
        }
    }

    @MainActor
    func deleteSubscription() async {
        do {
            try await container.publicCloudDatabase.deleteSubscription(withID: subscriptionID)
            subscriptionStatus = "Deleted"
            addLog("Subscription deleted")
        } catch {
            addLog("Delete failed or no subscription")
        }
    }
}
