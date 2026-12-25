#!/usr/bin/env bash

# FYI:
# This script requires the Arch Linux "rpm-tools" package.
#
# You can find rpm macros here (not sure if there are more somewhere else however):
# /usr/lib/rpm/macros
# /usr/lib/rpm/platform/*/macros
# ---
# Actually you can also run `rpmspec --showrc`

#TODO: set -o pipefail and/or similiar?

FEDORA_VERSION=44
SPEC_COPR_CGIT_URL=https://copr-dist-git.fedorainfracloud.org/git/@asahi/
SPEC_FEDORA_SRC_URL=https://src.fedoraproject.org/
SPEC_JOBS="${SPEC_JOBS:-4}"

echo ""
echo "Fetching files for Fedora Asahi Remix version $FEDORA_VERSION"
echo ""
echo "!!!"
echo "YOU NEED TO ADJUST THE \$FEDORA_VERSION VARIABLE IN THIS SCRIPT WHEN ASAHI REMIX SWITCHES TO A NEW FEDORA RELEASE!"
echo "!!!"
echo ""
echo "Starting in 3 seconds..."
sleep 3
echo ""

SCRIPTPATH="$( cd -- "$(dirname "$0")" >/dev/null 2>&1 ; pwd -P )"

declare -A PACKAGES=(
    #---
    #[<asahi-alarm-package>]="<[copr|fsrc]+spec-git-repo>,<file.spec>[|aarch64,x86_64,i386,...]}"
    #---
    ["alsa-ucm-conf-asahi"]="fsrc+rpms/alsa-ucm-asahi,alsa-ucm-asahi.spec|aarch64"
    #["asahi-alarm-keyring"]="<has no upstream repo>"
    ["asahi-audio"]="fsrc+rpms/asahi-audio,asahi-audio.spec|aarch64"
    ["asahi-bless"]="fsrc+rpms/rust-asahi-bless,rust-asahi-bless.spec|aarch64"
    ["asahi-calamares-configs"]="copr+fedora-remix-scripts/calamares-firstboot-config.git,calamares-firstboot-config.spec|aarch64"
    #["asahi-configs"]=""
    #["asahi-desktop-meta"]=""
    #["asahi-fwextract"]=""
    #["asahi-meta"]=""
    ["asahi-scripts"]="fsrc+rpms/asahi-scripts,asahi-scripts.spec|aarch64"
    ["bankstown"]="fsrc+rpms/rust-bankstown-lv2,rust-bankstown-lv2.spec|aarch64"
    ["binfmt-dispatcher"]="fsrc+rpms/rust-binfmt-dispatcher,rust-binfmt-dispatcher.spec|aarch64"
    #["calamares"]=""
    ["FEX-Emu"]="fsrc+rpms/fex-emu,fex-emu.spec|aarch64"
    ["libkrun"]="fsrc+rpms/libkrun,libkrun.spec|aarch64"
    ["libkrunfw"]="fsrc+rpms/libkrunfw,libkrunfw.spec|aarch64"
    ["linux-asahi"]="copr+kernel/kernel.git,kernel.spec|aarch64"
    #["lzfse"]=""
    ["m1n1"]="fsrc+rpms/m1n1,m1n1.spec|aarch64"
    ["mesa"]="fsrc+rpms/mesa,mesa.spec|aarch64,x86_64,i386"
    ["muvm"]="fsrc+rpms/rust-muvm,rust-muvm.spec|aarch64"
    ["startup-disk"]="fsrc+rpms/rust-startup-disk,rust-startup-disk.spec|aarch64"
    ["speakersafetyd"]="fsrc+rpms/rust-speakersafetyd,rust-speakersafetyd.spec|aarch64"
    ["steam"]="copr+steam/steam.git,steam.spec|aarch64"
    ["tiny-dfr"]="fsrc+rpms/rust-tiny-dfr,rust-tiny-dfr.spec|aarch64"
    ["triforce-lv2"]="fsrc+rpms/rust-triforce-lv2,rust-triforce-lv2.spec|aarch64"
    ["uboot-asahi"]="copr+u-boot/uboot-tools.git,uboot-tools.spec|aarch64"
    ["virglrenderer"]="fsrc+rpms/virglrenderer,virglrenderer.spec|aarch64"
    #["widevine"]=""
    ["fex-emu-rootfs-arch"]="fsrc+rpms/fex-emu-rootfs-fedora,fex-emu-rootfs-fedora.spec|aarch64"
    ["wpa_supplicant"]="fsrc+rpms/wpa_supplicant,wpa_supplicant.spec|aarch64"
)

