#!/bin/bash

set -e  # Exit immediately if a command exits with a non-zero status
set -o pipefail  # Catch errors in pipes

pkg_dir=$1

env_dir=$2 
env_type=$3 
infra_dir=$4 

settings_repo=$5
settings_ref=$6
settings_spec=$7

spec_source=${settings_spec:-ARDVARCSettings.schema.json}

settings_file="settings.yml"
spec_file="settings.schema.json"
infra_file="infra.yml"
env_file="env.yml"

qry_version_type="versionDescriptor.versionType"
qry_version="versionDescriptor.version"
git_url="https://dev.azure.com/flanders/ARDVARC%20Onboard/_apis/git/repositories"


init() {

  if ! [[ -d "$pkg_dir" ]]; then
    mkdir -p "$pkg_dir"
  fi
}

set_repo_ref() {

  local IFS=":"
  read -ra ref_parts <<< "$settings_ref"
  local len=${#ref_parts[@]}

  if [[ $len -ne 2 ]]; then
    echo "invalid reference: $settings_ref. expected tag:<tag_name> or branch:<branch_name>" >&2
    return 1
  fi

  ref="&$qry_version_type=${ref_parts[0]}&$qry_version=${ref_parts[1]}"
}

download_file() {

  local url_path=$1
  local dest=$2

  if ! [[ -f "$dest" ]]; then
    echo "retrieving file from $git_url/$url_path"

    curl -L -u :"$API_AUTH" "$git_url/$url_path" -o "$dest"
  fi
}

import_settings_config() {
  
  ref=""
  if ! [[ -z "$settings_ref" ]]; then
    set_repo_ref
  fi

  local settings_path="$settings_repo/items?path=%2f_rel%2f$settings_file$ref"
  local settings_dest="$pkg_dir/$settings_file"
  download_file $settings_path $settings_dest

  local spec_path="$settings_repo/items?path=%2fspec%2f$spec_source$ref"
  local spec_dest="$pkg_dir/$spec_file"
  download_file $spec_path $spec_dest
}


# import_infra_config() {

#   local url_path="$infra_name/items?path=%2fenv%2f$env_type%2fenv.yml"
#   local dest="$bld_dir/$infra_file"

#   if ! [[ -f "$dest" ]]; then
#     echo "retrieving infra config from $git_url/$url_path"

#     curl -u :"$API_AUTH" "$git_url/$url_path" -o "$dest"
#   fi
# }

import_env_config() {

  local infra_config="$infra_dir/env/$env_type/env.yml" 
  local env_src="$env_dir/config"
  local dest="$pkg_dir/$env_file"

  if ! [[ -f "$dest" ]]; then
    echo "importing env config"
    cue export $infra_config $(find $env_src -type f -name '*.yml' | tr '\n' ' ') --out yaml -o "$dest" -f
  fi
}

init

import_settings_config

import_env_config