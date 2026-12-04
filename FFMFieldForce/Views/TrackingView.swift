import SwiftUI

struct TrackingView: View {
    let userId: String

    @StateObject private var tracker: LocationTracker
    @StateObject private var sync: SyncManager
    private let store: TrackStore

    init(userId: String) {
        self.userId = userId
        let store = TrackStore()
        self.store = store

        _tracker = StateObject(wrappedValue: LocationTracker(userId: userId))
        _sync = StateObject(wrappedValue: SyncManager(store: store, userId: userId))
    }

    var body: some View {
        VStack(spacing: 24) {
            Text("FFM Field Force")
                .font(.largeTitle.bold())
                .padding(.top, 40)

            // ── Status card ──
            VStack(alignment: .leading, spacing: 8) {
                row("Status", tracker.statusText)
                row("Points saved", "\(tracker.savedCount)")
                row("Last sync", sync.lastResult)
                if let p = tracker.lastPoint {
                    row("Last fix", String(format: "%.6f, %.6f (±%.0fm)",
                                           p.latitude, p.longitude, p.accuracy))
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(14)
            .padding(.horizontal)

            Spacer()

            // ── Buttons ──
            VStack(spacing: 14) {
                Button(action: {
                    tracker.requestPermission()
                    tracker.start()
                    sync.startAutoSync()
                }) {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.large)
                .disabled(tracker.isTracking)

                Button(action: {
                    tracker.stop()
                    sync.syncNow()
                }) {
                    Label("Stop", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.large)
                .disabled(!tracker.isTracking)

                Button(action: {
                    sync.syncNow()
                }) {
                    Label(sync.isSyncing ? "Syncing…" : "Sync", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .controlSize(.large)
                .disabled(sync.isSyncing)
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .onAppear {
            tracker.requestPermission()
            // Wire saved points into the store
            tracker.onPointSaved = { point in
                store.add(point)
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
    }
}

#Preview {
    TrackingView(userId: "preview-user")
}