echo "Working... Be patient, I also have to download stuff..."

process_package() {
    local ASAHI_PACKAGE="$1"
    local MAP_VALUE="$2"
    local TARGET_FOLDER="${SCRIPTPATH}/${ASAHI_PACKAGE}/fedora-specs"

    # First we create the package folder and its sub-folder if it does not exist.
    # This way we can also add new packages with this script.
    mkdir -p "${TARGET_FOLDER}"

    local FEDORA_GIT_REPO="${MAP_VALUE%%,*}"
    local SPEC_FILE_FULL="${MAP_VALUE#*,}"
    local SPEC_FILE="${SPEC_FILE_FULL%%|*}"
    local SPEC_ARCHS_STR="${SPEC_FILE_FULL#*|}"
    local -a SPEC_ARCHS
    IFS=',' read -r -a SPEC_ARCHS <<< "$SPEC_ARCHS_STR"

    local TMP_WORK
    TMP_WORK="$(mktemp -d)"
    trap 'rm -rf "$TMP_WORK"' RETURN

    local RAW_SPEC="${TMP_WORK}/${SPEC_FILE}"
    local CLEAN_SPEC="${TMP_WORK}/${SPEC_FILE}.tmp"
    local FINAL_SPEC_URL

    # Fetch upstream source once per package instead of once per architecture.
    if [[ "$FEDORA_GIT_REPO" == copr+* ]]; then
        local TMP_CLONE_FOLDER="${TMP_WORK}/clone"
        git clone --depth 1 --single-branch -o upstream -b "f${FEDORA_VERSION}" \
            "${SPEC_COPR_CGIT_URL}${FEDORA_GIT_REPO:5}" "$TMP_CLONE_FOLDER"
        FINAL_SPEC_URL="${TMP_CLONE_FOLDER}/${SPEC_FILE}"

        ########################################################################################################
        # Here we can copy any file we want over from the copr git repo into the package's fedora-specs folder #
        ########################################################################################################
        if [ "$ASAHI_PACKAGE" == "linux-asahi" ]; then
            cp "$TMP_CLONE_FOLDER"/kernel-aarch64-16k-fedora.config "$TARGET_FOLDER"
        fi
        cp "${FINAL_SPEC_URL}" "${RAW_SPEC}"
        rm -rf "$TMP_CLONE_FOLDER"
    elif [[ "$FEDORA_GIT_REPO" == fsrc+* ]]; then
        FINAL_SPEC_URL="${SPEC_FEDORA_SRC_URL}${FEDORA_GIT_REPO:5}/raw/f${FEDORA_VERSION}/f/${SPEC_FILE}"
        curl -fsSL --compressed -o "${RAW_SPEC}" "${FINAL_SPEC_URL}"
    else
        echo "Error: Not a correct git repo: ${FEDORA_GIT_REPO}" >&2
        return 1
    fi

    # Pre-process the spec once per package in a single streaming sed pass:
    # - remove everything from %[auto]changelog until EOF
    # - drop copy commands that copy from base to base folder
    # - normalize Fedora's autorelease -b 4 macro for Arch rpmspec
    sed -E \
        -e '/^%autochangelog$/,$d' \
        -e '/^%changelog$/,$d' \
        -e 's/^cp (.*)%SOURCE(.+) \.$//g' \
        -e 's/autorelease -b 4/autorelease/g' \
        "${RAW_SPEC}" > "${CLEAN_SPEC}"

    local SPEC_ARCH
    for SPEC_ARCH in "${SPEC_ARCHS[@]}"; do
        local SPEC_FILE_BASE="${TARGET_FOLDER}/${SPEC_FILE%.*}-${SPEC_ARCH}"
        local SPEC_FILE_DEST_TMPL="${SPEC_FILE_BASE}-0-original.${SPEC_FILE##*.}"
        local SPEC_FILE_DEST_FEDORA="${SPEC_FILE_BASE}-1-fedora.${SPEC_FILE##*.}"
        local SPEC_FILE_DEST_ALARM="${SPEC_FILE_BASE}-2-alarm.${SPEC_FILE##*.}"

        local ARCH_LIB=lib
        if [ "$SPEC_ARCH" == "i386" ]; then
            ARCH_LIB=lib32
        fi
        local ARCH_LIB_DIR="/usr/$ARCH_LIB"

        echo "Processing ${FINAL_SPEC_URL} for ${SPEC_ARCH} (+ removing changelog)..."
        cp "${RAW_SPEC}" "${SPEC_FILE_DEST_TMPL}"

        # We force with_asahi_minimal, no matter which architecture we are on. This also will set "with_asahi 1".
        # Stream rpmspec output directly through a single-pass awk cleanup (replaces 8 sed -i rewrites).
        rpmspec --target="${SPEC_ARCH}" \
            -D"with_asahi_minimal 1" -D"fedora ${FEDORA_VERSION}" -D"rhel 0" \
            -D"_topdir ${SCRIPTPATH}/${ASAHI_PACKAGE}/" -D"_sourcedir ${SCRIPTPATH}/${ASAHI_PACKAGE}/" \
            -D"_builddir ${SCRIPTPATH}/${ASAHI_PACKAGE}/pkg/" -D"_sbindir /usr/bin" -D"_libexecdir /usr/lib/${ASAHI_PACKAGE}" \
            -D"_lib ${ARCH_LIB}" -D"_libdir ${ARCH_LIB_DIR}" -D"_metainfodir /usr/share/metainfo" \
            -D"__patch patch" -D"__chmod chmod" -D"__strip strip" -D"__rpmuncompress rpmuncompress" -D"__mkdir mkdir" -D"__install install" \
            -D"autorelease 1" -D"changelog changelog_unused" \
            --parse "${CLEAN_SPEC}" \
        | awk -v prefix="${SCRIPTPATH}/${ASAHI_PACKAGE}/" '
            BEGIN {
                esc = prefix
                gsub(/[.[\\^$*+?(){|]/, "\\\\&", esc)
                re_buildroot = esc "pkg/.*/BUILDROOT"
                re_build = esc "pkg/.*-build"
                re_prefix = esc
            }
            {
                if ($0 == "changelog_unused") $0 = ""
                gsub(/\/\/usr/, "/usr")
                gsub(/\/\/etc/, "/etc")
                gsub(re_buildroot, "fakeinstall")
                gsub(re_build, "./")
                gsub(re_prefix, "")
                if ($0 ~ /^[[:space:]]*$/) $0 = ""
                if ($0 == "") {
                    if (prev_blank) next
                    prev_blank = 1
                } else {
                    prev_blank = 0
                }
                print
            }
        ' > "${SPEC_FILE_DEST_FEDORA}"

        ################################################################################################
        # Convert the rendered Fedora spec file to Alarm PKGBUILD format in a single awk pass          #
        # (replaces section reorder + 22 separate sed -i full-file rewrites).                          #
        ################################################################################################
        awk -v pkg="${ASAHI_PACKAGE}" -v arch="${SPEC_ARCH}" '
            function transform_line(line) {
                if (line == "%meson_install" || line == "%meson_build") line = ""
                gsub(/rpmuncompress -x/, "tar -xf", line)
                while (match(line, /rpmuncompress [^-][^ ]*/)) {
                    line = substr(line, 1, RSTART - 1) "cat" substr(line, RSTART + 13)
                }
                if (line == "%prep") in_prep = 1
                if (in_prep) {
                    sub(/^cp .+ docs\/$/, "", line)
                    if (line == "%build") in_prep = 0
                }
                if (line ~ /^%files/) seen_files = 1
                if (seen_files) {
                    sub(/^%dir /, "install -m755 -d ${pkgdir}", line)
                    sub(/^%doc docs\//, "install -Dpm0755 -t ${pkgdir}/usr/share/doc/" pkg "/ ", line)
                    sub(/^%doc/, "install -Dpm0755 -t ${pkgdir}/usr/share/doc/" pkg "/ ", line)
                    sub(/^%license /, "install -Dpm0755 -t ${pkgdir}/usr/share/licenses/" pkg "/ ", line)
                    sub(/^\//, "_install fakeinstall/", line)
                }
                if (pkg == "mesa" && arch != "aarch64") {
                    if (line == "%install") seen_install = 1
                    if (seen_install) {
                        gsub(/\/usr\/lib32/, "/usr/$LIBDIR", line)
                        gsub(/\/usr\/lib/, "/usr/$LIBDIR", line)
                    }
                }
                sub(/^%files /, "# ", line)
                if (line == "%files") line = "# A spec %files section (it could be that part of the next lines duplicate part of the package() function)"
                if (line ~ /^[[:space:]]*[^[:space:]]/) line = "  " line
                if (line == "  %prep") line = "prepare() {"
                else if (line == "  %build") line = "}\n\nbuild() {"
                else if (line == "  %install") line = "}\n\npackage() {"
                else if (line == "  %check") line = "}\n\ncheck() {"
                return line
            }
            function emit(s,    n, i, parts, l) {
                if (s ~ /^[[:space:]]*$/) {
                    pending_blank = 1
                    return
                }
                n = split(s, parts, "\n")
                for (i = 1; i <= n; i++) {
                    l = parts[i]
                    if (l ~ /^[[:space:]]*$/) {
                        pending_blank = 1
                    } else {
                        if (pending_blank) {
                            print ""
                            pending_blank = 0
                        }
                        print l
                    }
                }
            }
            /^%files/ { in_files = 1; in_check = 0; fbuf[++nf] = $0; next }
            /^%check/ { in_files = 0; in_check = 1; cbuf[++nc] = $0; next }
            in_files {
                if (/^%(files|prep|build|install|package)/) {
                    in_files = 0
                } else {
                    fbuf[++nf] = $0
                    next
                }
            }
            in_check {
                if (/^%(check|prep|build|install|package)/) {
                    in_check = 0
                } else {
                    cbuf[++nc] = $0
                    next
                }
            }
            { mbuf[++nm] = $0 }
            END {
                for (i = 1; i <= nm; i++) emit(transform_line(mbuf[i]))
                for (i = 1; i <= nf; i++) emit(transform_line(fbuf[i]))
                for (i = 1; i <= nc; i++) emit(transform_line(cbuf[i]))
                print "}"
            }
        ' "${SPEC_FILE_DEST_FEDORA}" > "${SPEC_FILE_DEST_ALARM}"
    done
}

active_jobs=0
for ASAHI_PACKAGE in "${!PACKAGES[@]}"; do
    process_package "${ASAHI_PACKAGE}" "${PACKAGES[$ASAHI_PACKAGE]}" &
    active_jobs=$((active_jobs + 1))
    if (( active_jobs >= SPEC_JOBS )); then
        wait -n || true
        active_jobs=$((active_jobs - 1))
    fi
done
wait

echo ""
echo "Done!"
echo ""
echo "To see what changed just run something like:"
echo "    git status"
echo "    git diff"
echo "    git difftool"
echo ""
