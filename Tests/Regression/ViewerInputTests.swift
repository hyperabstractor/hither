import Foundation
import Shared

/// An iPad's hardware keyboard reaches the host as the Mac keys at the same positions, with the flags a Mac keyboard
/// would add, and its modifiers as modifiers.
func testKeymap() throws {
    // a s d, 1 0, return escape delete tab space, ← → ↓ ↑
    let hid = [0x04, 0x16, 0x07, 0x1E, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x50, 0x4F, 0x51, 0x52]
    try expectEqual(hid.compactMap(Keymap.macKey(hid:)), [0x00, 0x01, 0x02, 0x12, 0x1D, 0x24, 0x35, 0x33, 0x30, 0x31, 0x7B, 0x7C, 0x7D, 0x7E])
    try expectEqual(Keymap.macKey(hid: 0x35), 0x32)   // ` beside 1
    try expectEqual(Keymap.macKey(hid: 0x64), 0x0A)   // ISO § beside left shift
    try expectNil(Keymap.macKey(hid: 0x66))           // power: not a key a Mac keyboard sends
    // every Mac key appears once, apart from \ (also the ISO # in its place), help (also insert) and F13…F15 (also
    // print screen, scroll lock and pause, where a PC keyboard has them)
    let codes = (0..<256).compactMap(Keymap.macKey(hid:))
    try expectEqual(Dictionary(grouping: codes) { $0 }.filter { $0.value.count > 1 }.keys.sorted(), [0x2A, 0x69, 0x6B, 0x71, 0x72])

    // ⌃ ⇧ ⌥ ⌘ on both sides
    try expectEqual([0xE0, 0xE1, 0xE2, 0xE3, 0xE4, 0xE5, 0xE6, 0xE7].map { Keymap.modifierFlag(Keymap.macKey(hid: $0)!) },
                    [Keymap.control, Keymap.shift, Keymap.option, Keymap.command, Keymap.control, Keymap.shift, Keymap.option, Keymap.command])
    try expectEqual(Keymap.modifierFlag(Keymap.macKey(hid: 0x39)!), Keymap.capsLock)
    try expectNil(Keymap.modifierFlag(0x00))
    try expectEqual(Keymap.implicitFlags(0x7E), Keymap.numericPad | Keymap.function)   // ↑
    try expectEqual(Keymap.implicitFlags(0x75), Keymap.function)                         // forward delete
    try expectEqual(Keymap.implicitFlags(0x4C), Keymap.numericPad)                       // keypad enter
    try expectEqual(Keymap.implicitFlags(0x00), 0)
    let o = Keymap.option, c = Keymap.command
    let cycle = Keymap.control | o
    for desktop in [true, false] {
        try expectTrue(Keymap.cyclesSessions(Keymap.tab, flags: cycle, desktop: desktop))
        try expectTrue(Keymap.cyclesSessions(Keymap.tab, flags: cycle | Keymap.capsLock, desktop: desktop))
        try expectFalse(Keymap.cyclesSessions(Keymap.space, flags: cycle, desktop: desktop))
        for flags in [0, Keymap.control, c, cycle | Keymap.shift, cycle | c] {
            try expectFalse(Keymap.cyclesSessions(Keymap.tab, flags: flags, desktop: desktop))
        }
        for flags in [o, o | Keymap.shift] {
            try expectEqual(Keymap.cyclesSessions(Keymap.tab, flags: flags, desktop: desktop), !desktop)
        }
    }

    // ⌥ stands in for ⌘ on the keys iPadOS keeps with ⌘ (Tab, Space, H), with or without ⇧, and on nothing else
    for key in [Keymap.tab, Keymap.space, Keymap.h] {
        try expectTrue(Keymap.standsIn(key, flags: o))
        try expectTrue(Keymap.standsIn(key, flags: o | Keymap.shift | Keymap.capsLock))
        try expectTrue(!Keymap.standsIn(key, flags: 0) && !Keymap.standsIn(key, flags: Keymap.shift))
        try expectTrue(!Keymap.standsIn(key, flags: o | c) && !Keymap.standsIn(key, flags: o | Keymap.control))
    }
    try expectTrue(!Keymap.standsIn(0x00, flags: o) && !Keymap.standsIn(0x7B, flags: o))   // ⌥A, ⌥←: the Mac's own
    try expectEqual(Keymap.standingIn(o | Keymap.shift), c | Keymap.shift)
    try expectEqual(Keymap.standingIn(Keymap.capsLock), c | Keymap.capsLock)   // ⌘ is held there whatever is held here
}

