#!/bin/bash

set -e
set -o pipefail

# Ensure /snap/bin is in PATH so microk8s command can be found
export PATH=$PATH:/snap/bin

# Print usage if no parameters
usage() {
  echo "Usage: $0 KEY1=VALUE1 KEY2=VALUE2 ..."
  echo "Example: $0 EQUIPMENT_IDENTIFIER=DR111 PLCOptions__Gateway=10.19.8.7 PLCOptions__Path=1,11"
  exit 1
}

if [[ $# -eq 0 ]]; then
  usage
fi

# Collect all parameters
PARAMS=("$@")

# List of app-specific addons to enable
ADDONS=("ardvarc-settings" "ardvarc")

for ADDON in "${ADDONS[@]}"; do
  # Use full path to microk8s
  if ! /snap/bin/microk8s status | grep -q "$ADDON.*enabled"; then
    echo "Enabling addon: $ADDON with params: ${PARAMS[*]}"
    /snap/bin/microk8s enable "$ADDON" "${PARAMS[@]}"
    echo "Enabled $ADDON!"
  else
    echo "$ADDON is already enabled."
  fi
done

# Refresh Kubernetes CA certificate
echo "Refreshing Kubernetes CA certificate with: sudo /snap/bin/microk8s refresh-certs -e ca.crt"
sudo /snap/bin/microk8s refresh-certs -e ca.crt
