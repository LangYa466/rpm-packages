# Built from source by scripts/build-rpm.sh, which defines pkg_version/pkg_release
# from packages/ghostty.json and puts the Zig release pinned in build.zig.zon on PATH.
# Package split mirrors Terra's ghostty so installed subpackages upgrade in place.

# Signing key from https://github.com/ghostty-org/ghostty/blob/main/PACKAGING.md
%global public_key RWQlAjJC23149WL2sEpT/l0QKy7hMIFhYdQOFy0Z7z7PbneUgvlsnYcV
%global appid com.mitchellh.ghostty
%global debug_package %{nil}

Name:           ghostty
Version:        %{pkg_version}
Release:        %{pkg_release}%{?dist}
Summary:        Fast, native, feature-rich terminal emulator
License:        MIT AND MPL-2.0 AND OFL-1.1 AND (WTFPL OR CC0-1.0) AND Apache-2.0
URL:            https://ghostty.org/
Source0:        https://release.files.ghostty.org/%{version}/ghostty-%{version}.tar.gz
Source1:        https://release.files.ghostty.org/%{version}/ghostty-%{version}.tar.gz.minisig
# The 1.4.0 script leaves Zig 0.17 `zig fetch` archives that `zig build --system`
# cannot read; this later revision unpacks them.
Source2:        https://raw.githubusercontent.com/ghostty-org/ghostty/d0c242fd378408a890a7490748b03f9099af87b1/nix/build-support/fetch-zig-cache.sh
BuildRequires:  gettext
BuildRequires:  minisign
BuildRequires:  ncurses
BuildRequires:  pandoc-cli
BuildRequires:  systemd-rpm-macros
BuildRequires:  pkgconfig(blueprint-compiler)
BuildRequires:  pkgconfig(bzip2)
BuildRequires:  pkgconfig(egl)
BuildRequires:  pkgconfig(fontconfig)
BuildRequires:  pkgconfig(freetype2)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(gtk4-layer-shell-0)
BuildRequires:  pkgconfig(harfbuzz)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(libpng)
BuildRequires:  pkgconfig(libxml-2.0)
BuildRequires:  pkgconfig(oniguruma)
BuildRequires:  pkgconfig(x11)
BuildRequires:  pkgconfig(zlib)
Requires:       %{name}-terminfo = %{version}-%{release}
Requires:       (%{name}-kio = %{version}-%{release} if kf6-kio-core)
Requires:       gtk4
Requires:       gtk4-layer-shell
Requires:       libadwaita

%description
Ghostty is a fast, feature-rich, and cross-platform terminal emulator that
uses platform-native UI and GPU acceleration.

%package        bash-completion
Summary:        Ghostty Bash completion
Requires:       %{name}
Requires:       bash-completion
Supplements:    (%{name} and bash-completion)
BuildArch:      noarch

%description    bash-completion
Bash shell completion for Ghostty.

%package        fish-completion
Summary:        Ghostty Fish completion
Requires:       %{name}
Requires:       fish
Supplements:    (%{name} and fish)
BuildArch:      noarch

%description    fish-completion
Fish shell completion for Ghostty.

%package        zsh-completion
Summary:        Ghostty Zsh completion
Requires:       %{name}
Requires:       zsh
Supplements:    (%{name} and zsh)
BuildArch:      noarch

%description    zsh-completion
Zsh shell completion for Ghostty.

%package        kio
Summary:        KIO service menu for Ghostty
Requires:       %{name} = %{version}-%{release}
BuildArch:      noarch

%description    kio
Adds an "Open Ghostty here" entry to KDE file manager service menus.

%package        nautilus
Summary:        Nautilus menu support for Ghostty
Requires:       %{name} = %{version}-%{release}
Requires:       nautilus-python
Supplements:    (%{name} and nautilus)
BuildArch:      noarch

%description    nautilus
Nautilus integration for Ghostty.

%package        vim
Summary:        Vim plugins for Ghostty
Requires:       %{name} = %{version}-%{release}
Requires:       vim-filesystem
Supplements:    (%{name} and vim-filesystem)
BuildArch:      noarch