/// Zooming a Desktop around a point keeps what's under it in place, and clicks land where they look like they land.
func testDesktopZoom() throws {
    let view = CGSize(width: 1000, height: 600), screen = CGSize(width: 2000, height: 1000)
    let fit = pictureRect(view: view, remote: screen, zoom: nil, pan: .zero).rect
    try expectEqual(fit, CGRect(x: 0, y: 50, width: 1000, height: 500))   // half size, letterboxed
    let anchor = CGPoint(x: 700, y: 200), spot = remotePoint(anchor, in: fit, remote: screen)
    try expectEqual(spot, CGPoint(x: 1400, y: 300))
    // 1:1 around that point: it stays under the fingers
    let one = pictureRect(view: view, remote: screen, zoom: 1, pan: pan(keeping: spot, at: anchor, zoom: 1))
    try expectEqual(remotePoint(anchor, in: one.rect, remote: screen), spot)
    // with the picture drawn 120 pt higher for the on-screen keyboard, zooming around a spot still keeps it under
    // the fingers, as input (which maps through the lifted picture) sees it
    let lift: CGFloat = 120, lifted = fit.offsetBy(dx: 0, dy: -lift), under = remotePoint(anchor, in: lifted, remote: screen)
    let zoomed = pictureRect(view: view, remote: screen, zoom: 1.5, pan: pan(keeping: under, at: anchor, zoom: 1.5, lift: lift))
    try expectEqual(remotePoint(anchor, in: zoomed.rect.offsetBy(dx: 0, dy: -lift), remote: screen), under)
    // …which ignoring the lift would miss by the lift itself
    let naive = pictureRect(view: view, remote: screen, zoom: 1.5, pan: pan(keeping: under, at: anchor, zoom: 1.5))
    try expectEqual(remotePoint(anchor, in: naive.rect.offsetBy(dx: 0, dy: -lift), remote: screen).y, under.y + lift / 1.5)
    // near an edge the picture stops at the edge instead of showing black beyond it
    let corner = pictureRect(view: view, remote: screen, zoom: 1, pan: pan(keeping: CGPoint(x: 1990, y: 990), at: CGPoint(x: 100, y: 100), zoom: 1))
    try expectEqual(corner.rect, CGRect(x: -1000, y: -400, width: 2000, height: 1000))
    // an Adaptive Desktop smaller than the view stays pixel for pixel, centered
    let small = pictureRect(view: view, remote: CGSize(width: 800, height: 500), zoom: nil, pan: .zero, maxFit: 1).rect
    try expectEqual(small, CGRect(x: 100, y: 50, width: 800, height: 500))
}

/// What an iPad offers from its clipboard: the best representations first, each type once, within the limit.
func testClipChoosing() throws {
    let text = Data("hi".utf8), big = Data(count: Clip.limit - 1), png = Data([1, 2, 3])
    let c = Clip(choosing: [("public.utf8-plain-text", text), ("public.utf8-plain-text", Data("again".utf8)),
                            ("public.rtf", Data()), ("public.png", big), ("public.jpeg", png)])
    try expectEqual(c.parts.map(\.type), ["public.utf8-plain-text", "public.jpeg"])   // empty RTF skipped, PNG too big
    try expectTrue(c.size <= Clip.limit)
    try expectTrue(Clip(choosing: []).parts.isEmpty)
}

