# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit autotools

DESCRIPTION="Janus WebRTC server (AudioBridge plugin + REST transport only)"
HOMEPAGE="https://janus.conf.meetecho.com/ https://github.com/meetecho/janus-gateway"
SRC_URI="https://github.com/meetecho/${PN}/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="GPL-3"
SLOT="0"
KEYWORDS="~amd64"

DEPEND="
        dev-libs/glib:2
        dev-libs/jansson:=
        dev-libs/libconfig:=
        dev-libs/openssl:=
        media-libs/opus
        net-libs/libmicrohttpd:=
        net-libs/libnice
        net-libs/libsrtp:2=
"
RDEPEND="${DEPEND}
        acct-group/janus
        acct-user/janus
"
BDEPEND="
        dev-util/gengetopt
        virtual/pkgconfig
"

src_prepare() {
        default

        # upstream autogen.sh is just autoreconf
        eautoreconf
}

src_configure() {
        econf \
                --disable-docs \
                --disable-all-plugins \
                --enable-plugin-audiobridge \
                --disable-all-transports \
                --enable-rest \
                --disable-all-handlers \
                --disable-all-loggers
}

src_install() {
        default

        find "${ED}" -name '*.la' -delete || die

        # upstream installs *.jcfg.sample; ship them as live configs (CONFIG_PROTECT keeps
local edits)
        local f
        for f in "${ED}"/etc/janus/*.jcfg.sample; do
                mv "${f}" "${f%.sample}" || die
        done

        newinitd "${FILESDIR}"/janus.initd janus
        newconfd "${FILESDIR}"/janus.confd janus
}
