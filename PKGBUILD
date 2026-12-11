# Builds from this working tree: makepkg -si. scripts/release builds releases
# with it from a clean export of the tagged code (and writes aur/PKGBUILD,
# from a release tarball, for the AUR).
pkgname=omarchy-greeter
pkgver=2.0.2
pkgrel=1
pkgdesc="Multi-user Omarchy login screen that follows each user's background, theme and display scale"
url="https://github.com/BrandonDedolph/omarchy-greeter"
arch=(any)
license=(MIT)
# omarchy 4.6: greetd as the display manager, its login PAM service and session
# (greetd-agreety: the text sign-in when no login screen can start)
depends=('omarchy>=4.6' hyprland greetd greetd-agreety quickshell qt6-declarative qt6-multimedia imagemagick ffmpeg jq
         cryptsetup util-linux glib2 python gum polkit libnotify fontconfig sudo
         curl openssh libarchive pacman)
backup=(etc/omarchy-greeter.conf)
install=omarchy-greeter.install
source=()

package() {
  make -C "$startdir" DESTDIR="$pkgdir" install
}
