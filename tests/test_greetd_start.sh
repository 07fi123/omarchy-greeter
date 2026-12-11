#!/bin/bash
# lib/greetd-start: the greetd configuration it starts with, from a copy of
# Omarchy's. Stand-ins for greetd, the boot-pass check and our greeter.
source "$(dirname "$0")/lib.sh"
me=$(id -un)
lib=$TMP/lib run=$TMP/run
mkdir -p "$lib"
printf '#!/bin/bash\n' > "$lib/greeter"
printf '#!/bin/bash\ncat %q 2>/dev/null\n' "$TMP/boot-user" > "$lib/boot-pass-check"
printf '#!/bin/bash\necho "greetd $*"\n' > "$TMP/greetd"
# systemctl cat greetd.service, as $TMP/unit says.
printf '#!/bin/bash\ncat %q 2>/dev/null\n' "$TMP/unit" > "$TMP/systemctl"
# What `systemctl cat` prints here: greetd's unit, a commented Omarchy
# drop-in, and our real drop-in file (its comments included).
unit() {
  cat <<'U'
# /usr/lib/systemd/system/greetd.service
[Unit]
Description=Greeter daemon
# /etc/ comments like this one are not file headers

[Service]
Type=simple
ExecStart=greetd
Restart=always

# /etc/systemd/system/greetd.service.d/10-omarchy-wait-drm.conf
[Service]
# Wait for the real DRM driver to replace simpledrm before greetd starts.
ExecStartPre=-/usr/bin/omarchy-system-wait-drm

# /usr/lib/systemd/system/greetd.service.d/50-omarchy-greeter.conf
U
  cat "$REPO/systemd/system/greetd.service.d/50-omarchy-greeter.conf"
}
unit > "$TMP/unit"
chmod +x "$lib"/* "$TMP/greetd" "$TMP/systemctl"
stock() {
  cat > "$TMP/config.toml" <<T
# written by omarchy-system-login
[terminal]
vt = 1
text_mode = false

[general]
service = "omarchy-login"

[default_session]
command = "${1:-/usr/share/omarchy/default/splash/greeter $me}"
user = "$me"
T
}
# Each start is counted; most checks here are about a single start. A stand-in
# for agreety too (`true`), which CI does not have.
start() { rm -f "$run/starts" "$run/boot-pass-tried" "$run/fell-back"; again "$@"; }
again() {
  env OMARCHY_GREETER_SYSTEMCTL="$TMP/systemctl" OMARCHY_GREETER_GREETD="$TMP/greetd" OMARCHY_GREETER_AGREETY="${OMARCHY_GREETER_AGREETY:-true}" OMARCHY_GREETER_GREETD_STOCK="$TMP/config.toml" \
    OMARCHY_GREETER_RUN="$run" OMARCHY_GREETER_LIB="$lib" OMARCHY_GREETER_STATE="$TMP/state" \
    OMARCHY_GREETER_CONF_FILE="$TMP/conf" OMARCHY_GREETER_GREETD_RUNFILE="$TMP/greetd.run" \
    "$REPO/lib/greetd-start" "$@" 2>/dev/null
}
out=$run/greetd.toml

stock; : > "$TMP/conf"
equal "starts greetd with our copy" "greetd --config $out" "$(start)"
equal "hint: Omarchy's own account" "$me" "$(cat "$run/default-user")"
check_not "nothing written into the greeter's own folder" test -e "$TMP/state/last-user"
stock "/usr/share/omarchy/default/splash/greeter no-such-account-xyz"; start >/dev/null
check_not "no hint for an account that does not exist" test -e "$run/default-user"
stock "/usr/share/omarchy/default/splash/greeter"; start >/dev/null
check_not "no hint for Omarchy's command without an account" test -e "$run/default-user"
stock; start >/dev/null
check "our login screen, handed Omarchy's" grep -qx "command = \"$lib/greeter /usr/share/omarchy/default/splash/greeter $me\"" "$out"
check "Omarchy's PAM service kept" grep -qx 'service = "omarchy-login"' "$out"
check "Omarchy's VT kept" grep -qx 'vt = 1' "$out"
check "the greeter user kept" grep -qx "user = \"$me\"" "$out"
check_not "no boot pass when the check says no" grep -q initial_session "$out"
equal "state folder private" "700" "$(stat -c %a "$TMP/state")"
equal "greetd's own arguments passed on" "greetd --config $out --vt 2" "$(start --vt 2)"

echo "$me" > "$TMP/boot-user"
start >/dev/null
check "boot pass: one sign-in" grep -qx "user = \"$me\"" <(sed -n '/initial_session/,$p' "$out")
check "boot pass: our session command" grep -qx "command = \"$lib/login-session\"" "$out"
equal "boot pass: hint that it signed in" "$me" "$(cat "$run/signed-in")"
touch "$TMP/greetd.run"
start >/dev/null
check_not "never once greetd has run this boot" grep -q initial_session "$out"
rm -f "$TMP/greetd.run"
start >/dev/null; again >/dev/null
check_not "tried once per boot, even if greetd never wrote its runfile" grep -q initial_session "$out"
printf '\n[initial_session]\ncommand = "/x/login-session"\nuser = "%s"\n' "$me" >> "$TMP/config.toml"
rm -f "$run/signed-in"
start >/dev/null
equal "Omarchy's own autologin kept, ours not added" "1" "$(grep -c initial_session "$out")"
equal "Omarchy's autologin: hint that it signed in" "$me" "$(cat "$run/signed-in")"
echo 'bad;name' > "$TMP/boot-user"; stock
start >/dev/null
check_not "an odd name from the check is ignored" grep -q initial_session "$out"
check_not "and no hint for it" test -e "$run/signed-in"
rm -f "$TMP/boot-user"

# Restarting over and over: Omarchy's own, until a minute has passed.
rm -f "$run/starts"
again >/dev/null; again >/dev/null; again >/dev/null
equal "a fourth start within a minute is Omarchy's" "greetd " "$(again)"
# Omarchy's failed too: a text sign-in, before systemd gives up on greetd.
printf '#!/bin/bash\n' > "$lib/text-login"; chmod +x "$lib/text-login"
equal "a fifth start within a minute is ours, with the text sign-in" "greetd --config $out" "$(again)"
check "the text sign-in instead of any login screen" grep -qx "command = \"$lib/text-login\"" "$out"
check "Omarchy's PAM service kept for it" grep -qx 'service = "omarchy-login"' "$out"
check "Omarchy's VT kept for it" grep -qx 'vt = 1' "$out"
check "the VT in text mode for it" grep -qx 'text_mode = true' "$out"
check_not "Omarchy's text_mode = false dropped" grep -q 'text_mode = false' "$out"
equal "and it stays while greetd keeps restarting" "greetd --config $out" "$(again)"
equal "without agreety, Omarchy's own instead" "greetd " "$(OMARCHY_GREETER_AGREETY=no-such-agreety-xyz again)"
rm -f "$lib/text-login"
equal "without the text sign-in, Omarchy's own" "greetd " "$(again)"
printf '#!/bin/bash\n' > "$lib/text-login"; chmod +x "$lib/text-login"
equal "after a quiet minute, our login screen again" "greetd --config $out" "$(printf '%s\n' 1 2 3 4 5 > "$run/starts"; echo 5 > "$run/fell-back"; again)"
check "Omarchy's text_mode kept for ours" grep -qx 'text_mode = false' "$out"
check "our login screen in the copy again" grep -qx "command = \"$lib/greeter /usr/share/omarchy/default/splash/greeter $me\"" "$out"
# Failures slow enough to spread past a minute still reach the text sign-in:
# what counts is greetd starting again soon after Omarchy's own did.
now=$(date +%s)
printf '%s\n' $((now - 50)) $((now - 35)) $((now - 20)) > "$run/starts"; rm -f "$run/fell-back"
equal "slow failures: Omarchy's own" "greetd " "$(again)"
printf '%s\n' $((now - 35)) $((now - 20)) $((now - 5)) > "$run/starts"
equal "slow failures: then the text sign-in" "greetd --config $out" "$(again)"
check "slow failures: the text sign-in in the copy" grep -qx "command = \"$lib/text-login\"" "$out"
equal "an old fallback does not count" "greetd --config $out" "$(rm -f "$run/starts"; echo $((now - 120)) > "$run/fell-back"; again)"
check "an old fallback: our login screen" grep -qx "command = \"$lib/greeter /usr/share/omarchy/default/splash/greeter $me\"" "$out"
rm -f "$lib/text-login" "$run/fell-back"
equal "a start after that minute is ours again" "greetd --config $out" "$(printf '%s\n' 1 2 3 > "$run/starts"; again)"
equal "starts in the future (clock set back) do not count" "greetd --config $out" "$(printf '%s\n' 9999999999 9999999999 9999999999 > "$run/starts"; again)"

# Our own drop-in, comments and all, is never taken for Omarchy's command.
equal "with the real drop-in: ours" "greetd --config $out" "$(start)"
echo 'login_screen=no' > "$TMP/conf"
equal "turned off with the real drop-in: plain greetd, not ourselves" "greetd " "$(start)"
: > "$TMP/conf"

# Another part of greetd.service setting its own command: that one runs.
wrap() { unit > "$TMP/unit"; printf '\n# /etc/systemd/system/greetd.service.d/60-wrap.conf\n[Service]\nExecStart=\nExecStart=%s\n' "$1" >> "$TMP/unit"; }
wrap "$TMP/greetd wrapped"
equal "Omarchy's own command kept" "greetd wrapped" "$(start)"
wrap "-$TMP/greetd wrapped"
equal "a systemd prefix we cannot run as systemd would: ours" "greetd --config $out" "$(start)"
wrap "/usr/lib/omarchy-greeter/greetd-start --again"
equal "ourselves named again elsewhere: ours, never a loop" "greetd --config $out" "$(start)"
wrap "$TMP/no-such-wrapper"
equal "a command that cannot run: plain greetd" "greetd " "$(start)"
unit > "$TMP/unit"

# Anything unexpected: Omarchy's own login screen, and no copy left behind.
echo 'login_screen=no' > "$TMP/conf"
equal "turned off: greetd as Omarchy set it up" "greetd " "$(start)"
check_not "turned off: no copy left" test -e "$out"
: > "$TMP/conf"
stock '/usr/bin/greeter $(reboot)'
equal "odd characters in Omarchy's command" "greetd " "$(start)"
stock; rm -f "$lib/greeter"
equal "our greeter missing" "greetd " "$(start)"
finish
