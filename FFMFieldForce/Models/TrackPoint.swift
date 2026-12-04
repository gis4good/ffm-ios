import Foundation

/// One saved GPS point. Mirrors the core fields of the Android `LocationEntity`
/// (latitude, longitude, timestamp, userId, startStopFlag, eventTs, accuracy).
struct TrackPoint: Identifiable, Codable {
    let id: UUID
    let latitude: Double
    let longitude: Double
    let timestamp: Date
    let userId: String
    let startStopFlag: Int       // 0 = none, 1 = start, 2 = stop (same as Android)
    let eventTs: TimeInterval    // epoch ms when start/stop was pressed (same as Android)
    let accuracy: Double         // horizontal accuracy in meters

    init(id: UUID = UUID(),
         latitude: Double,
         longitude: Double,
         timestamp: Date,
         userId: String,
         startStopFlag: Int,
         eventTs: TimeInterval,
         accuracy: Double) {
        self.id = id
        self.latitude = latitude
        self.longitude = longitude
        self.timestamp = timestamp
        self.userId = userId
        self.startStopFlag = startStopFlag
        self.eventTs = eventTs
        self.accuracy = accuracy
    }

    /// Payload sent to `POST https://ffm.afplgis.com/location`.
    /// Sends the CORE fields. Extend this dictionary to match the full
    /// `LocationEntity` schema (input1..21, videoName, doc1Name, doc2Name, ...)
    /// if your server requires them.
    func serverJSON(batteryPct: Int) -> [String: Any] {
        return [
            "latitude": latitude,
            "longitude": longitude,
            "timestamp": timestamp.timeIntervalSince1970 * 1000,
            "userId": userId,
            "startStopFlag": startStopFlag,
            "eventTs": eventTs,
            "batteryPct": batteryPct
        ]
    }
}
