# Hither

Bring any window from your other Mac hither.

Hither streams individual app windows from one Mac to another. The app keeps running where it is; its window shows
up on this Mac as a real Mac window, with its own Dock icon, Cmd-Tab entry, Spaces, full screen and trackpad
swipes. Two Macs on one desk start to feel like one.

It's a developer project: you build it yourself with the Command Line Tools. No accounts, no cloud, only your
local network.

## What it does

- **Native windows.** Each remote app gets a small proxy app on this Mac (`Cursor · mini`), so it behaves like any
  other app: Dock, Cmd-Tab, Spaces, full screen, Mission Control.
- **Launch anything over there.** Spotlight finds every app on the other Mac (`Xcode · mini`), and the menu bar icon
  lists its open windows and recent apps.
- **Menus come along.** The remote app's menu bar is mirrored in the proxy.
- **New windows follow.** Cmd-N, File › New Window or opening a project over there opens here too.
- **Sound.** Each app's audio plays from its own proxy.
- **Fast.** Hardware H.264 or HEVC (4:2:2 for sharper colour), about 35–45 ms from keypress to picture on a home
  network. Hidden windows are paused and background windows are throttled.
- **Both directions.** Every Mac runs the same app: it shares its own windows and shows the other Mac's.
- **Whole desktop.** Desktop, at the top of each Mac's section, streams its whole screen the same smooth way:
  menu bar, Dock and every window. You can unlock a locked Mac from there too. Its toolbar picks how:
  **Adaptive** gives the other Mac's screen exactly this window's size (Retina on a Retina screen), so it
  shows 1:1; resize the window and it re-fits when you let go. That Mac makes a virtual display just the window's
  size, which its monitor mirrors until you're done (private macOS API): with Keep Screen Dark on nobody sees
  that, without it the monitor shows that desktop, scaled to fit. **Native** leaves its resolution
  alone: zoom out, 1:1 and in (⌃⌥⌘−, ⌃⌥⌘0, ⌃⌥⌘=) or fit (⌃⌥⌘9), and when it's bigger than the window, the picture
  follows the pointer: where it is across the window is where it is across that screen.
- **Sharp text.** While its screen is dark, the other Mac switches to its roomiest Retina mode as long as you're
  viewing its windows on a Retina screen, so they're captured at 2x (a Native Desktop leaves it as it is).
- **Stays awake while you use it.** A Mac you're using from another device keeps its display awake, so it
  doesn't turn off and lock under you after a few minutes without input. It sleeps and locks as usual once you
  disconnect (or five minutes after you hide its windows). **Keep Awake While Connected**, in that Mac's menu,
  turns this off, for a Mac on battery that should rather sleep.
- **Keep Screen Dark.** While you use a Mac from here, its own monitors show black, so whoever sits near it
  doesn't see what you're doing. Two minutes after you close its last window, it locks and the monitors come
  back showing the lock screen. **Lock** locks it right away.
- **Clipboard, when you ask.** **Send Clipboard** puts what you copied here on the other Mac's clipboard;
  **Get Clipboard** brings theirs back. Nothing moves until you choose it. Text, rich text and images, up to 8 MB.
  Files and folders copied in Finder go too, at any size: they land in Downloads and on the clipboard, ready to
  paste anywhere. While they move, the menu bar shows **↓51%** (↑ when sending); the menu shows the file, speed,
  time left and **Cancel**, and a notification says when it's done (click it to show the files).
- **Screen Sharing.** The menu still hands off to macOS Screen Sharing when you want it.

## Requirements

- Two Macs on the same local network, macOS 14 or later (built and used on Apple silicon, macOS 27).
- Swift from the Command Line Tools: `xcode-select --install`. Xcode isn't needed.

## Install

On each Mac, from a clone of this repo:

```bash
scripts/install.sh
```

Or install on the other Mac from this one over SSH: `scripts/install.sh other-mac.local`.

The script builds `Hither.app` into `~/Applications` and starts it. It signs with a self-signed identity it creates
in its own keychain (`~/Library/Keychains/hither-signing.keychain-db`), so macOS keeps Hither's permissions
across rebuilds.

On first launch, macOS asks for three permissions for **Hither**. Grant them on both Macs:

- **Screen & System Audio Recording**, to capture windows and their sound
- **Accessibility**, to type, click, resize and read menus
- **Local Network**, to find and reach the other Mac

## Pair

