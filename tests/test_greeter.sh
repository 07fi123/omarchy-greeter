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
  never-shows) exec sleep 30.0417 ;;
  # Up, then answering its IPC as \$TMP/answers says, line by line.
  stays) : > "$state/up"; echo \$\$ > "$TMP/hypr.pid"; exec sleep "\$(cat "$TMP/stay-for")" ;;
  dies) exit 1 ;;
esac
S
# hyprctl: our Hyprland's instance, and a "version" answer per line of
# \$TMP/answers (1 answers, 0 does not; none left: no answer).
cat > "$fake/hyprctl" <<S
#!/bin/bash
case \$1 in
  instances) echo "[{\"instance\":\"test\",\"pid\":\$(cat "$TMP/hypr.pid")}]" ;;
  version)
    [[ \$HYPRLAND_INSTANCE_SIGNATURE == test ]] || exit 1
    a=\$(head -n1 "$TMP/answers" 2>/dev/null); sed -i 1d "$TMP/answers" 2>/dev/null
    [[ \$a == 1 ]] ;;
  *) exit 1 ;;
esac
S
printf '#!/bin/bash\necho omarchy-own "$@"\n' > "$TMP/own"
chmod +x "$fake"/* "$TMP/own"
install -d -m 700 "$TMP/rt"
run() { echo "$1" > "$TMP/mode"; PATH=$fake:$PATH OMARCHY_GREETER_HYPRLAND=hypr OMARCHY_GREETER_UP_WAIT=1 \
  OMARCHY_GREETER_HYPRCTL=$fake/hyprctl OMARCHY_GREETER_ALIVE_EVERY=${ALIVE_EVERY:-0.2} \
  XDG_RUNTIME_DIR=$TMP/rt timeout 20 "$REPO/lib/greeter" "$TMP/own" alex 2>/dev/null; }
fails() { grep -c . "$state/failures" 2>/dev/null || echo 0; }

equal "a working run is ours" "" "$(run works)"
equal "and clears the count" "0" "$(fails)"
run shows-then-fails >/dev/null; run dies >/dev/null
equal "two failed runs are counted" "2" "$(fails)"
equal "still ours after two" "" "$(run works)"
run dies >/dev/null; run dies >/dev/null; run dies >/dev/null
equal "after three in two minutes: Omarchy's own" "omarchy-own alex" "$(run works)"
rm -f "$state/failures"

start=$(date +%s)
run never-shows >/dev/null
equal "never showing up counts as three" "3" "$(fails)"
check "and is ended, not waited on" test $(( $(date +%s) - start )) -lt 15
equal "so the next run is Omarchy's" "omarchy-own alex" "$(run works)"
rm -f "$state/failures"

chmod 500 "$state"
equal "a state folder it cannot write: Omarchy's" "omarchy-own alex" "$(run works)"
chmod 700 "$state"
rm -f "$share/greeter.lua"
equal "not installed: Omarchy's" "omarchy-own alex" "$(run works)"
: > "$share/greeter.lua"
equal "no XDG_RUNTIME_DIR: Omarchy's" "omarchy-own alex" "$(echo works > "$TMP/mode"; env -u XDG_RUNTIME_DIR PATH="$fake:$PATH" OMARCHY_GREETER_HYPRLAND=hypr OMARCHY_GREETER_UP_WAIT=1 "$REPO/lib/greeter" "$TMP/own" alex 2>/dev/null)"
check_not "and nothing made in /tmp" test -e "/tmp/omarchy-greeter-$(id -u)"
rm -f "$state/failures"
: > "$state/handover"
equal "Ctrl+Alt+Backspace: Omarchy's, once" "omarchy-own alex" "$(run works)"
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
# Frozen after showing up: it answered once, then stopped.
rm -f "$state/failures" "$state/handover"
echo 1 > "$TMP/answers"; echo 30 > "$TMP/stay-for"
start=$(date +%s)
equal "frozen: this run ends" "" "$(run stays)"
check "within seconds" test $(( $(date +%s) - start )) -lt 10
equal "and counts as three" "3" "$(fails)"
equal "so the next run is Omarchy's" "omarchy-own alex" "$(run works)"
rm -f "$state/failures"
# Never answered (no IPC): never taken for frozen.
: > "$TMP/answers"; echo 2 > "$TMP/stay-for"
run stays >/dev/null
equal "no IPC at all: left alone" "1" "$(fails)"
rm -f "$state/failures"
# Missing now and then (a suspend): fewer than three in a row is fine.
printf '%s\n' 1 0 0 1 0 0 1 1 1 1 1 1 1 1 1 1 > "$TMP/answers"; echo 2 > "$TMP/stay-for"
run stays >/dev/null
equal "two misses in a row: left alone" "1" "$(fails)"
check_not "nothing left running" pgrep -f "^sleep 30\.0417$"
rm -f "$state/failures"
# Hyprland ending (a session handed over) is not held up by the wait
# between checks. (Odd durations, so other programs' sleeps never count.)
: > "$TMP/answers"; echo 1 > "$TMP/stay-for"
start=$(date +%s)
ALIVE_EVERY=10.0417 run stays >/dev/null
check "an exit is followed at once, not after the check interval" test $(( $(date +%s) - start )) -lt 4
check_not "and no nap left running" pgrep -f "^sleep 10\.0417$"
rm -f "$state/failures"
finish