/// A flick glides on by elapsed time, not frames: as far and as fast at any frame rate, no leap after a stall, and its
/// momentum phases always run began, changed…, ended, once, whether it slows to a stop or is stopped.
func testGlide() throws {
    let close = { (a: CGFloat, b: CGFloat, within: CGFloat) in abs(a - b) <= within }
    let tau = Glide.timeConstant
    try expectTrue(abs(tau - 0.4995) < 0.001)   // UIScrollView's normal deceleration

    // too slow to glide: it just stops
    try expectNil(Glide(velocity: CGPoint(x: 0, y: 100), at: 0, minimum: 250, stop: 20, maximum: 8000))

    /// Glide at `hz` for `seconds` (or until it ends): the distance, and the phases sent.
    func run(_ v: CGPoint, hz: Double, seconds: Double) throws -> (CGPoint, [Glide.Phase]) {
        var g = try Glide(velocity: v, at: 10, minimum: 250, stop: 20, maximum: 8000).unwrap()
        var sum = CGPoint.zero, phases = [g.start.phase]
        var t = 10.0
        while t < 10 + seconds - 1e-9, let s = g.step(to: t + 1 / hz) {
            t += 1 / hz
            sum.x += s.delta.x; sum.y += s.delta.y
            phases.append(s.phase)
        }
        return (sum, phases)
    }

    // 0.3 s in: the same distance at 30, 60 and 120 Hz, and what v·τ·(1 − e^(−t/τ)) says
    let v = CGPoint(x: 600, y: -2000)
    let want = CGFloat(tau * (1 - exp(-0.3 / tau)))
    for hz in [30.0, 60, 120] {
        let (d, _) = try run(v, hz: hz, seconds: 0.3)
        try expectTrue(close(d.x, v.x * want, 0.01) && close(d.y, v.y * want, 0.01))
    }
    // to the end: it goes v·τ in all (less the slow tail it stops in), and ends once, last
    let (all, phases) = try run(v, hz: 60, seconds: 10)
    let speed = hypot(v.x, v.y)
    try expectTrue(close(all.y, v.y * CGFloat(tau), abs(v.y) * 20 / speed * CGFloat(tau) + 0.5))
    try expectEqual(phases.first, .began)
    try expectEqual(phases.last, .ended)
    try expectEqual(phases.filter { $0 == .ended }.count, 1)
    try expectEqual(phases.dropFirst().dropLast().allSatisfy { $0 == .changed }, true)
    // it stops once slower than `stop`: ln(speed / stop)·τ seconds in, a frame either way
    let lasts = Double(phases.count - 1) / 60
    try expectTrue(abs(lasts - log(Double(speed) / 20) * tau) <= 1.0 / 60 + 1e-9)

    // a stall: one late frame moves at most what longestStep covers, then it carries on
    var g = try Glide(velocity: CGPoint(x: 0, y: 3000), at: 0, minimum: 250, stop: 20, maximum: 8000).unwrap()
    let late = try g.step(to: 2).unwrap()
    try expectTrue(late.delta.y <= 3000 * CGFloat(Glide.longestStep) && late.delta.y > 0)
    try expectEqual(late.phase, .changed)
    // time going backwards (a frame stamp before the flick) moves nothing
    var h = try Glide(velocity: CGPoint(x: 0, y: 3000), at: 5, minimum: 250, stop: 20, maximum: 8000).unwrap()
    try expectEqual(h.step(to: 4.99)?.delta, .zero)

    // stopped short: one end, with nothing moved, then nothing more
    try expectEqual(g.stop(), Glide.Step(delta: .zero, phase: .ended))
    try expectNil(g.stop())
    try expectNil(g.step(to: 2.1))
    // ended by itself: stopping it sends nothing more
    var e = try Glide(velocity: CGPoint(x: 300, y: 0), at: 0, minimum: 250, stop: 20, maximum: 8000).unwrap()
    var t = 0.0
    while let s = e.step(to: t + 1.0 / 60) { t += 1.0 / 60; if s.phase == .ended { break } }
    try expectTrue(e.ended)
    try expectNil(e.stop())

    // a spiky velocity estimate is held to `maximum`, direction kept
    var fast = try Glide(velocity: CGPoint(x: 30000, y: 40000), at: 0, minimum: 250, stop: 20, maximum: 5000).unwrap()
    let first = try fast.step(to: 0.01).unwrap().delta
    let unclamped = CGFloat(tau * (1 - exp(-0.01 / tau)))
    try expectTrue(close(first.x, 3000 * unclamped, 0.001) && close(first.y, 4000 * unclamped, 0.001))
}

private extension Optional {
    func unwrap(file: StaticString = #filePath, line: UInt = #line) throws -> Wrapped {
        guard let self else { throw RegressionFailure(message: "\(file):\(line): unexpected nil") }
        return self
    }
}