1. Click Hither's menu bar icon and choose **Pair with <other Mac>…**
2. Both Macs show a 6-digit code. Check they match, then click **Pair** on both.

Pairing is mutual, so both Macs can open each other's windows. Tick **Settings › Open at Login** on both, and you're done.

A Mac on another network (over [Tailscale](https://tailscale.com)) doesn't show up nearby: choose **Settings › Pair with Mac at
Address…** and type its Tailscale name or IP. You'll need to click Pair on that Mac's screen too, so have Screen
Sharing open. Pair as many Macs as you like; each gets its own section in the menu: its Desktop, its open windows, Recent,
and a submenu named after it with Clipboard, Keep Screen Dark, Keep Awake While Connected, Lock, Video Codec, Screen Share and Unpair.

## Use

- Pick a window or app from the menu bar icon, or type an app's name in Spotlight (`Safari · mini`).
- Cmd-H and Cmd-M hide or minimise the window on this Mac. Ctrl-Cmd-F makes it full screen here. Every other key
  goes to the app.
- Ctrl-Option-Cmd-C in a remote window sends your clipboard there; Ctrl-Option-Cmd-V gets theirs. Both are also at
  the bottom of the window's Edit menu, and in the Mac's submenu of the menu bar icon.
- **Video Codec** in the Mac's submenu switches every window between H.264, HEVC and HEVC 4:2:2.

## iPhone and iPad

`iOS/Hither.xcodeproj` is a viewer for iPhone and iPad. It shares nothing; it shows your Macs' windows, or their
whole Desktops, full screen, as sessions you switch between. The Mac sizes a window to fit the viewer and puts it back
when you leave.

- Open `iOS/Hither.xcodeproj` in Xcode. Select your team under Signing & Capabilities, select the connected iPhone
  or iPad as the run destination, and run the Hither scheme. Enable Developer Mode on the device if prompted.
- **Pair:** the Mac shows up under Nearby Macs. Tap it, check both screens show the same code, and click Pair on
  the Mac too. A Mac on another network (over Tailscale): **Pair with Mac at Address…** in the ⋯ menu, and type its
  Tailscale name or IP; Hither keeps the address it answered on as a way back. Paired iPhones and iPads get their
  own **Unpair** item under **Settings** in the Mac's menu.
- **Each Mac** has its Desktop, its open windows and All Apps (apps you opened lately first), and a ⋯ menu beside
  its name: Send and Get Clipboard, Send Files, Keep Screen Dark, Keep Awake While Connected, Lock, Video Codec (H.264 or HEVC, for every
  window that Mac sends) and Unpair. Keep Screen Dark works as on a Mac: the Mac's own monitors show black while you
  use it from here, and it locks 2 minutes after its last session closes or hangs up.
- **Touch:** tap to click (tap again quickly for a double click), two-finger tap to right-click, drag to scroll
  (flick and it glides on; touch to stop it), touch and hold then drag to select or move things.
- **Cut, copy, paste:** after you select text (double-tap a word, triple-tap a line, or touch and hold then drag)
  the edit menu shows there, as on an iPad: Cut, Copy, Paste, Delete, Select All. Touch and hold in one place for
  Paste, Select and Select All. They are the Mac's own ⌘X ⌘C ⌘V ⌘A and Delete key, on the Mac's clipboard; touch
  anywhere else and the menu goes away.
- **Adjust a selection:** while its menu shows, touch and hold again, anywhere, and drag: the selection's end moves
  to your finger and follows it (a Shift-drag on the Mac), the end it started from stays. Tap once first to start
  a new selection instead.
- **Mouse and trackpad** on an iPad: point, click, secondary-click, drag and scroll as on a Mac. A trackpad's
  scroll glides on after the fingers lift.
- **Next session:** on a hardware keyboard, hold Control and Option and tap Tab to cycle through open Hither
  sessions from a Desktop or an individual window. This does the same thing as the swap button on the iPhone.
- **Typing:** the keyboard button types into the window. The bar above the keyboard has esc, tab, arrows and
  ⌃ ⌥ ⌘ ⇧, which apply to the next key or tap (⌘ then S saves). A hardware keyboard sends Mac keys, shortcuts
  included, except the ones iPadOS keeps for itself (⌘Tab, ⌘Space, ⌘H, Globe shortcuts). For those, ⌥ stands in
  for ⌘: ⌥Tab is the Mac's ⌘Tab on a Desktop (hold ⌥ and press Tab again for the next app; on a window it shows
  the next session open on the iPad), ⌥Space its ⌘Space and ⌥H its ⌘H. The keyboard's mic key
  dictates into the window; as dictation revises its words, so does the Mac's text, back to the last tap or key
  that moved the cursor.
- **Desktop:** pinch or drag with two fingers to zoom and move around (or Fit, Actual Size, Zoom In and Out in the
  🔍 menu); with a pointer, the zoomed picture follows it. That never changes the Mac. The same menu sets the Mac's
  screen: **Native** (the default) keeps its resolution; **Adaptive** has it take exactly this screen's size,
  with Keep Screen Dark on or off, and its windows rearrange to fit. **Adaptive Size** gives the Mac more room in the
  same view, smaller: Default (1:1), More Space (1.25×, the default) or Most Space (1.5×).
- **Window size:** Actual Size maps one Mac point to one viewer point when the window fits. More Space fits more
  in with smaller text.
- **Sessions:** each Desktop or window you open is a session with its own connection, and several can be open at
  once, on the same Mac or different ones. The Sessions button (with how many are open) lists them: tap one to
  switch to it, with its zoom where you left it. It also opens more of this Mac (its Desktop, open windows, recent
  apps) as sessions of their own, and Home opens anything else; what's open stays open. Opening something already
  open goes to its session. Close (✕) closes only this session and shows the one you had before it, or Home. Home
  lists what's open, with Close (swipe) and Close All. When the app opens a new window because of what you did (⌘N,
  a link), it's shown as a session of its own; closing it goes back. Unpairing a Mac closes its sessions.
