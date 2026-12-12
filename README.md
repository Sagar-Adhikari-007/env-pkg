
# packaging

This repo builds a microk8s package for a specified environment instance e.g. hmidev1.
The process is described in the [doc](https://flanders.atlassian.net/wiki/spaces/A/pages/3115221020/Design).
The built package is published to Azure Devops as an artifact.

The entrypoint for the ci is the ci_import.sh and ci_package.sh.
The packaging process uses a temp directory to store build and package temp files, this must be within the env-pkg cue module.


## addons - upgrading existing installations

Microk8s addons support git version updates (see microk8s-config.yml). The infra `addon`s should be in a versioned in a separate repository as they will be more stable. The updates can then be applied (and rolled back) using git.
Addons take arguments (see package parameters) - these can be used to control the flow. i.e. initial install vs update. 


## package parameters

Define package variables and defaults in the `env.yml#/env/config/variables` configuration yaml.
These, and those passed to the install.sh, passed to the addons.
e.g.sudo bash install.sh EQUIPMENT_IDENTIFIER=DR909

### etcd

The below arguments specify to join an existing cluster.
> join ETCD_NAME=xxx SERVER_URL=xxx DEVICE_URL=xxx


## future
- see env-infra README for removing the need for the `build/` packages
- packaging logic stages generate package-specific output. a previous stage should output the deployment yaml in a form that can be deployed directly (without packaging). 
- currently the dependent repos are cloned. These can be referenced without cloning.

