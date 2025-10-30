# Kernel source tree to use
KSRC := ../kernel

CIP_KERNELS := 4.4.y-cip 4.4.y-cip-rt 4.19.y-cip 4.19.y-cip-rt 5.10.y-cip 5.10.y-cip-rt 6.1.y-cip 6.1.y-cip-rt

# Full .config files provided, and the defconfig files generated from them
CONFIG_SRC := 4.4.y-cip/arm/siemens_am57xx-pxm3.config 4.4.y-cip/arm/siemens_dcu2.config 4.4.y-cip/x86/siemens_iot2000.config \
	4.4.y-cip-rt/x86/siemens_i386-rt.config \
	4.19.y-cip/arm/siemens_imx6.config 4.19.y-cip/x86/plathome_obsvx2.config 4.19.y-cip/x86/siemens_iot2000.config 4.19.y-cip/x86/toshiba_atom_baytrail_cip.config \
	4.19.y-cip-rt/x86/siemens_i386-rt.config
DEFCONFIG_GEN := $(CONFIG_SRC:%.config=%_defconfig)

# defconfig files provided, and the full .config files generated from them
DEFCONFIG_SRC := $(filter-out $(DEFCONFIG_GEN),$(wildcard */*/*_defconfig))
CONFIG_GEN := $(DEFCONFIG_SRC:%_defconfig=%.config)

# Lists of used sources
SOURCES_GEN := $(patsubst %.config,%.sources,$(CONFIG_SRC) $(CONFIG_GEN))

VERSIONS := $(wildcard [4-9].*)
CONFIG_ALL := $(patsubst %,%/all-enabled,$(VERSIONS))
SOURCES_ALL := $(patsubst %,%/all.sources,$(VERSIONS))

# All generated files *except* sources lists, which take a very long time to
# regenerate
ALL_GEN := $(DEFCONFIG_GEN) $(CONFIG_GEN) $(CONFIG_ALL)

all : $(sort $(ALL_GEN))
all_sources : $(sort $(ALL_GEN) $(SOURCES_GEN) $(SOURCES_ALL))
clean :
	rm -f $(ALL_GEN)
clean_sources :
	rm -f $(ALL_GEN) $(SOURCES_GEN) $(SOURCES_ALL)
.PHONY : all all_sources clean clean_sources

CROSS_COMPILE = $(shell scripts/cross-compile-prefix $(ARCH) $<)

# Convert full .config to defconfig
%_defconfig : VERSION = $(if $(findstring $(word 1,$(subst /, ,$@)),$(CIP_KERNELS)),$(word 1,$(subst /, ,$@)),$(subst -cip,,$(word 1,$(subst /, ,$@))))
%_defconfig : ARCH = $(word 2,$(subst /, ,$@))
$(DEFCONFIG_GEN) : %_defconfig : %.config
	cd $(KSRC) && git checkout linux-$(VERSION)
	cp $< $(KSRC)/.config
	cd $(KSRC) && $(MAKE) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) savedefconfig
	mv $(KSRC)/defconfig $@

# Convert defconfig to full .config
%.config : VERSION = $(if $(findstring $(word 1,$(subst /, ,$@)),$(CIP_KERNELS)),$(word 1,$(subst /, ,$@)),$(subst -cip,,$(word 1,$(subst /, ,$@))))
%.config : ARCH = $(word 2,$(subst /, ,$@))
$(CONFIG_GEN) : %.config : %_defconfig
	cd $(KSRC) && git clean -df && git checkout -f && git checkout linux-$(VERSION)
	cp $< $(KSRC)/arch/$(ARCH)/configs/temp_defconfig
	cd $(KSRC) && $(MAKE) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) temp_defconfig
	cd $(KSRC) && rm -f $(KSRC)/arch/$(ARCH)/configs/temp_defconfig
	mv $(KSRC)/.config $@

# Get used sources for .config
%.sources : VERSION = $(if $(findstring $(word 1,$(subst /, ,$@)),$(CIP_KERNELS)),$(word 1,$(subst /, ,$@)),$(subst -cip,,$(word 1,$(subst /, ,$@))))
%.sources : ARCH = $(word 2,$(subst /, ,$@))
$(SOURCES_GEN) : %.sources : %.config
	cd $(KSRC) && git checkout linux-$(VERSION)
	+scripts/get_used_sources.py $(KSRC) $< $(MFLAGS) \
		ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) > $@ \
		|| { rm -f $@ ; exit 1; }

%/all-enabled : export LC_ALL := C
%/all-enabled : VERSION = $(if $(findstring $*,$(CIP_KERNELS)),$*,$(subst -cip,,$*))
# Can't use $* to select dependencies, as automatic variables are not
# defined until the recipe runs
$(foreach version,$(VERSIONS),\
$(eval $(version)/all-enabled : $(filter $(version)/%,$(CONFIG_SRC) $(CONFIG_GEN)))\
)
%/all-enabled :
	cd $(KSRC) && git checkout linux-$(VERSION)
	scripts/kconfig_annotate.py $(KSRC) $^ > $@

# Can't use $* to select dependencies, as automatic variables are not
# defined until the recipe runs
$(foreach version,$(VERSIONS),\
$(eval $(version)/all.sources : $(filter $(version)/%,$(SOURCES_GEN)))\
)
%/all.sources :
	cat $^ | LC_ALL=C sort -u > $@

check : $(CONFIG_SRC) $(CONFIG_GEN)
	$(foreach config,$(sort $^), \
	scripts/show_warnings.py \
		$(word 1,$(subst /, ,$(config)))/warnings.yml \
		$(config) $(patsubst %.config,%.sources,$(config)); \
	)
.PHONY : check

CONTAINER_ENGINE_NAME = docker
mergedconfig_container:
ifeq (,$(shell command -v $(CONTAINER_ENGINE_NAME)))
	$(error "No $(CONTAINER_ENGINE_NAME) in $(PATH), consider setting the variable CONTAINER_ENGINE_NAME or installing a container engine.")
endif
	$(CONTAINER_ENGINE_NAME) build . -t $@:local

MERGE_KERNEL_VERSIONS ?= all
MERGE_KERNEL_ARCHS ?= all
KERNEL_MOUNTPOINT ?=
update_mergedconfig: mergedconfig_container
	$(CONTAINER_ENGINE_NAME) run --rm -v $(shell pwd):/src $(KERNEL_MOUNTPOINT) $<:local bash -x scripts/kconfig_cip_merge.sh -u -k ../linux -a $(MERGE_KERNEL_ARCHS) -v $(MERGE_KERNEL_VERSIONS)

.NOTPARALLEL:
