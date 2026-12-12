#!/bin/bash

set -e  # Exit immediately if a command exits with a non-zero status
set -o pipefail  # Catch errors in pipes

bld_tmp="$bld_dir/bld"

init() {
  if ! [[ -d "$bld_tmp" ]]; then
    mkdir -p "$bld_tmp"
  fi 
}

set_file() {
  local file=$1
  echo "package bld" > $file
}

build_addon() {  

  local addon=$1  
  local dest="$bld_tmp/$addon.cue"

  echo "building addon $addon"

  set_file $dest

  cue eval "./build/$addon/..." --with-context -l '#spec:' "$env_config" -c -e build >> "$dest"
}

run_cmd() {
  echo "running build tasks"

  local tool_file="build_tool.cue"
  if ! [[ -f "$bld_tmp/$tool_file" ]]; then
    cp "$curr_dir/build/$tool_file" "$bld_tmp/"
  fi

  (cd "$bld_tmp" && cue cmd -t infra=$infra_dir -t env=$env_type build)  
}


init

build_addon "etcd"
build_addon "mssql"
build_addon "rmq"
build_addon "seq"

run_cmd