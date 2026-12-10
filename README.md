# omarchy-greeter

A multi-user login screen and lock screen for [Omarchy](https://omarchy.org). For computers that more than one person uses, or one person with separate accounts (work and personal, say).

- **Works like Windows.** Your account in the middle, every account on the machine in the bottom-left, Sleep, Restart and Shut down in the bottom-right. The lock screen is the same screen: you sign back in right there, or pick another account to switch user. One account is signed in at a time (greetd, Omarchy's login manager), so switching signs you out first, after your own password, and opens the login screen with the other account selected.
- **Each account looks like its own desktop.** The login screen shows the selected account's Omarchy background, blurred (video too, if you allow it), and colors itself from that account's theme. Switching accounts wipes to the next background with the same reveal the desktop uses.
- **Sized like the desktop.** Each account's monitor scale and Omarchy font size carry over to the login screen.
- **Keyboard friendly.** Tab moves through the password box, the accounts and the power buttons, with a clear focus ring; Up and Down pick accounts.
- **One monitor.** Optionally show the login and lock screens on one monitor only and keep the rest black.
- **One password at boot (optional).** On an encrypted disk, the disk password can also sign one account straight in, so you type one password instead of two (see [security](#one-password-at-boot)).
- **Remembers who signed in last** and selects that account first.
- **Never locks you out.** If the login screen does not come up, freezes, fails three times, or is turned off, greetd shows Omarchy's own login screen instead. <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Backspace</kbd> on it does the same, once. If the graphics cannot start at all (a graphics driver updated but not yet loaded, until you restart), a text sign-in on the console comes up instead of a blank screen.
- **Fingerprint friendly.** If signing in also takes a fingerprint, the login screen says so ("Place your finger on the fingerprint reader") instead of waiting silently.
- **Your keyboard layouts.** With more than one console layout, a layout button next to the power buttons switches between them, as on Omarchy's own login screen.
- **Settings in the Omarchy menu**, under **Setup > Login & Lock**, plus an `omarchy-greeter` command for the same and for managing accounts.

![The lock screen: the locked account in the middle with its password box, every account bottom-left, Sleep, Restart and Shut down bottom-right, over the account's blurred Tokyo Night background](docs/screenshots/lock.jpg)

| Tokyo Night account | Gruvbox account |
|---|---|
| ![Login screen for an account with the Tokyo Night theme](docs/screenshots/login-alex.jpg) | ![Login screen for an account with the Gruvbox theme](docs/screenshots/login-jordan.jpg) |

![Picking accounts on the login screen with the arrow keys: each account brings its own blurred background and theme colors (Tokyo Night, Catppuccin Latte, Gruvbox)](docs/screenshots/switching.gif)

The pictures use demo accounts and Omarchy's stock themes (`scripts/screenshots` makes them, headless, without touching the desktop; the menu picture is taken by hand).

<img src="docs/screenshots/menu.png" alt="Setup > Login & Lock in the Omarchy menu" width="276" align="right">

## Requirements

- Omarchy 4.6 or newer (Hyprland with the Lua config, the Quickshell desktop, greetd, the uwsm session). These are all Omarchy defaults. For Omarchy 4.5 and SDDM, use omarchy-greeter 1.1.2.
- An Arch-based Omarchy install (it is packaged with `makepkg`).

## Install

From the latest [release](https://github.com/BrandonDedolph/omarchy-greeter/releases/latest):

```bash
curl -fsSL https://github.com/BrandonDedolph/omarchy-greeter/releases/latest/download/install.sh | bash
```

It downloads the package, checks its signature against the project's release key, and installs it with `pacman` (it asks for your password). Nothing is installed if the signature does not match. The release key's fingerprint is `SHA256:FUHW/eAyg1oZyYLBpEp072NR5u15Z3heo2QpCmxi2fY`; to check it yourself, see [SECURITY.md](SECURITY.md#release-signing). You can read [the script](scripts/install.sh) first, or build from source instead: `git clone https://github.com/BrandonDedolph/omarchy-greeter.git && cd omarchy-greeter && makepkg -si`.

(An AUR package will follow once AUR account registration reopens.)

Installing adds **Setup > Login & Lock** to every account's Omarchy menu right away. Then reboot once: greetd picks up the new login screen when it starts. At your next login the package:

- publishes your look for the login screen;
- switches you to the multi-user lock screen.

Every other account gets the same at its own first login. The login screen reads every account's look at boot, so an account shows its own theme even when it is not signed in (a brand-new account shows the default look until its first login).

To pick the monitor for the login and lock forms, open **Setup > Login & Lock > Monitor > This One** on the monitor you want, or run `omarchy-greeter monitor focused`.

## Updates

omarchy-greeter updates itself when you run `omarchy update`: at the end, Omarchy runs omarchy-greeter's update hook, which installs a newer release if there is one. Every release is signed, and the update is installed only if its signature matches the release key the installed version ships with. What changed in each version is in [CHANGELOG.md](CHANGELOG.md), and on the [releases page](https://github.com/BrandonDedolph/omarchy-greeter/releases).

```bash
omarchy-greeter update --check     # is there a newer release?
omarchy-greeter update             # install it now
omarchy-greeter auto-update off    # leave updates to you
```

An update takes effect at your next login (a change to how greetd starts the login screen, at the next reboot). The one exception is when Omarchy itself changed its lock screen in the same update: then the multi-user lock is rebuilt right away, while `omarchy update` is restarting the desktop anyway.

## Adding another person

From the Omarchy menu: **Setup > Login & Lock > Accounts > Add**. Or in a terminal:

```bash
omarchy-greeter user add
```

It asks for the account name, the name to show on the login screen, whether the account should be an admin, and a password. The new account starts from Omarchy's defaults (`/etc/skel`), and Omarchy finishes setting it up at its first login. To sign in as it, log out (or lock your screen with <kbd>Super</kbd>+<kbd>Ctrl</kbd>+<kbd>L</kbd>, pick it bottom-left and confirm with your password, which signs you out), then pick it on the login screen.

## Admin rights

An admin can use `sudo`, install software and change system settings. Each admin is asked for **their own** password in system dialogs, not for the first admin's.

```bash
omarchy-greeter user list                 # every account and whether it is an admin
omarchy-greeter user admin alex on        # give alex admin rights
omarchy-greeter user admin alex off       # take them away
```

Or from the menu: **Setup > Login & Lock > Accounts > Admin**. Changes take effect at that account's next login. The last remaining admin cannot be removed, so the computer always has one.

## Settings

Every feature can be switched on or off. Machine-wide settings ask for an admin password; personal ones affect only your account.

| Setting | Menu (Setup > Login & Lock) | Command | Scope | Default |
|---|---|---|---|---|
| This login screen, or Omarchy's own | Login Screen | `omarchy-greeter login-screen [on\|off]` | machine | on (from the next reboot) |
| Monitor for the login and lock forms | Monitor | `omarchy-greeter monitor [focused\|all\|<name>]` | machine | all monitors |
| One password at boot, for your account | Boot Login | `omarchy-greeter boot-pass [on\|off] [account]` | machine | off |
| Video backgrounds on the login screen | Video Login | `omarchy-greeter video [on\|off]` | machine | off |
| Login screen turns the displays off after | | `omarchy-greeter screen-off <seconds>` (0: never) | machine | 120 seconds |
| Multi-user lock screen | User Lock | `omarchy-greeter lock [on\|off]` | you | on |
| Your look on the login screen | My Look | `omarchy-greeter publish [on\|off]` | you | on |
| Updates with `omarchy update` | | `omarchy-greeter auto-update [on\|off]` | you | on |
| The menu entries | (remove them) | `omarchy-greeter menu [install\|remove]` | you | on |

`omarchy-greeter status` shows them all. The machine-wide settings live in `/etc/omarchy-greeter.conf`.

With **My Look** off, the login screen shows the default look for your account. With **User Lock** off, you get Omarchy's own lock screen back.

## Remove

```bash
sudo pacman -R omarchy-greeter
```

This puts back Omarchy's login screen (from the next reboot) and, for every account, Omarchy's lock screen (from its next login). It also removes the menu entries and the update hook, and deletes the published looks in `/var/lib/omarchy-greeter`. If the login screen ever misbehaves, switch to a text console (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>F3</kbd>), log in, and run `sudo omarchy-greeter login-screen off` and reboot (or remove the package).

## One password at boot

With Omarchy's full-disk encryption you type the disk password at boot and then an account password. With this on for an account, a disk password typed at boot signs that account straight in to its desktop, once, using greetd's own automatic sign-in:

- only for the one account an admin turned it on for (`omarchy-greeter boot-pass on` turns it on for yours). Anyone who knows the disk password gets that desktop, so on a shared computer turn it on only for the account of whoever owns the disk password;
- only if `/` is on LUKS with no TPM or FIDO2 token and no key file (on the kernel command line, in `/etc/crypttab.initramfs`, in `/etc/cryptsetup-keys.d` or bundled into the initramfs), so a typed passphrase was the only way the disk could have opened;
- only when Omarchy does not already sign someone in automatically (`omarchy system login`);
- only on a fresh boot (not a soft-reboot), within 5 minutes of the kernel starting, and only once: greetd's first start of the boot. After signing out, the login screen asks for passwords as usual.

The outcome is logged with greetd's (`journalctl -u greetd`), and `omarchy-greeter status` says why it did or did not apply. This is the trust Omarchy's own encrypted-disk autologin places in the disk password, made conditional on the password really having been typed. Turn it off with `omarchy-greeter boot-pass off`.

## How it works

- **The login screen** is a Quickshell screen (`greeter/`, sharing its form with the lock screen in `theme/`) that greetd runs as its `greeter` user under Hyprland (`share/greeter.lua`), as Omarchy runs its own. A drop-in for `greetd.service` starts greetd through `lib/greetd-start`, which makes a copy of Omarchy's `/etc/greetd/config.toml` in `/run` with our login screen in it; Omarchy's file is never edited, so `omarchy system login` keeps working. The greeter user cannot read home folders, so each account publishes its look (a screen-sized still of its background, theme colors, font size, monitor layout, avatar from `~/.face`) to its own private folder, `/var/lib/omarchy-greeter/<account>/`. This happens from a systemd user unit whenever the theme, background, monitors or font change, and at boot for every account (`omarchy-greeter-sync`).
- **Omarchy's own login screen is the fallback.** `lib/greeter` runs Omarchy's login screen instead of ours when ours failed three times in two minutes, did not put its form on screen within 25 seconds, stopped answering later (Hyprland's IPC, checked every 10 seconds; three misses in a row), cannot keep count, or <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Backspace</kbd> was pressed on it (a Hyprland binding, so it works even when the screen itself is stuck); `lib/greetd-start` starts greetd exactly as Omarchy set it up when greetd restarted three times in a minute, when `login_screen=no`, or when anything about Omarchy's configuration is unexpected. When greetd starts again within a minute of falling back to Omarchy's login screen (signing out never restarts greetd), that failed as well, so the graphics themselves are not coming up: `lib/greetd-start` then starts `lib/text-login`, greetd's text sign-in (agreety) on the console in text mode, which opens the account's shell, before systemd would give up on greetd (five starts in 30 seconds) and leave no login screen at all.
- **The login screen only reads checked copies.** The login screen receives every password, so it never opens an account's own files. A root service (`publish-view`) checks each published file (only regular files of a capped size, text matched against what is expected, display sizes parsed and rebuilt), re-encodes images as an unprivileged user, and copies the result into `/var/lib/omarchy-greeter/.view/`, readable only by the greeter group. One account cannot freeze, crash or read files through the login screen another account uses. Video backgrounds are the exception, which is why they are off by default: when allowed, a video is repackaged as an unprivileged user, but the login screen still decodes the account's video stream.
- **The login screen's compositor** uses the same monitor modes as the last account's desktop and stays in SDR, so moving between them needs no mode change.
- **The lock screen** is Omarchy's own lock plugin, cloned into `~/.config/omarchy/plugins/<account>.lock` and patched (`lib/patch-lock.py`): Omarchy's lock logic (password checks, fingerprint, idle blanking) stays as it is apart from a few small additions (the primary monitor, the account list, switching user, the power buttons), and the layout is ours (`lock/GreeterLockView.qml`, sharing the login screen's form in `theme/`). The clone is rebuilt from Omarchy's current lock before the desktop starts whenever Omarchy's lock or the patch changes, so Omarchy's lock fixes keep arriving. If our layout fails to load, Omarchy's own layout shows instead; if an Omarchy update ever changes the lock so much that the patch no longer fits, or the patched lock does not start, you get Omarchy's own lock and a notification. You are never left unlocked.
- **The account selected first** is the last one to sign in, through this login screen or an automatic sign-in at boot; before anyone has, the account Omarchy's own login screen is for. `lib/greetd-start` (root) leaves hints in `/run/omarchy-greeter`, and `lib/greeter` (the greeter user) keeps the choice in its own folder, so root never writes where the login screen can.
- **Backgrounds are blurred once**, when an account publishes a new one, not on every frame; that keeps the screens free of banding and seams.
- **Switching user signs out.** Picking another account on the lock screen asks for the locked account's own password (Omarchy's lock PAM service, so failed tries count toward the same lockout), then signs out the way Omarchy's menu does (`omarchy-greeter-sign-out`), leaving the chosen account for the login screen to select. So nobody else at your locked screen can sign you out this way (Restart and Shut down there work without a password, as on Omarchy's own lock screen, and close your apps too).

## Development

Test the login screen without logging out, in demo mode (demo accounts, nothing is signed in) inside a nested or headless compositor rather than over your own desktop:

```bash
OMARCHY_GREETER_DEMO="alex:Alex Rivera,sam:Sam Chen" OMARCHY_GREETER_VIEW=/path/to/sample-looks \
  QML_XHR_ALLOW_FILE_READ=1 quickshell --path greeter/shell.qml
```

Copy `theme/*.qml` next to `greeter/*.qml` first (the package installs them together). Sample looks are a folder per account with `background.jpg`, `colors.toml`, `display.json`.

`scripts/screenshots` remakes the README pictures that way from demo accounts (Omarchy's stock themes, never a real account): the login screens in a headless sway, the lock screen off-screen.

`make check` runs the static checks (bash syntax, shellcheck, QML and Lua syntax) and `make test` the tests, which run in temporary folders with stand-ins for root and Omarchy, so they never touch the real system (`tests/safe-env` points every command with real effects at a refusing stand-in). Both run on every push, and weekly against Omarchy's latest lock screen, so an Omarchy change that breaks the patch shows up before users hit it. Set `OMARCHY_LOCK_SOURCES=/path/to/omarchy/shell/plugins/lock` to also test the patch against another copy of the lock.

To release a version (maintainers): write what changed under `## Unreleased` in [CHANGELOG.md](CHANGELOG.md), then `scripts/release 1.1.0`. The release notes are that section (the release refuses to go out without it). It checks the tree, builds the package from a clean export, signs it with the release key (an SSH key, `keys/allowed_signers`), tags `v1.1.0` and creates the GitHub release with the package, its signature and `install.sh`. Installed copies pick it up at their next `omarchy update`.

## Security

To report a vulnerability, see [SECURITY.md](SECURITY.md). Please do not open a public issue for it.

## License

MIT
