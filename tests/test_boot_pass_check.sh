#!/bin/bash
# lib/boot-pass-check: prints an account only when everything allows it, and
# says why not. A stand-in systemctl; the disk checks read the real system
# (read-only), so here only the cases that stop before them are checked.
source "$(dirname "$0")/lib.sh"
me=$(id -un)
printf '#!/bin/bash\necho "${SOFT:-0}"\n' > "$TMP/systemctl"
chmod +x "$TMP/systemctl"
conf=$OMARCHY_GREETER_CONF_FILE
check_pass() { OMARCHY_GREETER_SYSTEMCTL=$TMP/systemctl "$REPO/lib/boot-pass-check" 2>/dev/null; }
status() { cat "$OMARCHY_GREETER_RUN/boot-unlock-status"; }

echo 'boot_unlock=no' > "$conf"
equal "off: nothing" "" "$(check_pass)"
check "off: says so" grep -q '^off: turned off' <(status)
echo "boot_unlock=$me,root" > "$conf"
equal "a list: nothing" "" "$(check_pass)"
check "a list: says greetd signs in one" grep -q 'only one' <(status)
echo 'boot_unlock=no-such-account-xyz' > "$conf"
equal "no such account: nothing" "" "$(check_pass)"
echo "boot_unlock=$me" > "$conf"
equal "after a soft-reboot: nothing" "" "$(SOFT=1 check_pass)"
check "soft-reboot: says so" grep -q 'soft-reboot' <(status)
# Past these, only a fresh boot of an encrypted disk with a typed password
# prints the account; this machine or CI is neither, as far as a test knows.
out=$(check_pass)
check "otherwise at most the one account" test -z "$out" -o "$out" = "$me"
finish
