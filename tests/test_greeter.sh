#!/bin/bash
# lib/greeter: when Omarchy's own login screen runs instead of ours. Stand-ins
# for Hyprland, Quickshell and the journal; Omarchy's command is a stand-in too.
source "$(dirname "$0")/lib.sh"
fake=$TMP/bin state=$OMARCHY_GREETER_STATE share=$OMARCHY_GREETER_SHARE
mkdir -p "$fake" "$state" "$share/greeter"
: > "$share/greeter/shell.qml"; : > "$share/greeter.lua"
printf '#!/bin/bash\nexit 0\n' > "$fake/quickshell"
# systemd-cat [--identifier=x] cmd...: run it, nothing into the real journal.
printf '#!/bin/bash\nshift\nexec "$@"\n' > "$fake/systemd-cat"
# The stand-in Hyprland does what $TMP/mode says.
cat > "$fake/hypr" <<S
#!/bin/bash
case \$(cat "$TMP/mode") in
  works) : > "$state/up"; : > "$state/launched" ;;
  shows-then-fails) : > "$state/up" ;;
  never-shows) exec sleep 30 ;;
  dies) exit 1 ;;
esac
S
printf '#!/bin/bash\necho omarchy-own "$@"\n' > "$TMP/own"
chmod +x "$fake"/* "$TMP/own"
install -d -m 700 "$TMP/rt"
run() { echo "$1" > "$TMP/mode"; PATH=$fake:$PATH OMARCHY_GREETER_HYPRLAND=hypr OMARCHY_GREETER_UP_WAIT=1 \
  XDG_RUNTIME_DIR=$TMP/rt timeout 20 "$REPO/lib/greeter" "$TMP/own" brandon 2>/dev/null; }
fails() { grep -c . "$state/failures" 2>/dev/null || echo 0; }

equal "a working run is ours" "" "$(run works)"
equal "and clears the count" "0" "$(fails)"
run shows-then-fails >/dev/null; run dies >/dev/null
equal "two failed runs are counted" "2" "$(fails)"
equal "still ours after two" "" "$(run works)"
run dies >/dev/null; run dies >/dev/null; run dies >/dev/null
equal "after three in two minutes: Omarchy's own" "omarchy-own brandon" "$(run works)"
rm -f "$state/failures"

start=$(date +%s)
run never-shows >/dev/null
equal "never showing up counts as three" "3" "$(fails)"
check "and is ended, not waited on" test $(( $(date +%s) - start )) -lt 15
equal "so the next run is Omarchy's" "omarchy-own brandon" "$(run works)"
rm -f "$state/failures"

chmod 500 "$state"
equal "a state folder it cannot write: Omarchy's" "omarchy-own brandon" "$(run works)"
chmod 700 "$state"
rm -f "$share/greeter.lua"
equal "not installed: Omarchy's" "omarchy-own brandon" "$(run works)"
: > "$share/greeter.lua"
equal "no XDG_RUNTIME_DIR: Omarchy's" "omarchy-own brandon" "$(echo works > "$TMP/mode"; env -u XDG_RUNTIME_DIR PATH="$fake:$PATH" OMARCHY_GREETER_HYPRLAND=hypr OMARCHY_GREETER_UP_WAIT=1 "$REPO/lib/greeter" "$TMP/own" brandon 2>/dev/null)"
check_not "and nothing made in /tmp" test -e "/tmp/omarchy-greeter-$(id -u)"
rm -f "$state/failures"
: > "$state/handover"
equal "Ctrl+Alt+Backspace: Omarchy's, once" "omarchy-own brandon" "$(run works)"
equal "and ours again after" "" "$(run works)"
# The account selected first, from greetd-start's hints (in $OMARCHY_GREETER_RUN).
hints=$OMARCHY_GREETER_RUN; mkdir -p "$hints"
rm -f "$state/failures" "$state/last-user"
echo alice > "$hints/default-user"
run works >/dev/null
equal "no one yet: Omarchy's account" "alice" "$(cat "$state/last-user")"
echo bob > "$state/last-user"
run works >/dev/null
equal "then whoever signed in last" "bob" "$(cat "$state/last-user")"
sleep 1.1; echo carol > "$hints/signed-in"
run works >/dev/null
equal "a boot sign-in counts" "carol" "$(cat "$state/last-user")"
sleep 1.1; echo dave > "$state/last-user"
run works >/dev/null
equal "once: a later sign-in here wins" "dave" "$(cat "$state/last-user")"
rm -f "$state/last-user" "$hints/signed-in"; echo 'x;rm -rf /' > "$hints/default-user"
run works >/dev/null
check_not "an odd hint is ignored" test -e "$state/last-user"
rm -f "$hints/default-user"
finish