- **Hidden sessions** stay connected but send nothing: the Mac stops encoding them. Sound plays from one session:
  the one on screen you used last, in the window you're using (with two side by side, the one you tapped into).
  After 5 minutes hidden, a session hangs up (Home says Suspended) and reconnects when you open it, where you left
  it. Sending the app to the background hangs up every session at once; coming back reconnects what's on screen. A Mac with Keep Screen Dark on locks 2 minutes after its last session hangs up or closes, so a forgotten
  hidden session delays that by up to 5 minutes, not forever.
- **iPad windows:** Hither can have several windows (Split View, Stage Manager), each showing a session of its own;
  touch and hold a session or anything to open in Home for **Open in New Window**. A session is in one window at a
  time: opening it from another brings its window forward. Closing a window closes the session it showed.
- **Menus:** the menu bar button shows the app's menus, read from the Mac when you open them.
- **Switch app:** on a Desktop, the ⌘⇥ button shows the Mac's app switcher, as holding ⌘ and pressing Tab does: tap
  it again for the next app, or tap an app in it. It switches to the one picked two seconds after your last tap.
- **An iPhone as the iPad's keyboard:** on the iPhone, Home › Use as a Keyboard: its own keyboard (with its
  languages, dictation and swipe typing) and, filling the rest of the screen, big esc, tab, Delete, Return, ⌃ ⌥ ⌘ ⇧,
  arrows, and a strip of shortcuts. The first four are Cut, Copy, Paste and a clipboard marked **iPhone**.
  Swipe sideways for Undo, Redo, Select All, Find,
  Save, then two Screenshot keys (drag an area; touch and hold the key for the whole screen): Save puts it in a
  file on the Mac, Copy on the Mac's clipboard. Then Spotlight, Close and ⌘` (the app's next window). On the iPad, Home shows **Pair with iPhone's Keyboard** the first time: check
  both show the same code. From then on the iPad connects to it by itself whenever the iPhone shows its keyboard
  and Hither is in front on both, on the same Wi-Fi or the iPhone's Personal Hotspot. What's typed goes into the
  session you're using on the iPad, whichever Mac and window that is; the Macs take no part. A modifier tapped on
  the iPhone latches for the next key there or the next tap on the iPad (⇧ then a tap extends a selection), or
  hold it for several. It works the other way round too, and between two iPads.
  At the top of that screen, the dotted-underline button turns the iPhone's autocorrection on or off (on to start
  with: its corrections revise the Mac's text as dictation's do; off for commands and code), and with more than one
  session open on the iPad a swap button shows the next one there, round all of them. The ⌘⇥ key is the iPad's
  ⌘⇥ button: the Mac's app switcher, on a Desktop.
