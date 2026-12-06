#!/bin/bash
# bin/omarchy-greeter-switch: leaves the account to preselect, then signs out
# through the logout command. A stand-in logout; nothing is signed out.
source "$(dirname "$0")/lib.sh"
calls=$TMP/calls
cat > "$TMP/logout" <<S
#!/bin/bash
echo "logout \$*" >> "$calls"
S
chmod +x "$TMP/logout"
me=$(id -un)
mkdir -p "$OMARCHY_GREETER_DATA/$me"
switch() { : > "$calls"; OMARCHY_GREETER_LOGOUT=$TMP/logout "$REPO/bin/omarchy-greeter-switch" "$@"; }

switch sam
equal "signs out once" "1" "$(grep -c '^logout' "$calls")"
check "names the account to preselect" grep -qE '^[0-9]+ sam$' "$OMARCHY_GREETER_DATA/$me/switch-to"
equal "private" "600" "$(stat -c %a "$OMARCHY_GREETER_DATA/$me/switch-to")"

switch
equal "a plain sign-out also signs out" "1" "$(grep -c '^logout' "$calls")"
check_not "and clears an earlier choice" test -e "$OMARCHY_GREETER_DATA/$me/switch-to"

switch '../../etc'
check_not "a bad name is not written" test -e "$OMARCHY_GREETER_DATA/$me/switch-to"

# Without the stand-in, the shared test setup refuses (never a real logout).
check_not "the default in tests refuses" "$REPO/bin/omarchy-greeter-switch" sam

finish
