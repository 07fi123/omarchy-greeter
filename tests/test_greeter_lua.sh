#!/bin/bash
# share/greeter.lua: what the login screen's compositor applies.
source "$(dirname "$0")/lib.sh"
lua=$(command -v lua5.4 || command -v lua) || { echo "  skipped: no lua"; finish; exit; }
fx=$TMP/fixtures
mkdir -p "$fx/.view/alex"
printf 'primary=DP-2\n' > "$fx/omarchy-greeter.conf"
mkdir -p "$fx/greeter" && echo alex > "$fx/greeter/last-user"
cat > "$fx/.view/alex/monitors" <<'M'
DP-1 3840x2160@120 0x0 1 0
DP-2 2560x1440@144 3840x0 1.25 1
eDP-1 2880x1800@120 0x0 1.5
tiny 320x200@60 0x0 1 0
huge 3840x2160@60 0x0 9 0
bad;name 1920x1080@60 0x0 1 0
M
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check "valid monitor applied" grep -qx 'monitor DP-1 3840x2160@120 0x0 1 0' <<<"$out"
check "rotation applied" grep -qx 'monitor DP-2 2560x1440@144 3840x0 1.25 1' <<<"$out"
check "older 5-field line still works" grep -qx 'monitor eDP-1 2880x1800@120 0x0 1.5 nil' <<<"$out"
check_not "too small refused" grep -q 'monitor tiny' <<<"$out"
check_not "absurd scale refused" grep -q 'monitor huge' <<<"$out"
check_not "odd name refused" grep -q 'bad;name' <<<"$out"
check "primary focus wired up" grep -qx 'on monitor.added' <<<"$out"
check "Ctrl+Alt+Backspace hands over" grep -q "^bind CTRL + ALT + BACKSPACE exec : > .*/handover; hyprctl dispatch" <<<"$out"
check_not "no Lua errors" grep -q 'skipped' <<<"$out"
check "starts our login screen" grep -q '^exec quickshell --path /usr/share/omarchy-greeter/greeter/shell.qml' <<<"$out"

# Screens off after screen_off seconds without typing (default 120); a key
# press starts the count again.
idle() { sed -n '/^at /p;/^dpms /p' <<<"$out" | paste -sd' '; }
equal "off after two minutes, again after a key press" "at 119 at 121 dpms disable at 200 at 330 dpms disable" "$(idle)"
printf 'primary=DP-2\nscreen_off=0\n' > "$fx/omarchy-greeter.conf"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check_not "screen_off=0: never off" grep -q '^dpms' <<<"$out"
printf 'primary=DP-2\nscreen_off=300\n' > "$fx/omarchy-greeter.conf"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
equal "screen_off=300: not yet" "at 119 at 121 at 200 at 330" "$(idle)"
printf 'primary=DP-2\n' > "$fx/omarchy-greeter.conf"

# Only the root-checked copy is read, never the account's own folder.
mkdir -p "$fx/alex" && cp "$fx/.view/alex/monitors" "$fx/alex/monitors" && rm "$fx/.view/alex/monitors"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check_not "account folder ignored" grep -q '^monitor' <<<"$out"

# More than 16 lines: the rest is ignored.
for i in $(seq 1 20); do echo "M$i 1920x1080@60 0x0 1 0"; done > "$fx/.view/alex/monitors"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
equal "at most 16 monitors" "16" "$(grep -c '^monitor' <<<"$out")"

# A missing state file or view: still loads, applies nothing.
rm -f "$fx/greeter/last-user"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check_not "no last user: no monitors" grep -q '^monitor' <<<"$out"
echo '../../etc' > "$fx/greeter/last-user"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check_not "an odd last user is ignored" grep -q '^monitor' <<<"$out"
check_not "and no errors" grep -q 'skipped' <<<"$out"

# A dot in the account name is a real account, and its view is read.
mkdir -p "$fx/.view/sam.rivera"
echo 'DP-3 1920x1080@60 0x0 1 0' > "$fx/.view/sam.rivera/monitors"
echo 'sam.rivera' > "$fx/greeter/last-user"
out=$("$lua" "$REPO/tests/greeter_lua_harness.lua" "$REPO" "$fx" 2>&1)
check "a dotted account's monitors are read" grep -qx 'monitor DP-3 1920x1080@60 0x0 1 0' <<<"$out"
finish