- **Paste from iPhone:** copy text, a link or an image, return to Keys, then tap the clipboard marked **iPhone**
  beside Paste. Hither sends the first item (up to 8 MB) to the Mac in the active session, replacing its clipboard,
  then presses ⌘V after the Mac confirms receipt. Switching sessions cancels the keystroke. The iPad doesn't
  read or write its own clipboard. Both devices need the updated app. The regular **Paste** key still sends
  ⌘V using whatever is already on the Mac.
- **…and its trackpad:** on that Keyboard screen, switch from Keys to **Trackpad** (put the keyboard away with the
  button at the top right and it has the whole screen). One finger moves a pointer the iPad draws over the picture,
  faster the faster you go; tap to click (twice quickly to double-click), two-finger tap to right-click, two fingers
  to scroll, touch and hold then move to drag, and on a Desktop three fingers swiped for the Mac's next desktop,
  Mission Control or the app's windows, as on the iPad itself. The arrow is the iPad's own, drawn where it last told the Mac its
  pointer is, so it moves at once but is always an arrow; it goes a few seconds after you stop, or when you touch
  the iPad.
- **Switch desktop:** on a Desktop, swipe left or right with three fingers for the Mac's next desktop (Space) that
  way, up for Mission Control, down for the front app's windows, as on a Mac's trackpad. They are the Mac's own
  ⌃← ⌃→ ⌃↑ ⌃↓, so they need those shortcuts on there (System Settings › Keyboard › Keyboard Shortcuts › Mission
  Control).
- **Clipboard and files:** Send Clipboard puts text, rich text or an image from here on the Mac (iOS asks once
  whether Hither may paste). Get Clipboard brings the Mac's back; files copied in Finder come too, into Files ›
  On My iPad (or iPhone) › Hither, with a button to share or save them elsewhere. Send Files puts files you pick in
  the Mac's Downloads and on its clipboard. Copies show progress and can be cancelled.
- **Controls:** the stream fills the screen, and the controls float over it as one round button in a corner. Tap it
  for keyboard, menus, sessions, size, ⋯ and Close; tap again to tuck them away. Drag it to move them to another
  corner. Opening and closing them never changes the stream's size.

## How it works

The host side captures each window with ScreenCaptureKit and encodes it with VideoToolbox on the media engine. The
client decodes it into a native window. Input goes back as keys, clicks, scrolls and gestures, and the host posts
them with CGEvent and Accessibility. Each remote app's proxy is an APFS clone of the Hither binary with its own
bundle name and icon, which is what gives it a Dock and Cmd-Tab identity. Proxies connect through a loopback relay in
the menu bar app, so only Hither itself needs Local Network access.

Control, input, menus, audio and the clipboard go over TCP 7420. A file copy gets a TCP 7420 connection of its own,
so a big one never waits behind a window's traffic or holds up its input. It runs at full speed, so windows may lag a
little while it does; Cancel is in the menu. Video goes over UDP 7421 when both ends support
it, so a lost packet costs one frame's repair instead of holding up every frame behind it. Each frame is split into
datagrams that fit Tailscale's MTU. The viewer asks again for any missing pieces, and when a frame can't be saved
in time it waits for a keyframe instead of showing a broken picture. The datagrams are sealed with ChaChaPoly
using a key that each TLS connection exports, so the pairing is still the only thing that lets a Mac in. If no
datagrams get through, or they stop for 3 s, video carries on over TCP. The iPhone and iPad app does the same.

Over UDP a Mac viewer uses H.264 with long-term references (LTR): the viewer confirms each frame it shows, and every
frame is built only on confirmed ones. So a lost frame spoils only itself; the next one decodes, with no repair to
wait for and no keyframe. (VideoToolbox's HEVC encoder doesn't support this, so over UDP the codec setting doesn't
apply; it does for TCP. The iPhone and iPad app asks for LTR only while the codec is H.264, so HEVC applies there
too; it never asks for HEVC 4:2:2.) Keys, clicks and scrolls also go over UDP, three copies each, and the host
applies each once and in order, whether its UDP or TCP copy arrives first.

## Security

- Paired Macs can fully control each other. Only pair your own Macs.
- Pairing works like Bluetooth numeric comparison: an X25519 key exchange, where each side commits to its random
  value before seeing the other's, and a code derived from both that you compare on the two screens. A machine
  in the middle can't make both codes match. The key never crosses the network.
- After pairing, every connection is TLS with that pre-shared key, so unpaired Macs can't connect.
- Pairings live in `~/.hither/pairings.json` (readable only by you). **Unpair** is in each Mac's submenu.

## Limitations

