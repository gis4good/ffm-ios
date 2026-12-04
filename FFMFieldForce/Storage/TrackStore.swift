import Foundation

/// Local persistence for TrackPoints, stored as a JSON file.
/// Mirrors the role of Room's `LocationEntity` table: add → fetch earliest batch → delete sent rows.
final class TrackStore {

    private let queue = DispatchQueue(label: "com.example.ffm.trackstore", qos: .utility)
    private let fileURL: URL

    init() {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("track_points.json")
    }

    // MARK: - Public API

    /// Append a point (async, ordered).
    func add(_ point: TrackPoint) {
        queue.async { [weak self] in
            guard let self = self else { return }
            var all = self.load()
            all.append(point)
            self.save(all)
        }
    }

    /// Fetch the earliest `limit` points (FIFO, like `fetchEarliest`).
    func fetchEarliest(_ limit: Int) -> [TrackPoint] {
        return queue.sync {
            let all = load()
            return Array(all.prefix(limit))
        }
    }

    /// Delete the given points by id (like `deleteByIds`).
    func delete(ids: Set<UUID>) {
        queue.async { [weak self] in
            guard let self = self else { return }
            let remaining = self.load().filter { !ids.contains($0.id) }
            self.save(remaining)
        }
    }

    /// Total pending points.
    var count: Int {
        return queue.sync { load().count }
    }

    // MARK: - File I/O (call only on `queue`)

    private func load() -> [TrackPoint] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([TrackPoint].self, from: data)) ?? []
    }

    private func save(_ points: [TrackPoint]) {
        guard let data = try? JSONEncoder().encode(points) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
