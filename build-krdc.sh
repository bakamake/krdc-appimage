#!/usr/bin/env bash
set -euo pipefail

output_dir=$(cd -- "$(dirname -- "$0")" && pwd)
tools="$output_dir/../Anylinux-AppImages/useful-tools"
work=$(mktemp -d /tmp/krdc-appimage.XXXXXXXX)

cleanup() {
	rm -rf -- "$work"
}
trap cleanup EXIT

git clone https://invent.kde.org/network/krdc.git "$work/src"
src="$work/src"

cp -- "$tools/quick-sharun.sh" "$work/quick-sharun"
cp -- "$tools/get-debloated-pkgs.sh" "$work/get-debloated-pkgs.sh"
chmod +x "$work/quick-sharun"

cat > "$work/build-in-archbox.sh" <<'BUILD'
#!/usr/bin/env bash
set -euo pipefail
work=$1
src=$2
# ~/.pixi/bin/find is fd, which breaks quick-sharun
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:$PATH

sudo -n pacman -S --needed --noconfirm \
	cmake ninja gcc pkgconf git gettext desktop-file-utils appstream shared-mime-info \
	extra-cmake-modules \
	qt6-base qt6-svg qt6-wayland qtkeychain-qt6 \
	kconfig kcmutils kdnssd knotifyconfig knotifications kbookmarks kiconthemes \
	kxmlgui kcompletion kcoreaddons kwidgetsaddons kwindowsystem ki18n kio kcrash \
	kguiaddons kstatusnotifieritem solid kconfigwidgets libkscreen \
	freerdp libvncserver libssh spice-gtk spice-protocol glib2 krb5 \
	breeze-icons qt6ct kvantum lxqt-qtplugin

# debloated mesa must be installed after any pacman -S
sudo -n sh "$work/get-debloated-pkgs.sh" --add-mesa --prefer-nano

cmake -S "$src" -B "$work/build" -G Ninja \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_INSTALL_PREFIX=/usr \
	-DBUILD_TESTING=OFF \
	-DWITH_VNC=ON \
	-DWITH_RDP=ON \
	-DWITH_SPICE=ON
cmake --build "$work/build" -j"$(nproc)"
sudo -n cmake --install "$work/build"

echo "=== INSTALLED KRDC PLUGINS & LIBS ==="
grep -E '(/bin/krdc|libkrdccore|/plugins/krdc|krdc\.desktop|krdc\.svg|krdc\.notifyrc|krdc\.kcfg)' "$work/build/install_manifest.txt" || true

version=$(git -C "$src" describe --tags --always)
version=${version#v}
mkdir -p "$work/pkg"
cd "$work/pkg"
export APPDIR="$work/pkg/AppDir"
export OUTPATH="$work/pkg"
export VERSION="$version"
export OUTNAME="KRDC-${version}-x86_64.AppImage"
export DESKTOP=/usr/share/applications/org.kde.krdc.desktop
export ICON=/usr/share/icons/hicolor/scalable/apps/krdc.svg
export DEPLOY_QT=1
export DEPLOY_KF=1

extra_paths=()
for p in \
	/usr/lib/qt6/plugins/krdc \
	/usr/lib/freerdp3 \
	/usr/share/knotifications6/krdc.notifyrc \
	/usr/share/config.kcfg/krdc.kcfg \
	/usr/share/icons/breeze \
	/usr/share/icons/breeze-dark; do
	[ -e "$p" ] && extra_paths+=("$p")
done

"$work/quick-sharun" /usr/bin/krdc "${extra_paths[@]}"
"$work/quick-sharun" --make-appimage
"$work/quick-sharun" --test "$OUTPATH/$OUTNAME"
test -s "$OUTPATH/$OUTNAME"

# remove what cmake installed into archbox
if [ -f "$work/build/install_manifest.txt" ]; then
	while IFS= read -r f; do
		if [ -f "$f" ]; then sudo -n rm -f -- "$f"; fi
	done < "$work/build/install_manifest.txt"
fi
BUILD

distrobox enter archbox -- bash "$work/build-in-archbox.sh" "$work" "$src"

image=$(basename -- "$work"/pkg/*.AppImage)
mv -- "$work/pkg/$image" "$output_dir/$image"
chmod +x "$output_dir/$image"
sha256sum "$output_dir/$image"
printf '打包完成：%s\n' "$output_dir/$image"
