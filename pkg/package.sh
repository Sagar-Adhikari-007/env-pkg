#!/bin/bash

set -e  # Exit immediately if a command exits with a non-zero status
set -o pipefail  # Catch errors in pipes

pkg_bld="$bld_dir/pkg"
tmp_dir="$pkg_bld/tmp"

set_file() {
  local file=$1
  echo "package pkg" > $file
}

init() {  
  if ! [[ -d "$tmp_dir" ]]; then
    mkdir -p "$tmp_dir"
  fi  
}


package_config() {
  echo "packaging config"

  local dest="$pkg_bld/config.cue"
  set_file $dest
  cue eval "./pkg/config/..." --with-context -l '#spec:' "$env_config" -c -e pkg >> "$dest" 
}

package_addon() {
  local addon=$1  
  local dest="$pkg_bld/$addon.cue"
  echo "packaging addon $addon"  
  set_file $dest
  cue eval "./pkg/addons/$addon/..." --with-context -l '#spec:' "$env_config" -c -e pkg >> "$dest"  
}

package_app() {
  echo "packaging addon app"

  local dep_file="$tmp_dir/app-deploy.cue"
  local env_name
  env_name=$(cue export "$env_config" -e env.name --out text)

  if [[ "$env_name" == "srvprod" ]]; then
    echo "skipping app deploy for $env_name"
    echo "app: {}" > "$dep_file"
  else
    cue eval ./pkg/addons/app/app.cue --with-context -l "#spec:" "$env_config" -c -o "$dep_file" -f
  fi

  local dest="$pkg_bld/app.cue"
  set_file $dest
  cue eval ./pkg/addons/app/addon-app.cue "$dep_file" -c -e pkg >> "$dest"
}

package_settings() {
  echo "packaging addon settings"

  local dep_file="$tmp_dir/settings-deploy.cue"
  local dep_dir="./pkg/addons/settings"
  cue import "$settings_config" -l '#kvi:' -o - | cue eval "$dep_dir/input/input.cue" -l '#spec:' "$env_config" -c - | cue eval "$dep_dir/output/output.cue" -e out -o "$dep_file" -f -

  local dest="$pkg_bld/settings.cue"
  set_file $dest
  cue eval ./pkg/addons/settings/addon-settings.cue "$dep_file" -c -e pkg >> "$dest" 
}

run_cmd() {
  echo "running package tasks"

  local tool_file="pkg_tool.cue"
  if ! [[ -f "$pkg_bld/$tool_file" ]]; then
    cp "$curr_dir/pkg/$tool_file" "$pkg_bld/"
  fi
  
  (cd "$pkg_bld" && cue cmd -t infra=$infra_dir -t env=$env_type -t src="$env_dir" -t pkg="$pkg_dir" package)
}

init

package_config
package_addon "infra"
package_addon "env"
package_app
package_settings

run_cmd
