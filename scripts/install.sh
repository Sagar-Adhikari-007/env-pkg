#!/bin/bash

set -e  # Exit immediately if a command exits with a non-zero status
set -o pipefail  # Catch errors in pipes

# Capture all key=value args into an array
ARGS=("$@")

INSTALLER="${SUDO_USER:-${USER:-root}}"

# Get the directory of the current script
SCRIPT_DIR=$(dirname "$(readlink -f "$0")")

# Pre-requisites

pre_requisites() {

  echo "Ensuring MicroK8s configuration directory exists..."
  if [ ! -d "/var/snap/microk8s/common/" ]; then
      sudo mkdir -p /var/snap/microk8s/common/
      echo "Created /var/snap/microk8s/common/"
  else
      echo "/var/snap/microk8s/common/ already exists."
  fi

  if [ ! -f "/var/snap/microk8s/common/.microk8s.yaml" ]; then
      sudo cp microk8s-config.yaml /var/snap/microk8s/common/.microk8s.yaml
      echo "Copied microk8s-config.yaml to /var/snap/microk8s/common/.microk8s.yaml"
  else
      echo "Configuration file already exists at /var/snap/microk8s/common/.microk8s.yaml"
  fi
}

# Set permissions

permissions() {

  # Add execute permissions for the addon enable/disable scripts
  echo "Setting permissions for addon scripts..."
  find "$SCRIPT_DIR/addons" -type f -name "enable" -exec sudo chmod +x {} ';'
  find "$SCRIPT_DIR/addons" -type f -name "disable" -exec sudo chmod +x {} ';'

  # Set ownership
  sudo chown -R $INSTALLER:$INSTALLER "$SCRIPT_DIR"
}


# Install MicroK8s
install_mk8s() {

  if ! snap list | grep -q "microk8s"; then
      echo "Installing MicroK8s..."
      sudo snap install microk8s --classic --channel=1.30/stable
  else
      echo "MicroK8s is already installed."
  fi

  echo "Waiting for MicroK8s to be ready..."
  sudo microk8s status --wait-ready
}

# Configure Microk8s access

configure_access() {
  local _USER="${SUDO_USER:-$USER}" # Get correct user if the script is run via sudo

  # Add the user to the MicroK8s group 
  if groups $_USER | grep -q "microk8s"; then
      echo "User '$_USER' is already in the microk8s group."
  else
      sudo usermod -a -G microk8s $_USER
      echo "Added user '$_USER' to the microk8s group. Please log out and log back in for changes to take effect."
      echo "Or run: newgrp microk8s"
  fi

  # Set up kubectl when NOT root
  if [[ "$EUID" -ne 0 && ! -d "$HOME/.kube" ]]; then
    echo "Setting up kubeconfig directory..."
    sudo mkdir -p "$HOME/.kube"
    sudo chown -R $_USER:$_USER "$HOME/.kube"
  fi

  if ! snap aliases | grep -q "microk8s.kubectl"; then
      echo "Creating alias for kubectl..."
      sudo snap alias microk8s.kubectl kubectl
  else
      echo "Alias for kubectl already exists."
  fi
}

setup_addons_repo() {
    LINK_NAME="/var/snap/microk8s/common/addons/hmidev1"
    echo "Create symlink to set current folder as addon repo source"
    sudo ln -v -f -s "$SCRIPT_DIR" "$LINK_NAME"
    echo
    microk8s addons repo list
}

# Enable Microk8s addons
enable_addons() {
  echo "Checking and enabling required addons..."

  # todo - set these as package configuration options or env config options
  local ADDONS=("etcd" "mssql" "rmq" "seq" "env" "metrics-server")

  for ADDON in "${ADDONS[@]}"; do
      if ! microk8s status | grep -q "$ADDON.*enabled"; then
          echo "Enabling $ADDON addon..."
          echo "Running: microk8s enable $ADDON ${ARGS[*]}"
          microk8s enable "$ADDON" "${ARGS[@]}"
          echo "Enabled $ADDON addon."
      else
          echo "$ADDON addon is already enabled."
      fi
  done
}

extract_images_from_yaml() {
    local yaml_file="$1"
    grep -E "^\s*image:\s*" "$yaml_file" | sed 's/.*image:\s*["'"'"']*\([^"'"'"']*\)["'"'"']*.*/\1/'
}

preload_images_from_addon() {
    local addon="$1"
    local addon_dir="$SCRIPT_DIR/addons/$addon"

    echo "Processing addon: $addon"

    if [ ! -d "$addon_dir" ]; then
        echo "Addon directory not found: $addon_dir"
        return 1
    fi

    mapfile -t yaml_files < <(find "$addon_dir" -type f \( -name "*.yaml" -o -name "*.yml" \))

    if [ "${#yaml_files[@]}" -eq 0 ]; then
        echo "No YAML files found in $addon_dir"
        return
    fi

    declare -A unique_images
    declare -a pulled_images

    for file in "${yaml_files[@]}"; do
        while IFS= read -r image; do
            [ -n "$image" ] && unique_images["$image"]=1
        done < <(extract_images_from_yaml "$file")
    done

    if [ "${#unique_images[@]}" -eq 0 ]; then
        echo "No image references found in YAML files."
        return
    fi

    echo "Pulling images for addon: $addon"
    for image in "${!unique_images[@]}"; do
        if microk8s ctr images ls | grep -q "$image"; then
            echo "Image already present: $image"
        else
            echo "Pulling image: $image"
            if microk8s ctr images pull --plain-http "$image"; then
                pulled_images+=("$image")
            else
                echo "Warning: Failed to pull $image"
            fi
        fi
    done

    # Explicitly pull alpine regardless of detection
    echo "Ensuring 'alpine' base image is present..."
    if microk8s ctr images ls | grep -q "alpine-curl"; then
        echo "Alpine-curl image already present."
    else
        echo "Pulling alpine-curl image normally..."
        microk8s ctr images pull docker.io/byrnedo/alpine-curl:latest || echo "Warning: Failed to pull alpine"
    fi

    if [ "${#pulled_images[@]}" -gt 0 ]; then
        echo ""
        echo "Images pulled for addon '$addon':"
        for img in "${pulled_images[@]}"; do
            echo "  - $img"
        done
    else
        echo "No new images were pulled for addon '$addon'."
    fi

    echo "--------------------------------------"
}


echo "Starting MicroK8s setup and custom addon installation..."

pre_requisites

permissions

install_mk8s

setup_addons_repo

configure_access

enable_addons

preload_images_from_addon "ardvarc"
preload_images_from_addon "ardvarc-settings"

echo "MicroK8s setup and custom addons installation completed!"