%description    vim
Vim syntax and filetype plugins for the Ghostty config file.

%package        neovim
Summary:        Neovim plugins for Ghostty
Requires:       %{name} = %{version}-%{release}
Requires:       neovim
Supplements:    (%{name} and neovim)
BuildArch:      noarch

%description    neovim
Neovim syntax and filetype plugins for the Ghostty config file.

%package        bat-syntax
Summary:        Bat syntax for Ghostty
Requires:       %{name} = %{version}-%{release}
Requires:       bat
Supplements:    (%{name} and bat)
BuildArch:      noarch

%description    bat-syntax
Bat syntax definition for the Ghostty config file.

%package        shell-integration
Summary:        Ghostty shell integration
Supplements:    %{name}
BuildArch:      noarch

%description    shell-integration
Shell integration scripts for Ghostty.

%package        terminfo
Summary:        Ghostty terminfo
# ncurses-term ships the "ghostty" entry; this package keeps "xterm-ghostty".
Requires:       ncurses-term
Supplements:    %{name}
BuildArch:      noarch

%description    terminfo
Ghostty's terminfo entry, needed for basic terminal function.

%prep
minisign -V -m %{SOURCE0} -x %{SOURCE1} -P %{public_key}
%autosetup
# Releases up to 1.4.0 keep the dependency index as build.zig.zon.{txt,json}.
deps=deps/packages
[ -f $deps.txt ] || deps=build.zig.zon
ZIG_GLOBAL_CACHE_DIR=%{_builddir}/zig-deps ZIG_ZON_JSON=$deps.json sh %{SOURCE2} $deps.txt

%build

%install
# A fresh global cache: Zig 0.17 crashes when it holds archives the --system dir lacks.
# Absolute --prefix-*-dir values bypass DESTDIR, so only --prefix is set.
DESTDIR=%{buildroot} ZIG_GLOBAL_CACHE_DIR=%{_builddir}/zig-cache zig build \
    --prefix %{_prefix} \
    --system %{_builddir}/zig-deps/p \
    -Doptimize=ReleaseFast \
    -Dcpu=baseline \
    -Dpie=true \
    -Dversion-string=%{version} \
    -Demit-docs \
    -Demit-themes=false
rm -r %{buildroot}%{_datadir}/terminfo/g
# The app does not link libghostty-vt; drop the library, headers and pkg-config
# files (installed to lib/ with DESTDIR baked into the .pc).
rm -r %{buildroot}%{_prefix}/lib/libghostty-vt* %{buildroot}%{_includedir} %{buildroot}%{_datadir}/pkgconfig

%find_lang %{appid}

%post
%systemd_user_post app-%{appid}.service

%preun
%systemd_user_preun app-%{appid}.service

%postun
%systemd_user_postun app-%{appid}.service

%files -f %{appid}.lang
%doc README.md
%license LICENSE
%{_bindir}/%{name}
%{_datadir}/applications/%{appid}.desktop
%{_datadir}/dbus-1/services/%{appid}.service
%{_datadir}/%{name}/doc/
%{_datadir}/icons/hicolor/*/apps/%{appid}.png
%{_datadir}/metainfo/%{appid}.metainfo.xml
%{_mandir}/man1/%{name}.1*
%{_mandir}/man5/%{name}.5*
%{_userunitdir}/app-%{appid}.service

%files bash-completion
%{_datadir}/bash-completion/completions/%{name}.bash

%files fish-completion
%{_datadir}/fish/vendor_completions.d/%{name}.fish

%files zsh-completion
%{_datadir}/zsh/site-functions/_%{name}

%files kio
%{_datadir}/kio/servicemenus/%{appid}.desktop

%files nautilus
%{_datadir}/nautilus-python/extensions/%{name}.py

%files vim
%{_datadir}/vim/vimfiles/*/%{name}.vim

%files neovim
%{_datadir}/nvim/site/*/%{name}.vim

%files bat-syntax
%{_datadir}/bat/syntaxes/%{name}.sublime-syntax

%files shell-integration
%{_datadir}/%{name}/shell-integration/

%files terminfo
%{_datadir}/terminfo/x/xterm-%{name}
