import Foundation

struct RegressionFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, file: StaticString = #filePath, line: UInt = #line) throws {
    guard actual == expected else { throw RegressionFailure(message: "\(file):\(line): expected \(expected), got \(actual)") }
}
func expectNil<T>(_ value: T?, file: StaticString = #filePath, line: UInt = #line) throws {
    guard value == nil else { throw RegressionFailure(message: "\(file):\(line): expected nil, got \(value!)") }
}
func expectTrue(_ value: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
    try expectEqual(value, true, file: file, line: line)
}
func expectFalse(_ value: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
    try expectEqual(value, false, file: file, line: line)
}

do {
    try testWindowPolicy()
    print("PASS window selection and overlay classification")
    try testWire()
    print("PASS terminal message delivery and connection closure")
    try testVideoRoundTrip()
    try testRemotePoint()
    print("PASS video packets decode (H.264, HEVC) and input follows the letterbox")
    try testViewerPairing()
    print("PASS iPhone pairs as a viewer")
    try testReach()
    print("PASS a Mac is reached by name, Tailscale name, then its paired address")
    try testFrameWindow()
    print("PASS frame window opens up over a long link and backs off when it fills")
    try testDisplayFit()
    try testDesktopHandoff()
    print("PASS headless Adaptive survives display replacement and returns to Native")
    print("PASS a dark display takes the mode the viewer's screen shows best")
    try testClip()
    try testClipChoosing()
    print("PASS a clipboard crosses the wire; screenshots go as PNG; Finder files are refused")
    try testKeymap()
    try testDesktopZoom()
    print("PASS iPad keyboards send Mac keys; Desktop zoom keeps the spot under the fingers, clicks follow")
    try testTyping()
    print("PASS on-screen typing and dictation revisions reach the Mac as just enough Deletes, one per character, then text")
    try testGlide()
    print("PASS a flick glides on by elapsed time, the same at any frame rate, and its momentum always ends once")
    try testShortcut()
    try testAppSwitcher()
    try testUSKeys()
    try testEditMenu()
    try testDesktopSwipe()
    try testTrackpad()
    try testShortcutStrip()
    print("PASS Switch app holds ⌘ so the Mac's app switcher shows, Tab per tap, and leaves what a hardware keyboard holds held; the edit menu offers Cut, Copy, Paste by the touch, as the Mac's shortcuts; three fingers swiped across a Desktop switch its desktops; an iPhone's trackpad speeds up with the finger, and its strip of shortcuts rests on a page of four")
    try testSessionTargets()
    try testSessionSelection()
    try testSessionLifecycle()
    try testSessionRouting()
    try testSessionFocus()
    try testAudioHandover()
    try testAudioStretch()
    print("PASS sessions: what's open is reused, one window each, Home keeps them, closing goes back; hidden ones hang up in time; sound and new windows go to the one in active use; a sound handover drops the last owner's; the sound buffer stretches over Wi-Fi spikes and comes back down")
    try testFiles()
    print("PASS Finder files cross on their own connection: folders, big files, safe names, nothing left half-done")
    try testSeal()
    try testFragments()
    try testIndependentFrames()
    try testInputOrder()
    try testLossyLink()
    try testVideoLink()
    print("PASS video datagrams: sealed, repaired after loss, independent with LTR; input over UDP applied once, in order")
    let arguments = CommandLine.arguments
    if arguments.count == 4, arguments[1] == "--remote" {
        try testMissingRemoteWindow(host: arguments[2], app: arguments[3], throughRelay: false)
        try testMissingRemoteWindow(host: arguments[2], app: arguments[3], throughRelay: true)
        print("PASS missing-window rejection and terminal delivery on paired host, direct and through relay")
    }
} catch {
    fputs("FAIL \(error)\n", stderr)
    exit(1)
}