/// A saved password reaches the lock screen as the real keys a US keyboard would press.
func testUSKeys() throws {
    let keys = { (s: String) in s.map { Keymap.usKey(for: $0).map { "\($0.code)\($0.shift ? "⇧" : "")" } ?? "-" } }
    try expectEqual(keys("aZ1!"), ["0", "6⇧", "18", "18⇧"])
    try expectEqual(keys(" -_@?"), ["49", "27", "27⇧", "19⇧", "44⇧"])
    try expectEqual(keys("`~\\|\"'é"), ["50", "50⇧", "42", "42⇧", "39⇧", "39", "-"])
}

/// Switch app keeps the Mac's app switcher up: ⌘ down and Tab, Tab again for each tap, ⌘ up to pick, and a hardware
/// keyboard's modifiers stay out of it and are held again after.
func testAppSwitcher() throws {
    let cmd = Keymap.command
    let sends = { (m: [Msg]) in m.map { "\($0.t) \($0.k!) \($0.down.map { $0 ? "down" : "up" } ?? "") \($0.f!)" } }
    var s = Keymap.AppSwitcher()
    try expectEqual(s.close().count, 0)   // nothing up: nothing to let go
    try expectEqual(sends(s.next()), ["flags 55  \(cmd)", "key 48 down \(cmd)", "key 48 up \(cmd)"])
    try expectEqual(s.isOpen, true)
    try expectEqual(sends(s.next()), ["key 48 down \(cmd)", "key 48 up \(cmd)"])
    try expectEqual(sends(s.close()), ["flags 55  0"])
    try expectEqual(s.isOpen, false)
    // ⇧ held on a hardware keyboard: up while it's open, down again after
    try expectEqual(sends(s.next(held: [0x38])), ["flags 56  0", "flags 55  \(cmd)", "key 48 down \(cmd)", "key 48 up \(cmd)"])
    try expectEqual(sends(s.close()), ["flags 55  0", "flags 56  \(Keymap.shift)"])
}

/// A shortcut sent on its own (Switch app's ⌘⇥) is one complete press of exactly that shortcut, whatever a hardware
/// keyboard holds, and leaves the Mac's modifiers as that keyboard has them.
func testShortcut() throws {
    let cmd = Keymap.command
    let sends = { (m: [Msg]) in m.map { "\($0.t) \($0.k!) \($0.down.map { $0 ? "down" : "up" } ?? "") \($0.f!)" } }
    let cmdTab = { (held: [Int], caps: Bool) in Keymap.shortcut(Keymap.tab, modifiers: [Keymap.leftCommand], held: held, capsLock: caps) }

    // nothing held: ⌘ down, Tab down and up with ⌘ only, ⌘ up (so no app switcher stays up)
    try expectEqual(sends(cmdTab([], false)), ["flags 55  \(cmd)", "key 48 down \(cmd)", "key 48 up \(cmd)", "flags 55  0"])

    // ⇧ and ⌥ held, caps lock on: they're let go of around it, and pressed again after; caps lock stays as it is
    let caps = Keymap.capsLock
    try expectEqual(sends(cmdTab([0x38, 0x3A], true)), [
        "flags 58  \(caps | Keymap.shift)", "flags 56  \(caps)",   // ⌥ up, then ⇧ up
        "flags 55  \(caps | cmd)",
        "key 48 down \(caps | cmd)", "key 48 up \(caps | cmd)",
        "flags 55  \(caps)",
        "flags 56  \(caps | Keymap.shift)", "flags 58  \(caps | Keymap.shift | Keymap.option)",   // held again
    ])
    // whatever's held (⌘ itself included): Tab carries exactly ⌘, every modifier pressed is let go, and only what's
    // held ends held
    for held in [[], [0x3B], [0x37], [0x37, 0x3E], [0x38, 0x3A, 0x37]] {
        let m = cmdTab(held, false)
        try expectEqual(m.filter { $0.t == "key" }.map(\.f!), [cmd, cmd])
        try expectEqual(m.filter { $0.t == "key" }.map(\.down!), [true, false])
        let heldFlags = held.reduce(UInt64(0)) { $0 | Keymap.modifierFlag($1)! }
        try expectEqual(m.last?.f, heldFlags)
        var down: [Int: Int] = [:]
        for f in m where f.t == "flags" {
            down[f.k!, default: 0] += f.f! & Keymap.modifierFlag(f.k!)! != 0 ? 1 : -1
        }
        try expectEqual(down.filter { $0.value != 0 }.keys.sorted(), [])   // each modifier as often up as down
    }
}

