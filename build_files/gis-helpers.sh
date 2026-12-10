#!/usr/bin/bash
# Shared helpers for the opt-in GIS recipes in 60-gis.just.
# Nothing here touches the bootc image: brew, cpak and venvs all live in $HOME.

gis_state_dir="${HOME}/.config/geolinux"

gis_mark() {
  mkdir -p "${gis_state_dir}"
  date -I > "${gis_state_dir}/$1.installed"
}

# PyPI responses intermittently come back empty or truncated on some networks;
# pip then reports it as "Could not find a version that satisfies the
# requirement X (from versions: none)" for that one package. Retry once without
# pip's HTTP cache so the truncated index page cannot be reused.
gis_pip_install() {
  local venv=$1
  shift
  "${venv}/bin/pip" install "$@" || {
    echo "pip install failed; retrying without the pip HTTP cache" >&2
    "${venv}/bin/pip" install --no-cache-dir "$@"
  }
}

# Put Homebrew on PATH, installing it to /home/linuxbrew on first use.
gis_brew() {
  if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  elif command -v brew >/dev/null 2>&1; then
    eval "$(brew shellenv)"
  else
    echo "=== Homebrew not installed; installing to /home/linuxbrew (sudo needed once) ==="
    sudo -v
    NONINTERACTIVE=1 /bin/bash -c \
      "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  fi
  if ! grep -qF 'linuxbrew/.linuxbrew/bin/brew shellenv' "${HOME}/.bashrc" 2>/dev/null; then
    # shellcheck disable=SC2016  # literal $(...) intended: evaluated in future shells
    printf '\n# Homebrew (added by geolinux GIS recipes)\neval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"\n' >> "${HOME}/.bashrc"
  fi
}

# Put cpak on PATH, downloading both binaries on first use.
gis_cpak() {
  export PATH="${HOME}/.local/bin:${PATH}"
  if command -v cpak >/dev/null 2>&1; then
    return 0
  fi
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    *)
      echo "unsupported architecture: $(uname -m)" >&2
      return 1
      ;;
  esac
  local tmp base
  tmp="$(mktemp -d)"
  base="https://github.com/Containerpak/cpak/releases/latest/download"
  # keep upstream's filenames: SHA256SUMS lists cpak-linux-<arch>, and
  # sha256sum -c fails on any other name
  curl -fsSL -o "${tmp}/cpak-linux-${arch}" "${base}/cpak-linux-${arch}"
  curl -fsSL -o "${tmp}/cpak-storaged-linux-${arch}" "${base}/cpak-storaged-linux-${arch}"
  curl -fsSL -o "${tmp}/SHA256SUMS" "${base}/SHA256SUMS"
  (
    cd "${tmp}" || exit 1
    grep -E "  (cpak|cpak-storaged)-linux-${arch}$" SHA256SUMS > SHA256SUMS.part
    sha256sum -c SHA256SUMS.part
  )
  install -Dm755 "${tmp}/cpak-linux-${arch}" "${HOME}/.local/bin/cpak"
  install -Dm755 "${tmp}/cpak-storaged-linux-${arch}" "${HOME}/.local/bin/cpak-storaged"
  rm -rf "${tmp}"
}
