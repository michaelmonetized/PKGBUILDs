#!/bin/bash

declare -A mappings
declare -A mappings_fedora_repo
declare -A copr

mappings_fedora_repo["bankstown"]="EPEL-10.0"

mappings["bankstown"]="rust-bankstown-lv2"
mappings["widevine"]="widevine-installer"
mappings["lzfse"]="lzfse-libs"
mappings["FEX-Emu"]="fex-emu"
mappings["fex-emu-rootfs-arch"]="fex-emu-rootfs-fedora"
mappings["linux-asahi"]="kernel"
mappings["linux-asahi-headers"]="kernel"
mappings["uboot-asahi"]="u-boot"
mappings["asahi-bless"]="rust-asahi-bless"
mappings["asahi-scripts"]="asahi-scripts"
mappings["binfmt-dispatcher"]="rust-binfmt-dispatcher"
mappings["calamares"]="calamares"
mappings["libkrun"]="libkrun"
mappings["libkrunfw"]="libkrunfw"
mappings["tiny-dfr"]="rust-tiny-dfr"
mappings["triforce-lv2"]="rust-triforce-lv2"
mappings["virglrenderer"]="virglrenderer"
mappings["mesa"]="mesa"
mappings["muvm"]="rust-muvm"
mappings["speakersafetyd"]="rust-speakersafetyd"
mappings["alsa-ucm-conf-asahi"]="alsa-ucm-asahi"
mappings["asahi-calamares-configs"]="fedora-remix-scripts"
mappings["m1n1"]="m1n1"

copr["kernel"]="kernel"
copr["steam"]="steam"
copr["u-boot"]="uboot-tools"
copr["fedora-remix-scripts"]="calamares-firstboot-config"

DB=asahi-alarm.db.tar.gz

FEDORA_REPO="F44"

if [ $# -ge 1 ]; then
  FEDORA_REPO=$1
fi

MAX_JOBS="${CHECK_VERSION_JOBS:-8}"

TMPDIR_WORK=$(mktemp -d)
trap 'rm -rf "$TMPDIR_WORK"' EXIT

mapfile -t PKGS < <(
  curl -fsSL "https://github.com/asahi-alarm/asahi-alarm/releases/download/aarch64/$DB" \
    | tar -tzf - \
    | awk '/\/$/ && !/\.sig/ && !/desc/ { sub(/\/$/, ""); print }'
)

fetch_upstream() {
  local kind="$1" repo="$2" pkg="$3" target="$4" out="$5"
  local F=""
  if [ "$kind" = "copr" ]; then
    F=$(curl -fsS --compressed -X GET \
      "https://copr.fedorainfracloud.org/api_3/package/?ownername=%40asahi&projectname=$pkg&packagename=$target&with_latest_build=false&with_latest_succeeded_build=false" \
      -H 'accept: application/json' \
      | jq -r '.builds.latest.source_package.version // empty')
  else
    local exclude=""
    if [ "$pkg" = "fex-emu" ]; then
      exclude="fex-emu-rootfs"
    elif [ "$pkg" = "libkrun" ]; then
      exclude="libkrunfw"
    fi
    F=$(curl -fsS --compressed \
      "https://bodhi.fedoraproject.org/updates/?search=$pkg&status=stable&releases=$repo" \
      | jq -r --arg pkg "$pkg" --arg excl "$exclude" '
          first(
            .updates[]?.builds[]?.nvr
            | select(contains($pkg) and ($excl == "" or (contains($excl) | not)))
          ) // empty
        ')
    if [[ -n "$F" ]]; then
      if [[ "$F" =~ ^(.*)"$pkg-"([0-9].*)$ ]]; then
        F="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
      fi
      F="${F%.*}"
    fi
  fi
  if [[ -z "$F" ]]; then
    F="/"
  else
    F="${F#rust-}"
  fi
  printf '%s' "$F" > "$out"
}

declare -a ROW_O=()
declare -a ROW_V=()
declare -a ROW_KEY=()
declare -A QUEUED_KEYS=()
active_jobs=0

for P in "${PKGS[@]}"; do
  ver_rel="${P%-*}"
  B="${ver_rel%-*}"
  V="${P#"$B"-}"
  if [[ "$B" == *overlay* || "$B" == *dummy* ]]; then
    continue
  fi
  O="$B"

  if [[ -n "${mappings_fedora_repo[$B]}" ]]; then
    REPO="${mappings_fedora_repo[$B]}"
  else
    REPO="$FEDORA_REPO"
  fi

  if [[ -n "${mappings[$B]}" ]]; then
    B="${mappings[$B]}"
  fi

  if [[ -n "${copr[$B]}" ]]; then
    KIND="copr"
    TARGET="${copr[$B]}"
    KEY="copr_${B}_${TARGET}"
  else
    KIND="bodhi"
    TARGET=""
    KEY="bodhi_${REPO}_${B}"
  fi

  ROW_O+=("$O")
  ROW_V+=("$V")
  ROW_KEY+=("$KEY")

  if [[ -z "${QUEUED_KEYS[$KEY]}" ]]; then
    QUEUED_KEYS["$KEY"]=1
    fetch_upstream "$KIND" "$REPO" "$B" "$TARGET" "$TMPDIR_WORK/$KEY" &
    active_jobs=$((active_jobs + 1))
    if (( active_jobs >= MAX_JOBS )); then
      wait -n || true
      active_jobs=$((active_jobs - 1))
    fi
  fi
done
wait

echo

printf "%-30s %-30s %-30s\n" "Package" "Fedora $FEDORA_REPO" "ALARM Version"
for i in "${!ROW_O[@]}"; do
  F=$(<"$TMPDIR_WORK/${ROW_KEY[$i]}")
  printf "%-30s %-30s %-30s\n" "${ROW_O[$i]}" "$F" "${ROW_V[$i]}"
done
