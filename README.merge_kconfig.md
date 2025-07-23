# Merge cip kernel configs

To merge the different kernel target configuration to an combined test configuration the
script [kconfig_cip_merge.sh](./scripts/kconfig_cip_merge.sh) is used.

## Prerequisites

 - an Kernel repository containing:
  - the tree [linux-stable](https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git)
  - the tree [linux-cip](https://gitlab.com/cip-project/cip-kernel/linux-cip.git)
 - The tools
  - git
  - patched kconfiglib see 
  - build-essential
  - bison
  - flex

## Usage
The script (kconfig.py)[./scripts/kconfig.py] is can be used to merge multiple kernel
configuration files together. It is based on
https://github.com/zephyrproject-rtos/zephyr/blob/main/scripts/kconfig/kconfig.py.

This kconfig.py use [kconfiglib](https://github.com/ulfalizer/Kconfiglib/blob/master/kconfiglib.py) to for parsing and merging.

To merge the kernel configuration of one architecture and kernel version execute the
helper script kconfig_cip_merge.sh:

```bash
./scripts/kconfig_cip_merge.sh -k <path to Linux kernel> -a <architecture> -v <kernel version> -f "[additional configurations]"
```
e.g. for the x86 kernel version 6.1-cip with the kernel repo at ../linux:
```bash
./scripts/kconfig_cip_merge.sh -k ../linux/ -a x86 -v 6.1-cip -f merge_fixups/x86_fixes.cfg
```

It is also possible to regenerate all configurations with the following command:
```bash
./scripts/kconfig_cip_merge.sh -k ../linux/ -a all -v all
```

## Kconfiglib

To work with kernels > 5.13 the Kconfiglib needs to be from Debian trixie
or contain the following patch https://salsa.debian.org/python-team/packages/kconfiglib/-/blob/debian/master/debian/patches/0002-modules-property.patch?ref_type=heads.
See https://github.com/zephyrproject-rtos/Kconfiglib/issues/12.

# Setup for Auto update of cip_merged_config

It is possible to enable auto updating of the cip_merged_configs by [creating a project access token](https://docs.gitlab.com/user/project/settings/project_access_tokens/#create-a-project-access-token).The role of the project access token must be
__`Maintainer`__ and the [scope](https://docs.gitlab.com/user/project/settings/project_access_tokens/#scopes-for-a-project-access-token) must be __`write_registry`__ to push new commit from the CI pipeline.

The Token must be then used as value for the [project variable](https://docs.gitlab.com/ci/variables/#for-a-project) `GITLAB_TOKEN`. The __Visibility__ must be [`Masked`](https://docs.gitlab.com/ci/variables/#mask-a-cicd-variable). If the variable should be used in all branches __Protect variable__ must be off.

