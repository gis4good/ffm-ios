import Foundation
import Combine
import UIKit

/// Manual + 16-minute auto-sync to the backend.
/// Mirrors `LocationSyncWorker` + `LocationSyncService`:
///   - Uploads stored points in chunks of 50 (PAGE_SIZE-style).
///   - On success, deletes the sent rows.
///   - Same single-in-flight lock so auto + manual don't overlap.
final class SyncManager: ObservableObject {

    // ── Config ──
    private let baseURL = "https://ffm.afplgis.com"
    private let syncPath = "/location"
    private let chunkSize = 50
    private let autoSyncInterval: TimeInterval = 16 * 60   // 16 minutes

    // ── Dependencies ──
    let store: TrackStore
    var userId: String

    // ── Published UI state ──
    @Published private(set) var isSyncing = false
    @Published private(set) var lastResult = "Never synced"
    @Published private(set) var autoSyncEnabled = true

    private var timer: Timer?
    private let lock = NSLock()
    private var inFlight = false

    init(store: TrackStore, userId: String) {
        self.store = store
        self.userId = userId
    }

    // MARK: - Auto-sync (16 minutes)

    func startAutoSync() {
        stopAutoSync()
        autoSyncEnabled = true
        // Fire once shortly after start, then every 16 minutes
        let t = Timer.scheduledTimer(withTimeInterval: autoSyncInterval, repeats: true) { [weak self] _ in
            self?.syncNow()
        }
        t.tolerance = 30
        timer = t
    }

    func stopAutoSync() {
        timer?.invalidate()
        timer = nil
        autoSyncEnabled = false
    }

    // MARK: - Manual / triggered sync

    func syncNow() {
        lock.lock()
        if inFlight { lock.unlock(); return }
        inFlight = true
        lock.unlock()

        DispatchQueue.main.async { self.isSyncing = true }

        Task {
            let result = await performSync()
            DispatchQueue.main.async {
                self.isSyncing = false
                self.lastResult = result
            }
            self.lock.lock(); self.inFlight = false; self.lock.unlock()
        }
    }

    /// Uploads everything pending, in chunks. Returns a human-readable result.
    private func performSync() async -> String {
        var sent = 0
        while true {
            let batch = store.fetchEarliest(chunkSize)
            if batch.isEmpty { break }

            let ok = await uploadChunk(batch)
            if ok {
                store.delete(ids: Set(batch.map { $0.id }))
                sent += batch.count
            } else {
                return sent > 0
                    ? "Partial: sent \(sent), network error on next chunk"
                    : "Sync failed (network/server)"
            }
        }
        return sent == 0 ? "Nothing to sync" : "Synced \(sent) point(s)"
    }

    // MARK: - Upload (POST /location with JSON array)

    private func uploadChunk(_ chunk: [TrackPoint]) async -> Bool {
        guard let url = URL(string: baseURL + syncPath) else { return false }

        let battery = batteryPct()
        let payload = chunk.map { $0.serverJSON(batteryPct: battery) }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        guard let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
            return false
        }
        request.httpBody = body

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            if (200...299).contains(http.statusCode) { return true }
            // Retry-worthy codes
            if http.statusCode == 408 || http.statusCode == 429 || http.statusCode >= 500 {
                return false
            }
            // Permanent failure — drop from retry loop by returning true so we skip it
            // (caller deletes the batch). If you prefer to keep it, return false instead.
            return true
        } catch {
            return false
        }
    }

    // MARK: - Helpers

    private func batteryPct() -> Int {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel   // 0.0...1.0, or -1 if unknown
        if level < 0 { return -1 }
        return Int((level * 100).rounded())
    }
}
