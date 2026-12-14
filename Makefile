# Makefile for the WNIX Operating System
.DEFAULT_GOAL := default

HOST ?= $(shell hostname -s)
LAPTOPS := turing kleene
# path: includes a freshly copied hardware file even before git add.
FLAKE ?= path:$(CURDIR)
ACTION ?= switch
WNIX_SOURCE ?= $(abspath ../../new-human-shell/wnix)

default: system

# Fetch the private desktop source with the caller's Git credentials.
$(LAPTOPS) $(addsuffix -stage-one,$(LAPTOPS)):
	nixos-rebuild --sudo --option extra-experimental-features 'nix-command flakes' --print-build-logs $(ACTION) --flake '$(FLAKE)#$@'

# Both spellings select exactly the same small system and home configuration.
$(addsuffix -simple,$(LAPTOPS)): %-simple: %-stage-one

system: $(HOST)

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
