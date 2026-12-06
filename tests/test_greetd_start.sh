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
chmod +x "$lib"/* "$TMP/greetd"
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
start() {
  env OMARCHY_GREETER_GREETD="$TMP/greetd" OMARCHY_GREETER_GREETD_STOCK="$TMP/config.toml" \
    OMARCHY_GREETER_RUN="$run" OMARCHY_GREETER_LIB="$lib" OMARCHY_GREETER_STATE="$TMP/state" \
    OMARCHY_GREETER_CONF_FILE="$TMP/conf" OMARCHY_GREETER_GREETD_RUNFILE="$TMP/greetd.run" \
    "$REPO/lib/greetd-start" "$@" 2>/dev/null
}
out=$run/greetd.toml

stock; : > "$TMP/conf"
equal "starts greetd with our copy" "greetd --config $out" "$(start)"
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
touch "$TMP/greetd.run"
start >/dev/null
check_not "never once greetd has run this boot" grep -q initial_session "$out"
rm -f "$TMP/greetd.run"
printf '\n[initial_session]\ncommand = "/x/login-session"\nuser = "%s"\n' "$me" >> "$TMP/config.toml"
start >/dev/null
equal "Omarchy's own autologin kept, ours not added" "1" "$(grep -c initial_session "$out")"
echo 'bad;name' > "$TMP/boot-user"; stock
start >/dev/null
check_not "an odd name from the check is ignored" grep -q initial_session "$out"
rm -f "$TMP/boot-user"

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
