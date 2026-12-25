# Makefile for the WNIX Operating System
.DEFAULT_GOAL := default

HOST ?= $(shell hostname -s)
LAPTOPS := turing
# path: includes a freshly copied hardware file even before git add.
FLAKE ?= path:$(CURDIR)
ACTION ?= switch
WNIX_SOURCE ?= $(abspath ../../new-human-shell/wnix)
LINUX ?= $(abspath ../../new-human-shell/linux)
linux-input = $(if $(realpath .linux-$(1)),--override-input linux path:$(realpath .linux-$(1)))

# Plain make follows the live build, even if a previous snapshot still exists.
ifneq ($(and $(filter $(HOST),$(LAPTOPS)),$(wildcard $(LINUX)/arch/x86/boot/bzImage)),)
default: linux
	$(MAKE) system
else
default: linux-input =
default: system
endif

# Fetch the private desktop source with the caller's Git credentials.
$(LAPTOPS) $(addsuffix -stage-one,$(LAPTOPS)):
	nixos-rebuild --sudo --option extra-experimental-features 'nix-command flakes' --print-build-logs $(ACTION) --flake '$(FLAKE)#$@' $(call linux-input,$@)

# Both spellings select exactly the same small system and home configuration.
$(addsuffix -simple,$(LAPTOPS)): %-simple: %-stage-one

system: $(HOST)

# Import an existing build. Keep the normal generation as the boot default.
.PHONY: linux linux-boot linux-check
linux:
	./os/linux/stage "$(HOST)" "$(LINUX)"

linux-boot: linux
	$(MAKE) system ACTION=boot

linux-check:
	@test -e .linux-$(HOST)/release || { echo "Run make linux first." >&2; exit 1; }
	@set -eu; release=$$(cat .linux-$(HOST)/release); \
	system=$$(nix build --no-link --print-out-paths $(call linux-input,$(HOST)) \
		'$(FLAKE)#nixosConfigurations.$(HOST).config.system.build.toplevel'); \
	ld="$$system/specialisation/LD"; \
	cmp .linux-$(HOST)/bzImage "$$ld/kernel"; \
	test -s "$$ld/kernel-modules/lib/modules/$$release/modules.dep"; \
	for entry in "$$system" "$$ld"; do \
		test -s "$$entry/initrd"; \
		modules="$$entry/kernel-modules"; \
		version=$$(basename "$$modules"/lib/modules/*); \
		magic=$$(modinfo -b "$$modules" -k "$$version" -F vermagic rubberhose); \
		test "$${magic%% *}" = "$$version"; \
		grep -Fxq rubberhose "$$entry/etc/modules-load.d/nixos.conf"; \
		echo "Verified Rubberhose for Linux $$version in $$entry"; \
	done

x:
	cat flake.nix configuration.nix home/jason.nix | xc

localhost:
	@if [ "$(USER)" != "nix-on-droid" ]; then echo "This doesn't look like a phone"; exit 1; fi
	nix-on-droid switch --flake '$(FLAKE)#localhost'

# On the laptops, NixOS activates Home Manager and installs its packages.
ifneq ($(filter $(HOST),$(LAPTOPS)),)
home: system
else
home:
	home-manager switch -b backup --flake '$(FLAKE)#$(HOST)'
endif

.PHONY: update-talk
update-talk:
	mkdir -p desktops/talk
	cd "$(WNIX_SOURCE)/tools/cinnamon" && cp wnix-talk.c voxtype.toml whisper-model "$(CURDIR)/desktops/talk/"

update-wnix:
	test -f "$(WNIX_SOURCE)/installer/package.nix"
	mkdir -p overlay/src/bin/wnix
	rsync -a --delete --exclude=__pycache__/ "$(WNIX_SOURCE)/installer/" overlay/src/bin/wnix/

# Evaluate full bootable systems and activation scripts without installing anything.
check:
	@set -e; for host in $(LAPTOPS) $(addsuffix -stage-one,$(LAPTOPS)); do \
		nix --extra-experimental-features 'nix-command flakes' eval --raw \
			'$(FLAKE)#nixosConfigurations.'$$host'.config.system.build.toplevel.drvPath'; \
		printf '\n'; \
	done

luna:
	sudo -iu $@ -- home-manager switch -b backup --refresh --flake "github:notarealdeveloper/nix#luna"

.PHONY: default system home check update-wnix x luna localhost $(LAPTOPS) $(addsuffix -stage-one,$(LAPTOPS)) $(addsuffix -simple,$(LAPTOPS))


.PHONY: db
db: ; @cat -- EDITING.md
