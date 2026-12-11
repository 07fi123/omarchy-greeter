# Changelog

What changed in each release, for the people using it. Newest first.

## Unreleased

- **No more blank screen when the graphics cannot start.** After an update
  that changes the graphics driver (NVIDIA's, say), signing out before
  restarting left the login screen and Omarchy's own unable to start, and
  then nothing at all on screen. Now a text sign-in comes up on the console
  instead: sign in and type `reboot`.
- **Account names with a dot work.** A name like `sam.rivera` was skipped
  everywhere: no folder under `/var/lib/omarchy-greeter`, so it never
  appeared on the login or lock screen even though `omarchy-greeter user
  list` showed it. Dots are allowed now; slashes and other unsafe characters
  are still refused.
- **Login Screen in the menu.** Setup > Login & Lock > Login Screen switches
  between this login screen and Omarchy's own (from the next reboot), and
  Login Screen and Video Login now say what changed in a notification.
- The README has a short clip of picking accounts, and covers what 2.0.x
  added.

## 2.0.2 (2026-12-06)

- **A login screen that freezes is replaced.** If Hyprland stops answering
  after the login screen is up, it is ended within about half a minute and
  Omarchy's own login screen comes up, as when it never shows at all.
- **What PAM says shows under the form**, such as "Place your finger on the
  fingerprint reader" when sign-in also takes a fingerprint, instead of a
  silent wait.

## 2.0.1 (2026-12-06)

- **Fixed:** `omarchy-greeter user list` and `user admin` could, rarely,
  report an admin account as not an admin.

## 2.0.0 (2026-12-06)

Omarchy 4.6 replaced SDDM with greetd and its own login screen for one
account. This version moves to greetd, so it needs Omarchy 4.6 (for Omarchy
4.5, stay on 1.1.2).

- **The multi-user login screen is back**, running in greetd the way
  Omarchy's own does, with every account, each in its own look. It keeps the
  boot splash's last picture up until it is ready, as Omarchy's does.
- **One account is signed in at a time.** Switching user on the lock screen
  now asks for your own password, signs you out (closing your apps), and
  opens the login screen with the other account selected, so nobody else at
  your locked screen can use it to sign you out.
- **Never locked out.** If this login screen fails three times, does not
  show up within 25 seconds, or greetd keeps restarting, Omarchy's own login
  screen comes up instead. `omarchy-greeter login-screen off` switches to
  Omarchy's for good; Omarchy's `/etc/greetd/config.toml` is never edited.
  If the screen shows up but will not let you in, Ctrl+Alt+Backspace brings
  up Omarchy's login screen for that one sign-in.
- **Keyboard layouts:** with more than one console layout, a layout button
  beside the power buttons switches the one the password is typed in.
- **One password at boot now signs you straight in.** After the disk
  password, the one account it is on for goes straight to its desktop
  (greetd's automatic sign-in), once per boot, with the same checks that the
  disk password was really typed. It now names one account.
- Gone with SDDM: "Signed in" on other accounts (only one can be),
  switching straight between running sessions with its "Welcome back" fade,
  locking a session sent to the background (the guard service), and the
  extra lines in SDDM's PAM file (removed on upgrade). The lock patch touches Omarchy's lock in six places
  instead of nine, so Omarchy's lock updates are less likely to need a new
  release.

## 1.1.2 (2026-12-06)

- **Fixed: the multi-user lock screen stopped loading on Omarchy 4.6.**
  Omarchy's lock gained a handler that ours repeated, so the shell refused
  the improved lock and the safety check put Omarchy's own lock back (form
  on every monitor, no switching user). Sessions stayed locked throughout.
- **Fixed: one password at boot stopped working** after an Omarchy update
  started including the keyboard layout file at startup. That file holds no
  key, so it no longer turns the feature off.

## 1.1.1 (2026-11-25)

- **Smooth switching between accounts.** Picking another account fades to
  black with "Switching to <name>", the monitors reset out of sight, and the
  lock screen fades in with "Welcome back" once the monitors have re-synced,
  ready for typing.
  Before, the old picture froze and jumped while the monitors re-synced. It
  works the same on any monitor.

## 1.1.0 (2026-11-25)

### Lock screen and login screen, like Windows

- **The lock screen is now where you sign back in.** It looks the same as
  the login screen: your account in the middle, every account in the
  bottom-left (with "Signed in" next to the ones that are), the computer's
  name top-left, and Sleep, Restart and Shut down bottom-right. Your session
  stays locked and running while someone else uses the computer.
- **Fast switching between signed-in accounts.** Picking an account that is
  already signed in goes straight to its own lock screen, in a moment
  instead of seconds. Picking one that is not signed in opens the login
  screen with it selected.
- **Type right away after switching back:** the password box has the
  keyboard as soon as your lock screen is back in front.
- **New look for the login screen:** the selected account centered, every
  account listed bottom-left, and your blurred wallpaper behind it.
- **Shows who is signed in** using the system's own session list, so it is
  always right (it used to miss accounts that were signed in).
- **The login screen appears in one step** instead of fading and re-sizing
  as it loads. Opened through "switch user", it shows up at once.
- **Clearer keyboard focus:** a bright ring shows what Tab has reached.
  Tab moves through the password box, the accounts and the power buttons.
  Enter or Space picks.
- **Password dots sit centered** in the password box.
- **The login screen turns the displays off** after 2 minutes without
  typing. Change it with `omarchy-greeter screen-off <seconds>` (0: never).
- If anything in the new lock screen fails to load, Omarchy's own lock
  screen shows instead, so you are never left unlocked.

### Behind the scenes

- **Faster return from the login screen:** Hyprland crashes when the login
  screen closes ([aquamarine #383](https://github.com/hyprwm/aquamarine/issues/383)),
  and saving a crash report for it delayed every login by about half a
  second. The login screen's compositor now skips that report.
- Your background is blurred once, when you change it, instead of on every
  screen draw. That fixes faint lines, rings and bands some screens showed.
- Releases are signed with one approval instead of one per file.

## 1.0.2 (2026-11-25)

- **Fixed:** faint rings and bands behind the login form on 4K screens.
- **Safer lock screen:** if the multi-user lock screen ever fails to start,
  Omarchy's own lock screen comes back automatically and you get a
  notification.
- **"Signed in" is now reliable:** it comes from the system's session list
  rather than a note each session leaves behind.

## 1.0.1 (2026-11-25)

- **Installing sets everything up at once:** the menu entries and the update
  hook appear for every account, without logging out first.
- **The installer works without a terminal,** asking for your password with
  the usual dialog.
- `omarchy-greeter --version`; `omarchy-greeter status` no longer lists the
  boot-password accounts twice.
- Settings files keep their permissions when rewritten.
- A security policy (SECURITY.md) for reporting problems privately.

## 1.0.0 (2026-11-25)

First release.

- **A login screen for every account on the machine** that follows each
  person's own Omarchy look: theme colors, background, font size and
  monitor layout.
- **A lock screen that knows about the other accounts:** see who else is
  signed in, and switch user without signing out.
- **One password at boot (optional):** after you type the disk password, the
  first login can skip the account password, for the accounts you choose.
- **Login and lock on one monitor** of your choice; the others stay black.
- **Settings in the Omarchy menu** (Setup > Login & Lock), or with the
  `omarchy-greeter` command: monitor, boot password, video backgrounds,
  your look on the login screen, adding accounts and admin rights.
- **Admin prompts ask each admin for their own password.**
- **Signed updates** through `omarchy update`.