- Macs find each other with Bonjour on the same network. Elsewhere, pair by address over Tailscale; Hither then
  tries `<name>.local`, the Tailscale name, and the address it paired from, in turn.
- If the other Mac's firewall is on, allow incoming connections for Hither there (TCP 7420 and UDP 7421).
- Keys are sent as key codes, so both Macs should use the same keyboard layout.
- The mouse pointer's shape (I-beam, resize arrows) isn't mirrored.
- A locked Mac shows its lock screen in Desktop; type your password there. A window stream can't show it.
  macOS locks a Mac when a Screen Sharing session ends; to stop that, run
  `sudo defaults write /Library/Preferences/com.apple.RemoteManagement RestoreMachineState -bool NO`.
- Keep Screen Dark blacks out the picture, not the Mac: its own keyboard and mouse still work while you use it.
- iPhone and iPad sessions: a hidden one still holds its Mac window at this device's size, and the Mac still
  captures it (it only stops encoding), until it hangs up. Sessions aren't kept when iOS quits the app; a window it
  brings back opens at Home. Opening an app (rather than one of its windows) shows a session already open on any of
  its windows.
  It only covers the session on the monitors; another user can't log in there at the same time.
- Audio is captured before the host's volume control. Mute the host if you only want sound on this Mac.
- The clipboard only moves on Send or Get Clipboard, never by itself. Copied files skip symlinks and special files,
  and a copy that's cancelled or cut off leaves nothing behind.
  macOS may ask once whether Hither can read the clipboard; allow it in Privacy & Security › Paste from Other Apps.
- It isn't notarized, and it uses one private but widely used Accessibility call (`_AXUIElementGetWindow`) to match
  windows with their IDs.

## Troubleshooting

**The picture freezes, but typing still reaches the other Mac.** Usually the network is losing packets between
the two Macs. Over UDP, mild loss shows as a brief pause while missing pieces are sent again. Heavy loss (10% or
more) still stalls the picture, and over TCP any loss does, because TCP stops and waits for every lost packet.
Keystrokes are tiny, so they still get through. The host log (`/tmp/hither-host.log` on the other Mac) shows a
`stats` line every 5 s: `udp` or `tcp`, `0 fps` while the screen is changing, `delivery` times of several seconds,
and with UDP, the codec (`h264+ltr` when frames are built on confirmed ones), how many frames were `lost`, how many
datagrams were `resent`, and how much input arrived first over UDP or TCP (`input udp/tcp`).

To see how video copes with loss, set `HITHER_DROP=0.05` to drop 5% of video datagrams at random: on the host for
outgoing ones, or on the dev viewer (`HITHER_DROP=0.05 .build/release/hither <host> @desktop`) for incoming ones.

Over Tailscale between two networks, the cause can be a single bad route. Providers pick a route partly by the
connection's port numbers, so after a restart one Mac's connection can land on a lossy path while another Mac
reaching the same place is fine. To check, ping both of your Macs from the far one at the same time:

```sh
ping -c 60 -i 0.2 -q <this Mac's Tailscale IP> & ping -c 60 -i 0.2 -q <another Mac's Tailscale IP> & wait
```

If one shows real loss (10% or more) and the other doesn't, restart Tailscale on the far Mac. It gets new ports,
and with them a different route. With Tailscale from Homebrew that's `sudo brew services restart tailscale`; with
the Tailscale app, quit it and open it again. Nothing in Hither needs changing, and it reconnects by itself.

**A Mac in someone else's tailnet doesn't connect.** Its name may not resolve here. Pair by address (its Tailscale
IP) and Hither keeps that address as a fallback.

## Development

```bash
swift build
swift run hither-tests                   # window lifecycle and transport regression checks (no Xcode needed)
.build/debug/hither --selftest            # pairs with itself over loopback
.build/debug/hither mini.local --list     # a paired Mac's windows
.build/debug/hither mini.local Safari     # stream one window without the menu bar app
# Optional: leave an app window open on the paired host; checks missing IDs directly and through Hither's relay.
swift run hither-tests --remote mini.local com.apple.finder
```

Logs: `/tmp/hither.log` (menu bar app) and `/tmp/hither-host.log` (host). `HITHER_BITRATE` sets the video bitrate
(default 40 Mbps).

## Related

- [Transom](https://github.com/aydinmrnv/transom) streams Mac windows to a Windows PC.
- [Xpra](https://xpra.org) does per-window remoting on Linux.
- Parallels Coherence and VMware Unity do the same for virtual machines.

## License

MIT
