import Foundation
import CoreLocation
import Combine

/// Same tracking logic as Android `LocationService.java`:
///   - Accuracy filter: reject fixes worse than 10 m
///   - Speed gate: reject jumps > 35 m/s
///   - EMA smoothing: alpha = 0.35
///   - Distance gate: only save after moving >= 2 m
///   - Start/Stop flags (1 / 2) attached to the next saved point
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {

    // ── Tuning (identical to LocationService) ──
    private let minTrackDistanceM: Double = 2.0   // MIN_TRACK_DISTANCE_M
    private let maxSpeedMps: Double = 35.0        // MAX_SPEED_MPS
    private let emaAlpha: Double = 0.35           // EMA_ALPHA
    private let accuracyLimitM: Double = 10.0     // reject fixes worse than this

    // ── Published UI state ──
    @Published private(set) var isTracking = false
    @Published private(set) var savedCount = 0
    @Published private(set) var lastPoint: TrackPoint?
    @Published var statusText = "Idle"

    // ── Smoothing + gating state ──
    private let manager = CLLocationManager()
    private var lastRawFix: CLLocation?
    private var lastSavedLocation: CLLocation?
    private var smoothedLat = Double.nan
    private var smoothedLon = Double.nan

    // ── Start/stop flag (snapshotted onto the next saved point, then cleared) ──
    private var pendingFlag = 0
    private var pendingEventTs: TimeInterval = 0

    // ── Dependencies ──
    var userId: String
    /// Called on the main thread every time a point is saved.
    var onPointSaved: ((TrackPoint) -> Void)?

    init(userId: String) {
        self.userId = userId
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.activityType = .otherNavigation
        manager.showsBackgroundLocationIndicator = true
    }

    func requestPermission() {
        manager.requestAlwaysAuthorization()
    }

    // MARK: - Start / Stop

    func start() {
        guard CLLocationManager.locationServicesEnabled() else {
            statusText = "Location services disabled"
            return
        }

        // Reset smoothing + gate state for a fresh session
        lastRawFix = nil
        lastSavedLocation = nil
        smoothedLat = .nan
        smoothedLon = .nan

        // Tag the first saved point with START
        pendingFlag = 1
        pendingEventTs = nowMs()

        manager.startUpdatingLocation()
        isTracking = true
        statusText = "Tracking…"
    }

    func stop() {
        guard isTracking else { return }

        // Record a STOP point from the current position before halting updates
        let stopLoc = lastRawFix ?? manager.location
        pendingFlag = 2
        pendingEventTs = nowMs()
        if let loc = stopLoc {
            handle(loc, force: true)
        }

        manager.stopUpdatingLocation()
        isTracking = false
        statusText = "Stopped"
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        handle(loc)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        statusText = "Location error: \(error.localizedDescription)"
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            statusText = isTracking ? "Tracking…" : "Ready"
        case .denied, .restricted:
            statusText = "Location permission denied"
        default:
            break
        }
    }

    // MARK: - Core logic (port of onLocationResult)

    private func handle(_ loc: CLLocation, force: Bool = false) {
        // 1) Accuracy filter
        if loc.horizontalAccuracy < 0 || loc.horizontalAccuracy > accuracyLimitM {
            return
        }

        // 2) Speed gate — reject impossible jumps
        if !force, let last = lastRawFix {
            let dt = loc.timestamp.timeIntervalSince(last.timestamp)
            if dt > 0 {
                let speed = loc.distance(from: last) / dt
                if speed > maxSpeedMps { return }
            }
        }
        lastRawFix = loc

        // 3) EMA smoothing
        if smoothedLat.isNaN {
            smoothedLat = loc.coordinate.latitude
            smoothedLon = loc.coordinate.longitude
        } else {
            smoothedLat = emaAlpha * loc.coordinate.latitude + (1 - emaAlpha) * smoothedLat
            smoothedLon = emaAlpha * loc.coordinate.longitude + (1 - emaAlpha) * smoothedLon
        }
        let smooth = CLLocation(latitude: smoothedLat, longitude: smoothedLon)

        // 4) Distance gate — only save after ~2 m move
        if !force, let lastSaved = lastSavedLocation, lastSaved.distance(from: smooth) < minTrackDistanceM {
            return
        }
        lastSavedLocation = smooth

        // 5) Build + emit the point (with any pending start/stop flag)
        let flag = pendingFlag
        let eventTs = pendingEventTs
        let point = TrackPoint(latitude: smoothedLat,
                               longitude: smoothedLon,
                               timestamp: Date(),
                               userId: userId,
                               startStopFlag: flag,
                               eventTs: eventTs,
                               accuracy: loc.horizontalAccuracy)

        lastPoint = point
        savedCount += 1
        onPointSaved?(point)

        // Clear the flag only after a successful save
        if flag != 0 {
            pendingFlag = 0
            pendingEventTs = 0
        }
    }

    private func nowMs() -> TimeInterval {
        return Date().timeIntervalSince1970 * 1000
    }
}
