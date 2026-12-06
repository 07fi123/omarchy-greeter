import QtQuick
// Stand-in for Quickshell's PamContext (tests/lock_harness): asks for one
// response; only the password "right" succeeds. Records what it was asked.
QtObject {
  property string config: ""
  property string user: ""
  property bool active: false
  property bool responseRequired: false
  property var asked: []
  signal completed(int result)
  signal error(int error)
  signal pamMessage()
  function start() {
    if (active) return false
    asked = asked.concat([config + ":" + user])
    active = true
    responseRequired = true
    return true
  }
  function respond(text) {
    responseRequired = false
    active = false
    completed(text === "right" ? 0 : 1)
  }
  function abort() { active = false; responseRequired = false }
}