/// Three fingers swiped across a Desktop do what they do on a Mac's trackpad, as the Mac's ⌃ arrow shortcuts: the
/// desktop the fingers pull into view, Mission Control upwards, the app's windows downwards; once it's clear which.
func testDesktopSwipe() throws {
    try expectEqual(Keymap.desktopKey(swiped: CGPoint(x: -80, y: 5)), 0x7C)    // fingers left: the desktop to the right, ⌃→
    try expectEqual(Keymap.desktopKey(swiped: CGPoint(x: 80, y: -10)), 0x7B)   // fingers right: the one to the left, ⌃←
    try expectEqual(Keymap.desktopKey(swiped: CGPoint(x: 10, y: -70)), 0x7E)   // up: Mission Control, ⌃↑
    try expectEqual(Keymap.desktopKey(swiped: CGPoint(x: 0, y: 90)), 0x7D)     // down: the app's windows, ⌃↓
    try expectNil(Keymap.desktopKey(swiped: CGPoint(x: -40, y: 0)))            // not far enough yet
    try expectNil(Keymap.desktopKey(swiped: CGPoint(x: -70, y: 60)))           // nor clearly one way
    // ⌃→ as a Mac keyboard sends it: ⌃ down, → down and up (an arrow counts as keypad and fn), ⌃ up
    let next = Keymap.shortcut(0x7C, modifiers: [Keymap.leftControl])
    try expectEqual(next.map(\.t), ["flags", "key", "key", "flags"])
    try expectEqual(next.map { $0.f ?? 0 }, [Keymap.control, Keymap.control | Keymap.numericPad | Keymap.function,
                                             Keymap.control | Keymap.numericPad | Keymap.function, 0])
}

/// An iPhone as a trackpad: a slow finger moves the pointer point for point, a fast one several times as far, and
/// never more than that however fast.
func testTrackpad() throws {
    try expectEqual(Trackpad.gain(speed: 50), 1)
    try expectEqual(Trackpad.gain(speed: 700), 2.6)
    try expectEqual(Trackpad.gain(speed: 5000), 4.5)
    try expectEqual(Trackpad.move(CGPoint(x: 1, y: 0), in: 1.0 / 60), CGPoint(x: 1, y: 0))        // 60 points a second
    try expectEqual(Trackpad.move(CGPoint(x: 0, y: -14), in: 0.01), CGPoint(x: 0, y: -14 * 4.5))   // 1400: the most
    try expectEqual(Trackpad.move(CGPoint(x: 3, y: 4), in: 0), Trackpad.move(CGPoint(x: 3, y: 4), in: 1.0 / 240))   // no time between: as a frame apart
}

/// The iPhone keyboard's strip of shortcuts: the Mac's own, four to a page with the next page's first key showing,
/// and it comes to rest on a page however it's let go.
func testShortcutStrip() throws {
    let keys = ShortcutStrip.keys
    var strip = keys.map(\.title)
    strip.insert("iPhone", at: ShortcutStrip.devicePasteIndex)
    try expectEqual(Array(strip.prefix(5)), ["Cut", "Copy", "Paste", "iPhone", "Undo"])
    try expectEqual(ShortcutStrip.Layout(width: 385, gap: 8).count, strip.count)
    try expectEqual(keys.prefix(4).map(\.code), [0x07, 0x08, 0x09, 0x06])
    try expectEqual(keys.prefix(4).allSatisfy { $0.flags == Keymap.command && $0.heldCode == nil }, true)
    try expectEqual(Set(keys.map { [$0.code, Int($0.flags)] }).count, keys.count)             // no shortcut twice
    let shots = keys.filter { $0.symbol == "camera.viewfinder" }                              // saved, and copied
    try expectEqual(shots.map(\.title), ["Save", "Copy"])
    try expectEqual(shots.map { [$0.code, $0.heldCode ?? -1] }, [[0x15, 0x14], [0x15, 0x14]])   // ⇧⌘4; held, ⇧⌘3
    try expectEqual(shots.map(\.flags), [Keymap.command | Keymap.shift, Keymap.command | Keymap.shift | Keymap.control])

    let l = ShortcutStrip.Layout(width: 385, gap: 8, count: 12)   // an iPhone 393 wide, from the left margin to the edge
    try expectEqual(l.keyWidth, 83.75)
    try expectEqual(l.x(ofKey: 4) - 385, -18)          // the fifth key shows by the peek
    try expectEqual(l.pages, 3)
    try expectEqual([0, 1, 2, 9].map { l.offset(page: $0) }, [0, 367, 716, 716])   // the last: its last key a gap from the end
    try expectEqual(l.x(ofKey: 11) + l.keyWidth - 716, 385 - 8)
    try expectEqual(l.page(letGoAt: 40, velocity: 0.8, from: 0), 1)      // a flick: the next page, however short
    try expectEqual(l.page(letGoAt: 900, velocity: 2, from: 2), 2)       // …but not past the last
    try expectEqual(l.page(letGoAt: 300, velocity: -0.8, from: 1), 0)
    try expectEqual(l.page(letGoAt: 150, velocity: 0, from: 0), 0)       // a slow drag: the nearest
    try expectEqual(l.page(letGoAt: 200, velocity: 0.1, from: 0), 1)
    try expectEqual(l.page(letGoAt: 600, velocity: 0, from: 1), 2)
    // a last page that isn't full: its keys end the strip, the ones before them filling it
    let odd = ShortcutStrip.Layout(width: 385, gap: 8, count: 13)
    try expectEqual(odd.pages, 4)
    try expectEqual([2, 3].map { odd.offset(page: $0) }, [734, 807.75])
    try expectEqual(odd.x(ofKey: 12) + odd.keyWidth - 807.75, 385 - 8)
    try expectEqual(odd.page(letGoAt: 740, velocity: 0.8, from: 2), 3)
    try expectEqual(odd.page(letGoAt: 760, velocity: 0, from: 3), 2)
}

