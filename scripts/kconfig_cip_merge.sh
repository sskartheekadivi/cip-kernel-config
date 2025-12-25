#!/usr/bin/env bash
set -e

usage() {
	echo "This script merges the cip kernel configurations into one."
	echo "Usage: $0 -k <kernel_dir> -a <arch> -v <kernel_version> [-f kconfig_files]"
	echo "  kernel_dir: path to the kernel source directory"
	echo "  arch: architecture of the kernel"
	echo "  kernel_version: version of the kernel"
	echo "  kconfig_files: list of kconfig files to merge"
	exit 1
}

script_dir=$(dirname "$(readlink -f "$0")")
git_top_level_dir=$(git -C "$script_dir" rev-parse --show-toplevel)
generate_merged_config() {
	local KERNEL_SRC_DIR="$1"
	local ARCH="$2"
	local KERNEL_VERSION_DIR="$3"
	local additional_configs="$4"
	local current_dir=""
	current_dir=$(pwd)

	case $KERNEL_VERSION_DIR in
		*cip|*rt)
			local KERNEL_VERSION_POSTFIX=-${KERNEL_VERSION_DIR#*-}
			local KERNEL_VERSION=${KERNEL_VERSION_DIR%%-*}
			;;
		*)
			local KERNEL_VERSION="${KERNEL_VERSION_DIR}"
			;;
	esac
	local MAJOR=""
	MAJOR=$(cut -d. -f1 <<<"$KERNEL_VERSION")
	local MINOR=""
	MINOR=$(cut -d. -f2 <<<"$KERNEL_VERSION")
	local KERNEL_VERSION="${MAJOR}.${MINOR}"
	local KERNEL_CONFIG_REPO="${KERNEL_CONFIG_REPO:-.}"
	def_configs=$(find "$KERNEL_CONFIG_REPO"/"$KERNEL_VERSION".y"$KERNEL_VERSION_POSTFIX"/"$ARCH" -name "*_defconfig")
	export 	ARCH
	export 	SRCARCH="$ARCH"

	# we nee to export these variables to make kconfig.py work
	# as the variables are used by the  kernel Kconfig files
	# as the content is not important set them to some sane dummy values
	export  CC=gcc
	export  LD=ld
	export  OBjCOPY=objcopy
	export  RUSTC=rustc
	export  BINDGEN=bindgen
	export  KSRC=$KERNEL_SRC_DIR
	export  srctree=$KERNEL_SRC_DIR

	kernel_tags=$(git  -C "$KERNEL_SRC_DIR" tag -l "v$KERNEL_VERSION*")
	case  $KERNEL_VERSION_POSTFIX  in
		*cip)
			filtered_tags=$(echo "$kernel_tags" | grep -E "v${MAJOR}.${MINOR}[\.]+[0-9]*-cip[0-9]+$")
			;;
		*cip-rt)
			filtered_tags=$(echo "$kernel_tags" | grep -E "v${MAJOR}.${MINOR}[\.]+[0-9]*-cip[0-9]+-rt[0-9]+$")
			;;
		*rt)
			filtered_tags=$(echo "$kernel_tags" | grep -E "v${MAJOR}.${MINOR}[\.]+[0-9]*-rt[0-9]+$")
			;;
		"")
			filtered_tags=$(echo "$kernel_tags" | grep -E "^v${MAJOR}.${MINOR}(\.[0-9]+)?(-rc[0-9]+)?$")
			;;
		*)
			echo "unkown $KERNEL_VERSION_POSTFIX"
			;;
	esac
	if [ -z "$filtered_tags" ]; then
		if [ "${USE_COMMIT}" = "true" ]; then
			kernel_branch=$(git  -C "$KERNEL_SRC_DIR" branch -r | grep -E "^[^/]+./linux-$KERNEL_VERSION_DIR$" | tr -d '[:blank:]')
			checkout_target=$(git -C "$KERNEL_SRC_DIR" rev-parse "$kernel_branch")
		fi
	else
		# exclude rc
		exclude_rc="$( echo "$filtered_tags" | grep -v rc | tr -d '[:blank:]')"
		if [ -n "$exclude_rc" ];then
			filtered_tags="$exclude_rc"
		fi
		checkout_target="$( echo "$filtered_tags" | sort -V | tail -n 1)"
	fi
	if [ -z "$checkout_target" ]; then
		echo "no release found for kernel version: '$KERNEL_VERSION'"
		exit 1
	fi
	merge_identifer="${KERNEL_VERSION_DIR}_${ARCH}"
	git  -C "$KERNEL_SRC_DIR" checkout "$checkout_target"
	CONFIGS_DIR=$(mktemp -d)
	for defconfig in $def_configs; do
		# skip merged_config_defconfig, to get stable results
		if [ "$(basename "$defconfig")" = "cip_merged_defconfig" ]; then
			continue
		fi
		defconfig_path="$KERNEL_SRC_DIR"/arch/"$ARCH"/configs/prepare_merge_defconfig
		cp "$defconfig" "$defconfig_path"
		pushd "$KERNEL_SRC_DIR" || exit 1
		make prepare_merge_defconfig
		cp .config "$CONFIGS_DIR"/$(basename "$defconfig")
		git clean -xdf
		popd || exit
	done
	configs=$(find "$CONFIGS_DIR" -name "*_defconfig"  -print0 | sort -z | xargs -r0 )
	"$script_dir"/kconfig.py $(readlink -f "$KERNEL_SRC_DIR"/Kconfig) \
		--handwritten-input-configs \
		"$current_dir/merged_config_$merge_identifer" \
		"$current_dir/parsed_kconfig_files_$merge_identifer" \
		$configs 2>&1 | tee -p "$current_dir"/merged_config_"$merge_identifer".log
	if [ ! -f "$current_dir/merged_config_$merge_identifer" ]; then
		echo "could not generate the configuration for $merge_identifer"
		exit 1
	fi
	for cfg in ${additional_configs}; do
		cat "$cfg" >> "$current_dir/merged_config_$merge_identifer"
	done
	cp  "$current_dir/merged_config_$merge_identifer" "$KERNEL_SRC_DIR"/.config
	pushd "$KERNEL_SRC_DIR" || exit 1
	make  savedefconfig
	cp  defconfig "$current_dir/merged_defconfig_$merge_identifer"
	git clean -xdf
	popd || exit 1

	if [ "${ENABLE_DIFFS}" = "true" ]; then
		diff_location="$current_dir"/"$KERNEL_VERSION${KERNEL_VERSION_POSTFIX}"

		mkdir -p "${diff_location}"
		for  config in $configs; do
			config_name="$(basename "$config")"

			case $config_name in
				*.cfg)
					continue
					;;
				*)
					true
					;;
			esac
			cp "$config" "$KERNEL_DIR"/arch/"$ARCH"/configs/"$config_name"
			pushd "$KERNEL_DIR" || exit 1
			make "$config_name"
			"$KERNEL_SRC_DIR"/scripts/diffconfig "$KERNEL_SRC_DIR"/.config "$current_dir/merged_config_${merge_identifer}"  > \
				"$diff_location/diff_config_${merge_identifer}_$(basename "$config")"
			git restore "$KERNEL_DIR"/arch/"$ARCH"/configs/"$config_name"
			popd || exit 1
			"$KERNEL_SRC_DIR"/scripts/diffconfig "$config" "$current_dir/merged_defconfig_${merge_identifer}"  > \
				"$diff_location/diff_defconfig_${merge_identifer}_$(basename "$config")"
		done
	fi
	rm -rf "$CONFIGS_DIR"
}

