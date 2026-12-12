
#!/usr/bin/env bash
#
# srvprod custom MicroK8s infrastructure addon setup.
# Offline ISO edition.

set -Eeuo pipefail

# -------------------------------------------------------------------
# Configuration
# -------------------------------------------------------------------

INSTALLER="flanders"
MICROK8S_BIN="/snap/bin/microk8s"
MICROK8S_COMMON="/var/snap/microk8s/common"

ADDON_REPO="${MICROK8S_COMMON}/addons/ext"
ADDONS=("etcd" "seq" "rmq")

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# -------------------------------------------------------------------
# Error handling
# -------------------------------------------------------------------

trap 'rc=$?; echo "ERROR: Infrastructure addon setup failed (exit $rc) at line ${LINENO}: ${BASH_COMMAND}" >&2' ERR

# -------------------------------------------------------------------
# Root validation
# -------------------------------------------------------------------

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        echo "ERROR: This script must be executed as root."
        exit 1
    fi

    echo "Running infrastructure addon setup as root."
}

# -------------------------------------------------------------------
# Validate prerequisites
# -------------------------------------------------------------------

pre_requisites() {
    echo "Checking MicroK8s prerequisites..."

    if [[ ! -x "$MICROK8S_BIN" ]]; then
        echo "ERROR: MicroK8s binary not found: $MICROK8S_BIN"
        exit 1
    fi

    if ! id "$INSTALLER" &>/dev/null; then
        echo "ERROR: Installer user '$INSTALLER' does not exist."
        exit 1
    fi

    if [[ ! -f "$SCRIPT_DIR/microk8s-config.yaml" ]]; then
        echo "ERROR: microk8s-config.yaml not found."
        exit 1
    fi

    for ADDON in "${ADDONS[@]}"; do
        if [[ ! -f "$SCRIPT_DIR/addons/$ADDON/enable" ]]; then
            echo "ERROR: Missing enable script for addon: $ADDON"
            exit 1
        fi
    done

    mkdir -p "$MICROK8S_COMMON"

    if [[ ! -f "$MICROK8S_COMMON/.microk8s.yaml" ]]; then
        cp "$SCRIPT_DIR/microk8s-config.yaml" \
            "$MICROK8S_COMMON/.microk8s.yaml"
        echo "Installed MicroK8s configuration (fallback copy)."
    else
        echo "MicroK8s configuration already exists."
    fi

    echo "Prerequisites validated."
}

# -------------------------------------------------------------------
# Set addon script permissions and package ownership
# -------------------------------------------------------------------

permissions() {
    echo "Setting addon package permissions..."

    find "$SCRIPT_DIR/addons" -type f \
        \( -name "enable" -o -name "disable" \) \
        -exec chmod +x {} +

    chown -R "$INSTALLER:$INSTALLER" "$SCRIPT_DIR"

    echo "Addon package permissions configured."
}

# -------------------------------------------------------------------
# Configure MicroK8s access for flanders
# -------------------------------------------------------------------

configure_access() {
    echo "Configuring MicroK8s access for $INSTALLER..."

    local USER_GROUPS
    USER_GROUPS="$(id -nG "$INSTALLER")"

    if ! grep -qw microk8s <<< "$USER_GROUPS"; then
        usermod -aG microk8s "$INSTALLER"
        echo "Added $INSTALLER to the microk8s group."
    else
        echo "$INSTALLER is already in the microk8s group."
    fi

    local USER_HOME
    USER_HOME="$(getent passwd "$INSTALLER" | cut -d: -f6)"

    if [[ -z "$USER_HOME" || ! -d "$USER_HOME" ]]; then
        echo "ERROR: Home directory for $INSTALLER not found."
        exit 1
    fi

    mkdir -p "$USER_HOME/.kube"
    chown "$INSTALLER:$INSTALLER" "$USER_HOME/.kube"

    local SNAP_ALIASES
    SNAP_ALIASES="$(snap aliases 2>/dev/null || true)"

    if ! grep -q "microk8s.kubectl" <<< "$SNAP_ALIASES"; then
        snap alias microk8s.kubectl kubectl
        echo "Created kubectl alias."
    else
        echo "kubectl alias already exists."
    fi
}

# -------------------------------------------------------------------
# Wait for MicroK8s readiness
# -------------------------------------------------------------------

wait_for_microk8s() {
    echo "Waiting for MicroK8s to become ready..."
    "$MICROK8S_BIN" status --wait-ready
    echo "MicroK8s is ready."
}

# -------------------------------------------------------------------
# Register custom addon repository
# -------------------------------------------------------------------

setup_addons_repo() {
    echo "Registering srvprod addon repository..."

    mkdir -p "$(dirname "$ADDON_REPO")"

    if [[ -e "$ADDON_REPO" && ! -L "$ADDON_REPO" ]]; then
        echo "ERROR: $ADDON_REPO exists and is not a symlink."
        exit 1
    fi

    ln -sfnT "$SCRIPT_DIR" "$ADDON_REPO"

    echo "Registered addon repository:"
    echo "$ADDON_REPO -> $SCRIPT_DIR"

    "$MICROK8S_BIN" addons repo list
}

# -------------------------------------------------------------------
# Check whether addon is already enabled
# -------------------------------------------------------------------

addon_enabled() {
    local ADDON="$1"
    local STATUS_OUTPUT

    STATUS_OUTPUT="$("$MICROK8S_BIN" status --format yaml)"

    awk -v addon="$ADDON" '
        /^[[:space:]]*-[[:space:]]*name:[[:space:]]*/ {
            current = $3
            gsub(/["\047]/, "", current)
        }

        current == addon &&
        /^[[:space:]]*status:[[:space:]]*enabled([[:space:]]|$)/ {
            found = 1
        }

        END {
            exit(found ? 0 : 1)
        }
    ' <<< "$STATUS_OUTPUT"
}

# -------------------------------------------------------------------
# Enable infrastructure addons
# -------------------------------------------------------------------

enable_addons() {
    echo "Enabling required infrastructure addons..."

    for ADDON in "${ADDONS[@]}"; do
        if addon_enabled "$ADDON"; then
            echo "$ADDON addon is already enabled."
            continue
        fi

        echo "Enabling $ADDON addon..."
        "$MICROK8S_BIN" enable "$ADDON"

        if ! addon_enabled "$ADDON"; then
            echo "ERROR: $ADDON addon is not reported as enabled."
            exit 1
        fi

        echo "$ADDON addon enabled successfully."
    done
}

# -------------------------------------------------------------------
# Main
# -------------------------------------------------------------------

echo "======================================================"
echo "Starting srvprod infrastructure addon installation"
echo "======================================================"

check_root
pre_requisites
permissions
configure_access
wait_for_microk8s
setup_addons_repo
enable_addons

echo "======================================================"
echo "srvprod infrastructure addon installation completed!"
echo "Enabled addons: ${ADDONS[*]}"
echo "======================================================"