/// The edit menu over the picture goes by the touch: a drag or a double tap likely selected something to cut or copy,
/// a touch and hold in place put the cursor where something may be pasted; each item is the Mac's own shortcut.
func testEditMenu() throws {
    let at = CGPoint(x: 100, y: 200)
    try expectEqual(EditMenu.afterHold(from: at, to: CGPoint(x: 104, y: 203)), .cursor)       // a finger never holds still
    try expectEqual(EditMenu.afterHold(from: at, to: CGPoint(x: 180, y: 200)), .selection)
    try expectEqual(EditMenu.items(.cursor), [.paste, .select, .selectAll])
    try expectEqual(EditMenu.items(.selection), [.cut, .copy, .paste, .delete, .selectAll])
    try expectEqual(EditMenu.items(.everything), [.cut, .copy, .paste, .delete])
    // ⌘X ⌘C ⌘V ⌘A by key position; Select is a double click instead
    try expectEqual([EditMenu.Item.cut, .copy, .paste, .selectAll].map(\.key), "xcva".map { Keymap.usKey(for: $0)?.code })
    try expectNil(EditMenu.Item.select.key)
    // Delete is the Delete key by itself, and the only one that goes without ⌘
    try expectEqual(EditMenu.Item.delete.key, 0x33)
    try expectEqual(EditMenu.items(.selection).filter(\.plain), [.delete])
    try expectEqual(Keymap.shortcut(0x33, modifiers: []).map { "\($0.t) \($0.f ?? 0)" }, ["key 0", "key 0"])
    // selecting brings the menu back to cut or copy; the rest end it
    try expectEqual(EditMenu.Item.select.next, .selection)
    try expectEqual(EditMenu.Item.selectAll.next, .everything)
    try expectNil(EditMenu.Item.copy.next)
    // Copy goes as ⌘ down, C down and up, ⌘ up, whatever a hardware keyboard holds
    let copy = Keymap.shortcut(EditMenu.Item.copy.key!, modifiers: [Keymap.leftCommand])
    try expectEqual(copy.map(\.t), ["flags", "key", "key", "flags"])
    try expectEqual(copy.map { $0.f ?? 0 }, [Keymap.command, Keymap.command, Keymap.command, 0])
    // the menu keeps clear of the line touched, and of all a drag went over
    try expectEqual(EditMenu.target(at), CGRect(x: 92, y: 186, width: 16, height: 28))
    try expectEqual(EditMenu.target(CGPoint(x: 300, y: 260), at), CGRect(x: 92, y: 186, width: 216, height: 88))
    // …and of a selection's old and new end, after a touch and hold moved it
    try expectEqual(EditMenu.target(EditMenu.target(at), movedTo: CGPoint(x: 300, y: 260)), CGRect(x: 92, y: 186, width: 216, height: 88))
}

