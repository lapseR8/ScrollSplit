import Cocoa

func selfTest() -> Bool {
    var ok = true
    func check(_ condition: Bool, _ name: String) {
        print("\(condition ? "PASS" : "FAIL")  \(name)")
        if !condition { ok = false }
    }

    for units in [CGScrollEventUnit.line, .pixel] {
        let e = CGEvent(scrollWheelEvent2Source: nil, units: units, wheelCount: 2,
                        wheel1: 30, wheel2: -20, wheel3: 0)!
        let fields: [CGEventField] = [
            .scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
            .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
            .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2]
        let before = fields.map { e.getDoubleValueField($0) }
        reverse(e)
        let after = fields.map { e.getDoubleValueField($0) }
        check(after == before.map { -$0 }, "reverses every delta (\(units == .line ? "line" : "pixel"))")
    }

    let pad = UnsafeMutableRawPointer(bitPattern: 1)!, mouse = UnsafeMutableRawPointer(bitPattern: 2)!
    let t = Touches()
    t.reset([pad: .trackpad, mouse: .mouse])
    t.record(mouse, fingers: 1, at: 10)
    check(t.source(at: 10.01) == .mouse, "finger on Magic Mouse = mouse")
    t.record(pad, fingers: 2, at: 10)
    check(t.source(at: 10.01) == .trackpad, "two fingers on trackpad wins over resting mouse finger")
    t.record(pad, fingers: 1, at: 10)
    check(t.source(at: 10.01) == .mouse, "resting thumb on trackpad does not steal a mouse scroll")

    var c = Classifier()
    check(c.classify(continuous: false, phase: 0, momentum: 0) { .trackpad } == .mouse, "wheel click = mouse")
    check(c.classify(continuous: true, phase: 1, momentum: 0) { .mouse } == .mouse, "gesture start picks device")
    check(c.classify(continuous: true, phase: 0, momentum: 2) { .trackpad } == .mouse, "momentum keeps device")
    check(c.classify(continuous: true, phase: 1, momentum: 0) { .trackpad } == .trackpad, "next gesture re-decides")
    return ok
}
