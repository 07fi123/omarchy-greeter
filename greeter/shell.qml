import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

// The omarchy-greeter login screen, as greetd runs it (lib/greeter, under
// Hyprland with greeter.lua). One process for every monitor: this holds what
// they share (the accounts, the selected one, signing in) and each monitor
// draws a LoginScreen. greetd checks the password through PAM and starts the
// session (lib/login-session).
//
// Demo mode, for screenshots and trying it out without greetd:
//   OMARCHY_GREETER_DEMO="alice:Alice Doe,bob" quickshell --path greeter/shell.qml
ShellRoot {
  id: greeter

  readonly property string stateDir: Quickshell.env("OMARCHY_GREETER_STATE") || "/var/lib/omarchy-greeter/greeter"
  readonly property string dataDir: Quickshell.env("OMARCHY_GREETER_VIEW") || "/var/lib/omarchy-greeter/.view"
  readonly property string settingsFile: Quickshell.env("OMARCHY_GREETER_CONF_FILE") || "/etc/omarchy-greeter.conf"
  readonly property string sessionCommand: Quickshell.env("OMARCHY_GREETER_SESSION") || "/usr/lib/omarchy-greeter/login-session"
  readonly property string demo: Quickshell.env("OMARCHY_GREETER_DEMO") || ""
  readonly property string demoHost: Quickshell.env("OMARCHY_GREETER_DEMO_HOST") || ""

  // ---- settings ------------------------------------------------------------

  FileView {
    id: settings
    path: greeter.settingsFile
    blockLoading: true
    printErrors: false
  }
  function setting(key) {
    var m = String(settings.text() || "").match(new RegExp("^\\s*" + key + "\\s*=\\s*(\\S*)", "m"))
    return m ? m[1] : ""
  }
  // Only this monitor shows the login form; the others stay black. Not
  // connected (or unset): every monitor shows it, so nobody is ever left
  // without a password field.
  readonly property string primaryOutput: setting("primary")
  readonly property bool primaryConnected: {
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) if (screens[i].name === primaryOutput) return true
    return false
  }
  function showsUi(screenName) {
    return primaryOutput === "" || !primaryConnected || screenName === primaryOutput
  }
  readonly property bool videoAllowed: setting("video") === "yes"

  FileView {
    id: hostFile
    path: "/etc/hostname"
    blockLoading: true
    printErrors: false
  }
  readonly property string hostName: demoHost || String(hostFile.text() || "").trim()

  // ---- accounts --------------------------------------------------------------

  // Every person's account: [{ name, realName }], from /etc/passwd as
  // login.defs counts them (UID_MIN..UID_MAX, a real shell).
  FileView {
    id: passwd
    path: "/etc/passwd"
    blockLoading: true
    printErrors: false
  }
  FileView {
    id: loginDefs
    path: "/etc/login.defs"
    blockLoading: true
    printErrors: false
  }
  readonly property var users: {
    if (demo) {
      return demo.split(",").map(function(entry) {
        var parts = entry.split(":")
        return { name: parts[0].trim(), realName: (parts[1] || "").trim() }
      }).filter(function(u) { return u.name !== "" })
    }
    var defs = String(loginDefs.text() || "")
    var min = Number((defs.match(/^\s*UID_MIN\s+(\d+)/m) || [])[1] || 1000)
    var max = Number((defs.match(/^\s*UID_MAX\s+(\d+)/m) || [])[1] || 60000)
    var list = []
    var lines = String(passwd.text() || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split(":")
      if (f.length < 7) continue
      var uid = Number(f[2])
      if (!(uid >= min && uid <= max)) continue
      if (/(nologin|false)$/.test(f[6])) continue
      if (!/^[a-z_][a-z0-9_.-]{0,31}$/.test(f[0])) continue
      list.push({ name: f[0], realName: f[4].split(",")[0] })
    }
    return list
  }

  // The selected account, shared by every monitor: the one a lock screen's
  // "Sign out and switch" asked for, else the last to sign in, else the first.
  property string selected: ""
  function select(name) {
    for (var i = 0; i < users.length; i++) {
      if (users[i].name === name) {
        selected = name
        return true
      }
    }
    return false
  }
  function step(delta) {
    if (users.length === 0) return
    var i = 0
    for (var j = 0; j < users.length; j++) if (users[j].name === selected) i = j
    selected = users[((i + delta) % users.length + users.length) % users.length].name
  }

  FileView {
    id: lastUserFile
    path: greeter.stateDir + "/last-user"
    blockLoading: true
    printErrors: false
  }
  readonly property real startedAt: Date.now()

  // A switch request (publish-view copies the account's own switch-to here),
  // used only when made moments before this screen opened.
  function requestedUser() {
    var best = "", bestStamp = 0
    for (var i = 0; i < users.length; i++) {
      var text = readFile(dataDir + "/" + users[i].name + "/switch-to").trim().split(" ")
      var stamp = Number(text[0])
      if (text.length !== 2 || !(stamp > 0)) continue
      // Signing out can take a while when apps are slow to close.
      if (stamp < startedAt / 1000 - 120 || stamp > Date.now() / 1000 + 2) continue
      if (stamp > bestStamp) { bestStamp = stamp; best = text[1] }
    }
    return best
  }

  function readFile(path) {
    var xhr = new XMLHttpRequest()
    try {
      xhr.open("GET", "file://" + path, false)
      xhr.send()
      return xhr.status === 200 || xhr.status === 0 ? String(xhr.responseText || "") : ""
    } catch (e) {
      return ""
    }
  }

  // Set once someone picks an account here; a late switch request then
  // leaves their choice alone.
  property bool picked: false

  Component.onCompleted: {
    // No account to offer (all of them outside login.defs' range, say):
    // exit, so lib/greeter counts a failure and Omarchy's own login screen
    // comes up instead of an empty form.
    if (users.length === 0 && !demo) {
      console.warn("omarchy-greeter: no accounts to show")
      quitSoon.start()
      return
    }
    if (!select(requestedUser()) && !select(String(lastUserFile.text() || "").trim()) && users.length > 0)
      selected = users[0].name
  }
  // A request can still be on its way when the screen opens.
  Timer {
    interval: 1500
    running: true
    onTriggered: { var name = greeter.requestedUser(); if (name && !greeter.picked) greeter.select(name) }
  }

  // From the event loop: a quit while the shell is still loading is lost.
  Timer {
    id: quitSoon
    interval: 0
    onTriggered: Qt.quit()
  }

  // Up: lib/greeter's watchdog ends a run whose login screen never appears.
  // Only once a monitor with the form has its window on screen, or there is
  // no monitor at all yet (nothing to draw on, but alive: the form shows
  // when one is connected); never with no accounts to show (that run should
  // end and count as a failure).
  property bool shown: false
  // With no monitor connected Qt lists one placeholder screen with no name.
  readonly property bool noMonitor: !Quickshell.screens.some(function(s) { return s.name !== "" })
  onShownChanged: if (shown && demo) console.log("omarchy-greeter: form on screen")
  Timer {
    interval: 300
    running: !greeter.demo && (greeter.shown || greeter.noMonitor) && greeter.users.length > 0
    onTriggered: markUp.running = true
  }
  Process {
    id: markUp
    command: ["sh", "-c", ': > "$1/up"', "sh", greeter.stateDir]
  }

  // ---- signing in ------------------------------------------------------------

  signal loginFailed()
  property bool authenticating: false
  property string pending: ""
  property string pendingUser: ""
  // What PAM says along the way without asking anything ("Place your finger
  // on the fingerprint reader", a module's error): shown under the form, so
  // a reader that is waiting for a finger is not a silent wait.
  property string authNote: ""
  property bool authNoteIsError: false

  function login(name, password) {
    if (authenticating || !name) return
    if (demo) { loginFailed(); return }
    authenticating = true
    authNote = ""
    pending = password
    pendingUser = name
    authTimeout.restart()
    Greetd.createSession(name)
  }

  // A note PAM gave stays after a refusal (an account locked after too many
  // tries, say), until the next try or another account is picked.
  function refuse() {
    pending = ""
    authenticating = false
    launching = false
    launchAnyway.stop()
    authTimeout.stop()
    loginFailed()
  }

  // Never stuck on "checking": greetd or PAM that stop answering free the
  // form again after a minute and a half (longer than a fingerprint reader
  // or a network account takes).
  Timer {
    id: authTimeout
    interval: 90000
    onTriggered: {
      console.warn("omarchy-greeter: no answer from greetd; trying again is possible")
      // A prompt that went unanswered ("Place your finger...") is over.
      greeter.authNote = ""
      Greetd.cancelSession()
      greeter.refuse()
    }
  }

  Connections {
    target: Greetd

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) {
        // Only during a sign-in: a late message must not sit under an idle form.
        if (!greeter.authenticating) return
        greeter.authNote = String(message || "").trim().slice(0, 200)
        greeter.authNoteIsError = !!error
        return
      }
      // PAM asks for the password once; anything after that (a new password
      // for an expired one, say) has no answer here.
      if (greeter.pending === "") {
        Greetd.cancelSession()
        greeter.refuse()
        return
      }
      Greetd.respond(greeter.pending)
      greeter.pending = ""
    }

    function onReadyToLaunch() {
      // Remember who signed in, for the monitor modes and the selection next
      // time; and tell lib/greeter this run worked.
      rememberUser.command = ["sh", "-c", 'printf "%s\\n" "$1" > "$2/last-user.tmp" && mv -f "$2/last-user.tmp" "$2/last-user"; : > "$2/launched"',
                              "sh", greeter.pendingUser, greeter.stateDir]
      rememberUser.running = true
      launchAnyway.restart()
    }

    function onAuthFailure(message) { greeter.refuse() }

    function onError(error) {
      console.warn("greetd:", error)
      if (!greeter.authenticating) return
      Greetd.cancelSession()
      greeter.refuse()
    }
  }

  // Launch once the state is written, or after a moment regardless: a slow
  // or failed write must never keep anyone from their desktop.
  property bool launching: false
  function launch() {
    if (launching) return
    launching = true
    authTimeout.stop()
    Greetd.launch([greeter.sessionCommand], [], true)
  }
  Process {
    id: rememberUser
    onExited: greeter.launch()
  }
  Timer {
    id: launchAnyway
    interval: 2000
    onTriggered: greeter.launch()
  }

  // ---- keyboard layouts ------------------------------------------------------

  // The layouts lib/greeter took from Omarchy's helper (the console's), as
  // Omarchy's own login screen offers them: the first is active at start, and
  // the layout button (shown with more than one) steps through them.
  readonly property var layoutNames: (Quickshell.env("OMARCHY_SPLASH_XKBLAYOUT") || "us").split(",")
  readonly property var layoutVariants: (Quickshell.env("OMARCHY_SPLASH_XKBVARIANT") || "").split(",")
  property int layoutIndex: 0
  readonly property string layoutLabel: {
    var name = layoutNames[layoutIndex] || "us"
    var shared = layoutNames.filter(function(n) { return n === name }).length > 1
    var variant = layoutVariants[layoutIndex] || ""
    return (shared && variant ? name + " " + variant : name).toUpperCase()
  }
  function nextLayout() {
    if (layoutNames.length < 2) return
    layoutIndex = (layoutIndex + 1) % layoutNames.length
    if (demo) return
    // A hyprctl command, not a dispatcher; the latest wins once one ends.
    switchLayout.command = ["hyprctl", "switchxkblayout", "all", String(layoutIndex)]
    switchLayout.running = true
  }
  Process { id: switchLayout }

  // ---- power -----------------------------------------------------------------

  function power(action) {
    var commands = { suspend: "suspend", reboot: "reboot", poweroff: "poweroff" }
    if (!commands[action] || demo) return
    Quickshell.execDetached(["systemctl", commands[action]])
  }

  // ---- the monitors ----------------------------------------------------------

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: window
      required property var modelData
      screen: modelData

      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      // The name Omarchy's splash hold waits for (greeter.lua).
      WlrLayershell.namespace: "omarchy-splash"
      WlrLayershell.keyboardFocus: greeter.showsUi(modelData.name) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      color: "#000000"

      // On screen at last: what lib/greeter's watchdog waits for. A binding,
      // so a change of primary monitor counts too; latched in greeter.shown.
      readonly property bool formShown: backingWindowVisible && greeter.showsUi(modelData.name)
      onFormShownChanged: if (formShown) greeter.shown = true
      Component.onCompleted: if (formShown) greeter.shown = true

      LoginScreen {
        anchors.fill: parent
        shell: greeter
        screenName: window.modelData.name
        pixelRatio: window.modelData.devicePixelRatio || 1
      }
    }
  }
}
