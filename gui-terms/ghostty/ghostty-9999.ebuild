# Copyright 2024-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# CREDIT: https://github.com/sandikata/ROKO__

EAPI=8

DESCRIPTION="Fast, feature-rich, and cross-platform terminal emulator"
HOMEPAGE="https://ghostty.org/ https://github.com/ghostty-org/ghostty"

ZIG_SLOT="0.17"
ZIG_NEEDS_LLVM=1
inherit git-r3 zig xdg

EGIT_REPO_URI="https://github.com/ghostty-org/ghostty.git"

# Ghostty's build steps (e.g. generate_gresource_xml) use paths relative to the
# source root, so zig build must run from ${S}.
BUILD_DIR="${WORKDIR}/${P}"

LICENSE="Apache-2.0 BSD BSD-2 BSD-4 Boost-1.0 MIT MPL-2.0 Unicode-3.0"
SLOT="0"
# live ebuild: NO KEYWORDS

# TODO: spirv-cross integration (missing Gentoo package)
COMMON_DEPEND="
	>=dev-libs/oniguruma-6.9.9:=
	>=dev-util/glslang-1.3.296.0:=
	gui-libs/gtk:4=[X?]
	gui-libs/libadwaita:1=
	media-libs/fontconfig:=
	media-libs/freetype:=[bzip2,harfbuzz,png]
	media-libs/harfbuzz:=[truetype,introspection]
	dev-cpp/highway:=
	>=dev-cpp/simdutf-9.0.0:=
	X? ( x11-libs/libX11 )
	wayland? (
		dev-libs/wayland
		gui-libs/gtk4-layer-shell:=
	)
	nls? ( virtual/libintl )
"
DEPEND="${COMMON_DEPEND}"
RDEPEND="
	${COMMON_DEPEND}
	!gui-terms/ghostty-terminfo
"
BDEPEND="
	|| (
		>=dev-lang/zig-bin-0.17.1:${ZIG_SLOT}
		>=dev-lang/zig-0.17.1:${ZIG_SLOT}
	)
	dev-util/blueprint-compiler
	man? ( virtual/pandoc )
	nls? ( sys-devel/gettext )
"

IUSE="X wayland man nls themes"
REQUIRED_USE="
	|| ( X wayland )
"

src_unpack() {
	git-r3_src_unpack
	zig_live_src_unpack
}

src_prepare() {
	# Gentoo's bzip2 library is libbz2, not libbzip2.
	sed -i 's/linkSystemLibrary("bzip2"/linkSystemLibrary("bz2"/' \
		src/build/SharedDeps.zig || die
	grep -q 'linkSystemLibrary("bz2"' src/build/SharedDeps.zig ||
		die "bzip2 -> bz2 substitution did not match"

	zig_src_prepare
	xdg_environment_reset
}

src_configure() {
	# Ghostty parses -Dversion-string as semver, so take X.Y.Z from
	# build.zig.zon and append -dev+<commit>.
	local base_ver
	base_ver=$(sed -n 's/^[[:space:]]*\.version = "\([0-9][0-9.]*\)[^"]*".*/\1/p' \
		"${S}/build.zig.zon" | head -n1)
	[[ ${base_ver} =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
		die "Could not parse .version from build.zig.zon (got '${base_ver}')"

	local my_zbs_args=(
		# XXX: Ghostty displays a banner saying it is a debug build unless ReleaseFast is used.
		-Doptimize=fast

		-Dapp-runtime=gtk
		-Demit-lib-vt=false
		-Dfont-backend=fontconfig_freetype
		-Drenderer=opengl
		-Dsentry=false
		-Dsimd=true
		-Dgtk-x11="$(usex X true false)"
		-Dgtk-wayland="$(usex wayland true false)"
		-Di18n="$(usex nls true false)"
		-Demit-docs="$(usex man true false)"
		-Dstrip=false
		-Dversion-string="${base_ver}-dev+${EGIT_VERSION:0:8}"
		# Without this, the desktop, D-Bus and systemd files name a bare
		# "ghostty", which non-systemd D-Bus activation cannot execute.
		-Dinstalled-exe-path="${EPREFIX}/usr/bin/ghostty"
		-Demit-terminfo=true
		-Demit-termcap=true
		# XXX https://github.com/mbadolato/iTerm2-Color-Schemes/issues/638
		# allow user to override gentoo licensing block with USE flag
		-Demit-themes="$(usex themes true false)"

		-fsys=freetype
		-fsys=harfbuzz
		-fsys=fontconfig
		-fsys=libpng
		-fsys=zlib
		-fsys=oniguruma
		-fsys=glslang
		-fsys=spirv-cross
		-fsys=simdutf
		-fsys=gtk4-layer-shell
		-fsys=highway

		# See TODO above COMMON_DEPEND
		-fno-sys=spirv-cross
	)

	zig_src_configure
}

src_test() {
	# XXX: Ghostty requires that tests are run in Debug mode.
	local my_zbs_args=("${ZBS_ARGS[@]}")
	local i
	for i in "${!my_zbs_args[@]}"; do
		if [[ "${my_zbs_args[i]}" == -Doptimize=* ]]; then
			unset 'my_zbs_args[i]'
		fi
	done

	einfo "Testing with: ${my_zbs_args[*]}"
	DESTDIR="${BUILD_DIR}" nonfatal ezig build test "${my_zbs_args[@]}" || die "Running tests failed!"
}
