#!/bin/bash

set -e  # Exit immediately if a command exits with a non-zero status
set -o pipefail  # Catch errors in pipes


pkg_dir=$1

env_dir=$2 
env_type=$3 
infra_dir=$4 
bld_dir_arg=$5

env_config="$pkg_dir/env.yml"
settings_config="$pkg_dir/settings.yml"

curr_dir=$(dirname "$(readlink -f "$0")")

bld_dir_version=${BLD_VERSION:-".pkg"} 
bld_dir=${bld_dir_arg:-"$curr_dir/$bld_dir_version"}


init() {

  if ! [[ -d "$pkg_dir" ]]; then
    mkdir -p "$pkg_dir"
  fi
  if ! [[ -d "$bld_dir" ]]; then
    mkdir -p "$bld_dir"
  fi
}

copy_scripts() {
  echo "copying scripts"
 
  files=$(find $curr_dir/scripts -type f -name "*" | tr '\n' ' ')
  local IFS=' '
  read -ra scripts <<< "$files"

  for src in "${scripts[@]}"
  do
    local file=$(basename "$src")
    local dest="$pkg_dir/$file"

    if ! [[ -f "$dest" ]]; then
      cp -v $src $dest
    fi
  done
}

finalise() {
  echo "removing tmp dir"
  # if [[ -d "$bld_dir" ]]; then
  #   rm -dRf $bld_dir
  # fi
}


init

source "$curr_dir/build/build.sh"  

source "$curr_dir/pkg/package.sh" 

copy_scripts

finalise

