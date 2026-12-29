// ScrollSplit engine: separate natural/regular scrolling for mouse and trackpad.
import Cocoa
import IOKit
import ServiceManagement

// MARK: - Which device is scrolling?

enum Source { case mouse, trackpad }

/// Finger counts per surface, fed by the multitouch callback (background thread).
final class Touches {
    private let lock = NSLock()
    private var kinds: [UnsafeMutableRawPointer: Source] = [:]
    private var last: [UnsafeMutableRawPointer: (fingers: Int, time: TimeInterval)] = [:]

    func reset(_ new: [UnsafeMutableRawPointer: Source]) {
        lock.lock(); defer { lock.unlock() }
        kinds = new; last = [:]
    }

    func record(_ device: UnsafeMutableRawPointer, fingers: Int, at time: TimeInterval) {
        lock.lock(); defer { lock.unlock() }
        last[device] = (fingers, time)
    }

    /// A trackpad scroll needs two fingers on the trackpad; otherwise a recently
    /// touched mouse surface is the source.
    func source(at now: TimeInterval) -> Source {
        lock.lock(); defer { lock.unlock() }
        var mouse = false
        for (device, t) in last where now - t.time < 0.25 {
            if kinds[device] == .trackpad && t.fingers >= 2 { return .trackpad }
            if kinds[device] == .mouse && t.fingers >= 1 { mouse = true }
        }
        return mouse ? .mouse : .trackpad
    }
}

let touches = Touches()
func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }

struct Classifier {
    private var latched = Source.trackpad

    /// phase/momentum are the CGEvent scroll phase fields (0 = none).
    mutating func classify(continuous: Bool, phase: Int64, momentum: Int64,
                           touching: () -> Source) -> Source {
        // Notched wheels and smooth-wheel drivers have no gesture phases.
        if !continuous || (phase == 0 && momentum == 0) { return .mouse }
        // Decide when a gesture starts; momentum keeps that answer after fingers lift.
        if phase == 1 /* began */ || phase == 128 /* may begin */ { latched = touching() }
        return latched
    }
}

// MARK: - Multitouch (private framework, loaded at runtime)

typealias ContactCallback = @convention(c)
    (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

let contactCallback: ContactCallback = { device, _, count, _, _ in
    if let device = device { touches.record(device, fingers: Int(count), at: now()) }
    return 0
}

final class Multitouch {
    private typealias CreateList = @convention(c) () -> Unmanaged<CFMutableArray>?
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, ContactCallback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias Size = @convention(c)
        (UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32

    private let handle = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private var list: CFMutableArray?
    private var running: [UnsafeMutableRawPointer] = []

    private func symbol<T>(_ name: String, _: T.Type) -> T? {
        guard let handle = handle, let p = dlsym(handle, name) else { return nil }
        return unsafeBitCast(p, to: T.self)
    }

    /// (Re)attach to every multitouch surface. Returns a description of each.
    @discardableResult
    func scan(listen: Bool = true) -> [String] {
        guard let create = symbol("MTDeviceCreateList", CreateList.self),
              let register = symbol("MTRegisterContactFrameCallback", Register.self),
              let start = symbol("MTDeviceStart", Start.self),
              let stop = symbol("MTDeviceStop", Stop.self),
              let size = symbol("MTDeviceGetSensorSurfaceDimensions", Size.self)
        else { return [] }

        running.forEach { _ = stop($0) }
        running = []
        list = create()?.takeRetainedValue()

        var kinds: [UnsafeMutableRawPointer: Source] = [:]
        var found: [String] = []
        for i in 0..<(list.map { CFArrayGetCount($0) } ?? 0) {
            guard let raw = CFArrayGetValueAtIndex(list!, i) else { continue }
            let device = UnsafeMutableRawPointer(mutating: raw)
            var w: Int32 = 0, h: Int32 = 0
            _ = size(device, &w, &h)
            // Mouse surfaces are taller than wide; trackpads are wider than tall.
            let kind: Source = h > w ? .mouse : .trackpad
            kinds[device] = kind
            found.append("\(kind) (surface \(w) x \(h))")
        }
        touches.reset(kinds)
        if listen {
            for device in kinds.keys {
                register(device, contactCallback)
                _ = start(device, 0)
                running.append(device)
            }
        }
        return found
    }
}

// MARK: - Scroll direction

/// The single system-wide setting that macOS applies to both devices.
func readSystemNatural() -> Bool {
    CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
    let value = CFPreferencesCopyAppValue("com.apple.swipescrolldirection" as CFString,
                                          kCFPreferencesAnyApplication)
    return (value as? Bool) ?? true
}

var systemNatural = readSystemNatural()
var mouseNatural = false
var trackpadNatural = true
var classifier = Classifier()

func reverse(_ event: CGEvent) {
    let axes: [(CGEventField, CGEventField, CGEventField)] = [
        (.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1),
        (.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2),
    ]
    for (line, fixed, point) in axes {
        // Read all three first: writing the line delta recalculates the others.
        let l = event.getIntegerValueField(line)
        let f = event.getDoubleValueField(fixed)
        let p = event.getIntegerValueField(point)
        event.setIntegerValueField(line, value: -l)
        event.setDoubleValueField(fixed, value: -f)
        event.setIntegerValueField(point, value: -p)
    }
}

var tap: CFMachPort?

let tapCallback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
    } else if type == .scrollWheel {
        let source = classifier.classify(
            continuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
            phase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
            momentum: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
            touching: { touches.source(at: now()) })
        let wanted = source == .mouse ? mouseNatural : trackpadNatural
        if wanted != systemNatural { reverse(event) }
    }
    return Unmanaged.passUnretained(event)
}

/// Starts the event tap if possible. Safe to call repeatedly.
func startTap() -> Bool {
    // An active tap without permission can stall input, so drop it if access is revoked.
    if !AXIsProcessTrusted(), let port = tap {
        CFMachPortInvalidate(port)
        tap = nil
    }
    if tap != nil { return true }
    guard AXIsProcessTrusted(),
          let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventType.scrollWheel.rawValue,
            callback: tapCallback, userInfo: nil)
    else { return false }
    tap = port
    let loop = CFMachPortCreateRunLoopSource(nil, port, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), loop, .commonModes)
    CGEvent.tapEnable(tap: port, enable: true)
    return true
}
