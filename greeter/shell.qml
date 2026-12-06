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
//   OMARCHY_GREETER_DEMO="alice:Alice Doe,bob" quickshell --path greeter/greeter.qml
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
      if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(f[0])) continue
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

  Component.onCompleted: {
    if (!select(requestedUser()) && !select(String(lastUserFile.text() || "").trim()) && users.length > 0)
      selected = users[0].name
  }
  // A request can still be on its way when the screen opens.
  Timer {
    interval: 1500
    running: true
    onTriggered: { var name = greeter.requestedUser(); if (name) greeter.select(name) }
  }

  // ---- signing in ------------------------------------------------------------

  signal loginFailed()
  property bool authenticating: false
  property string pending: ""
  property string pendingUser: ""

  function login(name, password) {
    if (authenticating || !name) return
    if (demo) { loginFailed(); return }
    authenticating = true
    pending = password
    pendingUser = name
    Greetd.createSession(name)
  }

  function refuse() {
    pending = ""
    authenticating = false
    loginFailed()
  }

  Connections {
    target: Greetd

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) return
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
    }

    function onAuthFailure(message) { greeter.refuse() }

    function onError(error) {
      console.warn("greetd:", error)
      greeter.refuse()
    }
  }

  Process {
    id: rememberUser
    onExited: Greetd.launch([greeter.sessionCommand], [], true)
  }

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

      LoginScreen {
        anchors.fill: parent
        shell: greeter
        screenName: window.modelData.name
        pixelRatio: window.modelData.devicePixelRatio || 1
      }
    }
  }
}
