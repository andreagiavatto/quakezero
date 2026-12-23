#!/bin/bash
# Installs a release build as a self-contained folder: <dest>/quakezero
# Never touches existing configs or an existing pak00.pk3.
set -euo pipefail

cd "$(dirname "$0")"

DEST="${1:-/Applications/QuakeZero}"
ARCH="${ARCH:-$(uname -m)}"
BUILD="build/release-darwin-${ARCH}"
SDL3="${SDL3_DYLIB:-sdl3-local/lib/libSDL3.0.dylib}"
MOLTENVK="${MOLTENVK_DYLIB:-$(brew --prefix molten-vk 2>/dev/null || true)/lib/libMoltenVK.dylib}"

for f in "${BUILD}/quakezero.${ARCH}" "${BUILD}/vulkan${ARCH}.dylib" \
	"${BUILD}/baseqz/pak01.pk3" "${BUILD}/baseqz/qzbin.pk3" "${SDL3}" "${MOLTENVK}"; do
	[ -f "$f" ] || { echo "Missing: $f" >&2; exit 1; }
done

mkdir -p "${DEST}/baseqz"

# Replace rather than overwrite: macOS kills a program whose signed file changes in place.
put() {
	cp -c "$1" "$2.new"
	chmod 644 "$2.new"
	if [ "${3:-}" = "code" ]; then
		chmod 755 "$2.new"
		codesign --remove-signature "$2.new"
		otool -l "$2.new" | sed -n '/LC_RPATH/,/path/s/^ *path \(.*\) (offset.*/\1/p' | while IFS= read -r rpath; do
			install_name_tool -delete_rpath "$rpath" "$2.new"
		done
		install_name_tool -add_rpath "@executable_path" "$2.new"
		codesign --force --sign - "$2.new"
	fi
	mv -f "$2.new" "$2"
}

put "${BUILD}/quakezero.${ARCH}" "${DEST}/quakezero" code
for renderer in vulkan opengl1 opengl2; do
	if [ -f "${BUILD}/${renderer}${ARCH}.dylib" ]; then
		put "${BUILD}/${renderer}${ARCH}.dylib" "${DEST}/${renderer}${ARCH}.dylib" code
	fi
done
put "${SDL3}" "${DEST}/libSDL3.0.dylib" code
put "${MOLTENVK}" "${DEST}/libMoltenVK.dylib" code
put "${BUILD}/baseqz/pak01.pk3" "${DEST}/baseqz/pak01.pk3"
put "${BUILD}/baseqz/qzbin.pk3" "${DEST}/baseqz/qzbin.pk3"

if [ ! -f "${DEST}/baseqz/pak00.pk3" ]; then
	if [ -f "${BUILD}/baseqz/pak00.pk3" ]; then
		cp -c "${BUILD}/baseqz/pak00.pk3" "${DEST}/baseqz/pak00.pk3"
	else
		echo "Note: copy pak00.pk3 from your Quake Live installation to ${DEST}/baseqz/"
	fi
fi

# Settings from running the build in place; the game reads them until it saves its own.
for cfg in "${BUILD}"/baseqz/*.cfg; do
	if [ -f "$cfg" ] && [ ! -f "${DEST}/baseqz/$(basename "$cfg")" ]; then
		cp "$cfg" "${DEST}/baseqz/"
	fi
done

echo "Installed. Start the game with: ${DEST}/quakezero"
