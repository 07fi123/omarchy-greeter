#!/bin/bash
# omarchy-greeter.install: upgrading from SDDM takes our boot-pass lines out
# of a copy of SDDM's PAM file, and nothing else. Stand-in systemctl.
source "$(dirname "$0")/lib.sh"
# Paths set before sourcing, so nothing in it ever points at the real system.
export OMARCHY_GREETER_SDDM_PAM=$TMP/sddm
# shellcheck source=omarchy-greeter.install
source "$REPO/omarchy-greeter.install"
systemctl() { echo "systemctl $*" >> "$TMP/calls"; }
OLD_FILES=("$TMP/old-selected")
touch "$TMP/old-selected"
OLD_USER_LINKS=("$TMP/guard-link")
touch "$TMP/guard-link"
cat > "$SDDM_PAM" <<'PAM'
#%PAM-1.0
auth        [success=done default=ignore] pam_exec.so quiet /usr/lib/omarchy-greeter/boot-unlock-auth
auth        include     system-login
account     include     system-login
session     include     system-login
session     optional    pam_exec.so quiet /usr/lib/omarchy-greeter/boot-unlock-auth
PAM

remove_sddm_leftovers
check_not "boot-pass lines gone" grep -q boot-unlock-auth "$SDDM_PAM"
equal "everything else kept" "4" "$(grep -c . "$SDDM_PAM")"
check "old units disabled" grep -q 'disable --now omarchy-greeter-boot-unlock.service' "$TMP/calls"
check_not "old files removed" test -e "$TMP/old-selected"

rm -f "$SDDM_PAM"
check "no SDDM PAM file: fine" remove_sddm_leftovers
# 1.x boot-pass lists become their first account on upgrade.
echo 'boot_unlock=alice,bob' > "$OMARCHY_GREETER_CONF_FILE"
vercmp() { echo -1; }
for_each_account() { echo "each $*" >> "$TMP/calls"; }
post_upgrade 2.0.0 1.1.2 >/dev/null 2>&1
equal "a 1.x list keeps its first account" "boot_unlock=alice" "$(cat "$OMARCHY_GREETER_CONF_FILE")"
check_not "the old guard's enablement link removed" test -e "$TMP/guard-link"
finish