while getopts ":a:cdf:hk:uv:" option; do
   case $option in
      h)
         usage
	 ;;
      k)
	KERNELDIR=$OPTARG
	;;
      a)
	case $OPTARG in
	arm|arm64|x86|riscv)
		 KERNELARCH=$OPTARG
		;;
	all)
		KERNELARCH="arm arm64 riscv x86"
		;;
	*)
		echo "unknown kernel architecture: $OPTARG"
		exit 1
		;;
	esac
	;;
      f)
	CONFIGFIXES=$OPTARG
	;;
      v)
	case $OPTARG in
	all)
		KERNELVERSION=$(find "$git_top_level_dir" \
			\( -path .git -prune -o \
			-path "${git_top_level_dir}"/.git -prune \
					\) -o -iname "[0-9].[0-9]*")
		;;
	*)
		KERNELVERSION=$OPTARG
		for version in $KERNELVERSION; do
			if [ ! -d "$version" ]; then
				echo "unknown kernel version: $version"
				exit 1
			fi
		done
		;;
	esac
	;;
      d)
	ENABLE_DIFFS=true
	;;
      c)
	COPY_ONLY=true
	;;
      u)
	USE_COMMIT=true
	;;
      *)
	usage
	;;
   esac
done
if [ "$COPY_ONLY" != "true" ]; then
	if [ ! -d "$KERNELDIR" ]; then
		echo "Kernel directory $KERNELDIR does not exist"
		exit 1
	fi
fi

if [ -z "$KERNELVERSION" ]; then
	echo "Kernel version is missing is missing"
	exit 1
fi

if [ -z "$KERNELARCH" ]; then
	echo "Kernel architecture is missing is missing"
	exit 1
fi

for kernel_version_dir in $KERNELVERSION; do
	kernel_version=$(basename "$kernel_version_dir")
	case $kernel_version in
	*-rt)
		true
	;;
	*)
	for arch in $KERNELARCH; do
		fixup=""
		if [ "$COPY_ONLY" != "true" ]; then
			if [ -f "merge_fixups/${arch}_fixes.cfg" ]; then
				fixup="merge_fixups/${arch}_fixes.cfg"
				if [ "$fixup" != "$CONFIGFIXES" ]; then
					fixup="$fixup $CONFIGFIXES"
				fi
			fi
			if [ -d "$kernel_version/$arch" ]; then
				generate_merged_config "$KERNELDIR" "$arch" "$kernel_version" "$fixup"
			fi
		fi
		result="merged_defconfig_${kernel_version}_${arch}"
		if [ -f "$result" ]; then
			cp "${result}" "${kernel_version_dir}/${arch}/cip_merged_defconfig"
		fi
	done
	;;
	esac
done
