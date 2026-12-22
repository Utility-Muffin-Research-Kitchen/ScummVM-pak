# ScummVM content pak for Leaf.
#
# A clean clone of this repository plus Docker, make, and python3 is the whole
# toolchain. Nothing here reaches outside the repository: no sibling checkouts,
# no UMRK workspace layout, no locally built images. If a target of yours needs
# a path starting with ../, it does not belong in this file.
#
#   make core              build the pinned ScummVM libretro core (mlp1; long; cached)
#   make standalone        build the pinned standalone ScummVM and its codecs (mlp1; long; cached)
#   make core-xylem        build the pinned ScummVM libretro core (Xylem; long; cached)
#   make standalone-xylem  build the pinned standalone ScummVM and its codecs (Xylem; long; cached)
#   make package-platform  PLATFORM=mlp1|mlp1-xylem|rgdsplus-xylem
#   make package-mlp1      assemble build/package/ScummVM.pak
#   make dist-pakrat       zip all platforms and print SHA-256 sums
#   make dist-source       GPL corresponding-source archives for both shipped binaries
#   make validate          check pak.json against the content-pak contract
#   make test-wrapper      check the standalone launch wrapper (no build needed)
#   make check             validate + test-wrapper + package all platforms + validate strictly
#   make clean             remove build/ and dist/ outputs (keeps cached sources and builds)
#   make distclean         remove build/ and dist/ entirely, including the source clones

SHELL := /bin/bash
REPO_ROOT := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
PLATFORM ?= mlp1
BUILD ?= $(REPO_ROOT)/build
PACKAGE := $(BUILD)/package/ScummVM.pak
DIST := $(BUILD)/dist
ROOT_DIST := $(REPO_ROOT)/dist
ARTIFACT := $(DIST)/ScummVM.mlp1.pak.zip
STANDALONE_PKG := $(PACKAGE)/emulators/scummvm-standalone
XYLEM_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/xylem-toolchain@sha256:060271ce8aa5d90043ed1b753da5c76e459d2fbd28628a4bfa96e0ae7eff40e7
XYLEM_BUILD := $(BUILD)/xylem
# Pak Rat refuses a content package without a floor, and with it the catalog.
XYLEM_MIN_LEAF := 1.0.0
XYLEM_PACKAGE_mlp1-xylem := $(BUILD)/mlp1-xylem/package/ScummVM.pak
XYLEM_PACKAGE_rgdsplus-xylem := $(BUILD)/rgdsplus-xylem/package/ScummVM.pak

# The contract this pak is validated against: content-paks-v1, its schema, and
# its reference validator.
#
# It lives in `leaf-contracts`, which is public precisely so that a contract
# a third party is judged against is one they can read. CI pins a SHA; a local
# clone is fine for development. Nothing here needs UMRK credentials.
CONTRACT_REPO ?= https://github.com/Utility-Muffin-Research-Kitchen/leaf-contracts.git
CONTRACT_REF ?= 8150e52b6026d6111da078ee6c9901d11b5d5ccc
CONTRACT_DIR ?= $(BUILD)/contract

.PHONY: all core verify-core standalone verify-standalone core-xylem verify-core-xylem standalone-xylem verify-standalone-xylem package-platform package-mlp1 package-mlp1-xylem package-rgdsplus-xylem dist-pakrat dist-source validate test-wrapper check check-xylem clean distclean help

all: dist-pakrat

help:
	@sed -n '1,20p' $(lastword $(MAKEFILE_LIST))

core:
	@"$(REPO_ROOT)/core/build-core.sh"

verify-core:
	@FORCE=0 "$(REPO_ROOT)/core/build-core.sh"

standalone:
	@"$(REPO_ROOT)/standalone/build-standalone.sh"

verify-standalone:
	@FORCE=0 "$(REPO_ROOT)/standalone/build-standalone.sh"

core-xylem:
	@CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/core" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/core/build-core.sh"

verify-core-xylem:
	@FORCE=0 CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/core" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/core/build-core.sh"

standalone-xylem:
	@STANDALONE_LOCK="$(REPO_ROOT)/standalone/standalone.xylem.lock.json" \
		WORK_DIR="$(XYLEM_BUILD)/standalone-work" \
		OUT_DIR="$(XYLEM_BUILD)/standalone" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/standalone/build-standalone.sh"

verify-standalone-xylem:
	@FORCE=0 STANDALONE_LOCK="$(REPO_ROOT)/standalone/standalone.xylem.lock.json" \
		WORK_DIR="$(XYLEM_BUILD)/standalone-work" \
		OUT_DIR="$(XYLEM_BUILD)/standalone" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/standalone/build-standalone.sh"

package-platform:
	@case "$(PLATFORM)" in \
		mlp1) $(MAKE) package-mlp1 ;; \
		mlp1-xylem) $(MAKE) package-mlp1-xylem ;; \
		rgdsplus-xylem) $(MAKE) package-rgdsplus-xylem ;; \
		*) echo "unsupported ScummVM-pak platform: $(PLATFORM)" >&2; exit 1 ;; \
	esac

# The core's own upstream target supplies its data and .info file. The Leaf
# patch lets ScummVM read those immutable assets beside the core while keeping
# user-owned scummvm.ini in BIOS/.
#
# The standalone lane ships the unpatched ScummVM executable, its upstream
# `make install` data, and the licence notices for it and its static codecs.
# It bundles no shared libraries: everything it links is on the device.
package-mlp1: core standalone
	@rm -rf "$(PACKAGE)"
	@mkdir -p "$(PACKAGE)/cores" "$(PACKAGE)/info" "$(PACKAGE)/art"
	@cp "$(REPO_ROOT)/pak/pak.json" "$(PACKAGE)/pak.json"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM.png" "$(PACKAGE)/art/SCUMMVM.png"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-photo.png" "$(PACKAGE)/art/SCUMMVM-photo.png"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-grid.png" "$(PACKAGE)/art/SCUMMVM-grid.png"
	@cp "$(REPO_ROOT)/pak/art/GRID-ICON-SOURCE.md" "$(PACKAGE)/art/GRID-ICON-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-wordmark.png" "$(PACKAGE)/art/SCUMMVM-wordmark.png"
	@cp "$(REPO_ROOT)/pak/art/WORDMARK-SOURCE.md" "$(PACKAGE)/art/WORDMARK-SOURCE.md"
	@cp "$(BUILD)/core/scummvm_libretro.so" "$(PACKAGE)/cores/scummvm_libretro.so"
	@cd "$(PACKAGE)/cores" && unzip -q "$(BUILD)/core/scummvm.zip"
	@cp "$(BUILD)/core/scummvm_libretro.info" "$(PACKAGE)/info/scummvm_libretro.info"
	@mkdir -p "$(STANDALONE_PKG)/bin" "$(STANDALONE_PKG)/defaults"
	@cp "$(REPO_ROOT)/pak/emulators/scummvm-standalone/launch-game.sh" "$(STANDALONE_PKG)/launch-game.sh"
	@cp "$(REPO_ROOT)/pak/emulators/scummvm-standalone/defaults/scummvm.ini" "$(STANDALONE_PKG)/defaults/scummvm.ini"
	@cp "$(BUILD)/standalone/scummvm" "$(STANDALONE_PKG)/bin/scummvm"
	@chmod 755 "$(STANDALONE_PKG)/launch-game.sh" "$(STANDALONE_PKG)/bin/scummvm"
	@cp -R "$(BUILD)/standalone/share" "$(STANDALONE_PKG)/share"
	@cp -R "$(BUILD)/standalone/licenses" "$(STANDALONE_PKG)/licenses"
	@cp "$(REPO_ROOT)/LICENSES/CORE-LICENSE.txt" "$(PACKAGE)/LICENSE-CORE.txt"
	@cp "$(REPO_ROOT)/LICENSES/STANDALONE-LICENSE.txt" "$(PACKAGE)/LICENSE-STANDALONE.txt"
	@cp "$(REPO_ROOT)/pak/art/LICENSE-ASSETS.md" "$(PACKAGE)/art/LICENSE-ASSETS.md"
	@echo "packaged $(PACKAGE)"
	@echo "note: no launch.sh -- this is a pure content pak and is not listed in Apps."

define stage-xylem-package
	@rm -rf "$(XYLEM_PACKAGE_$(1))"
	@mkdir -p "$(XYLEM_PACKAGE_$(1))/cores" "$(XYLEM_PACKAGE_$(1))/info" "$(XYLEM_PACKAGE_$(1))/art"
	@python3 -c 'import json, pathlib, sys; m = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")); m["platform"] = sys.argv[2]; m["min_leaf_version"] = "$(XYLEM_MIN_LEAF)"; pathlib.Path(sys.argv[3]).write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")' \
		"$(REPO_ROOT)/pak/pak.json" "$(1)" "$(XYLEM_PACKAGE_$(1))/pak.json"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM.png" "$(XYLEM_PACKAGE_$(1))/art/SCUMMVM.png"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-photo.png" "$(XYLEM_PACKAGE_$(1))/art/SCUMMVM-photo.png"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-grid.png" "$(XYLEM_PACKAGE_$(1))/art/SCUMMVM-grid.png"
	@cp "$(REPO_ROOT)/pak/art/GRID-ICON-SOURCE.md" "$(XYLEM_PACKAGE_$(1))/art/GRID-ICON-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/SCUMMVM-wordmark.png" "$(XYLEM_PACKAGE_$(1))/art/SCUMMVM-wordmark.png"
	@cp "$(REPO_ROOT)/pak/art/WORDMARK-SOURCE.md" "$(XYLEM_PACKAGE_$(1))/art/WORDMARK-SOURCE.md"
	@cp "$(XYLEM_BUILD)/core/scummvm_libretro.so" "$(XYLEM_PACKAGE_$(1))/cores/scummvm_libretro.so"
	@cd "$(XYLEM_PACKAGE_$(1))/cores" && unzip -q "$(XYLEM_BUILD)/core/scummvm.zip"
	@cp "$(XYLEM_BUILD)/core/scummvm_libretro.info" "$(XYLEM_PACKAGE_$(1))/info/scummvm_libretro.info"
	@mkdir -p "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/bin" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/defaults"
	@cp "$(REPO_ROOT)/pak/emulators/scummvm-standalone/launch-game.sh" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/launch-game.sh"
	@cp "$(REPO_ROOT)/pak/emulators/scummvm-standalone/defaults/scummvm.ini" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/defaults/scummvm.ini"
	@cp "$(XYLEM_BUILD)/standalone/scummvm" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/bin/scummvm"
	@chmod 755 "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/launch-game.sh" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/bin/scummvm"
	@cp -R "$(XYLEM_BUILD)/standalone/share" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/share"
	@cp -R "$(XYLEM_BUILD)/standalone/licenses" "$(XYLEM_PACKAGE_$(1))/emulators/scummvm-standalone/licenses"
	@cp "$(REPO_ROOT)/LICENSES/CORE-LICENSE.txt" "$(XYLEM_PACKAGE_$(1))/LICENSE-CORE.txt"
	@cp "$(REPO_ROOT)/LICENSES/STANDALONE-LICENSE.txt" "$(XYLEM_PACKAGE_$(1))/LICENSE-STANDALONE.txt"
	@cp "$(REPO_ROOT)/pak/art/LICENSE-ASSETS.md" "$(XYLEM_PACKAGE_$(1))/art/LICENSE-ASSETS.md"
	@echo "packaged $(XYLEM_PACKAGE_$(1))"
endef

package-mlp1-xylem: core-xylem standalone-xylem
	$(call stage-xylem-package,mlp1-xylem)

package-rgdsplus-xylem: core-xylem standalone-xylem
	$(call stage-xylem-package,rgdsplus-xylem)

dist-pakrat: package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	@mkdir -p "$(DIST)" "$(ROOT_DIST)"
	@rm -f "$(ARTIFACT)" "$(ROOT_DIST)/ScummVM.mlp1.pak.zip" "$(ROOT_DIST)/ScummVM.mlp1-xylem.pak.zip" "$(ROOT_DIST)/ScummVM.rgdsplus-xylem.pak.zip"
	@cd "$(BUILD)/package" && zip -q -r -X "$(ARTIFACT)" "ScummVM.pak"
	@cp "$(ARTIFACT)" "$(ROOT_DIST)/ScummVM.mlp1.pak.zip"
	@cd "$(BUILD)/mlp1-xylem/package" && zip -q -r -X "$(ROOT_DIST)/ScummVM.mlp1-xylem.pak.zip" "ScummVM.pak"
	@cd "$(BUILD)/rgdsplus-xylem/package" && zip -q -r -X "$(ROOT_DIST)/ScummVM.rgdsplus-xylem.pak.zip" "ScummVM.pak"
	@python3 -c 'import hashlib, sys; [print("sha256", hashlib.sha256(open(p, "rb").read()).hexdigest(), p) for p in sys.argv[1:]]' \
		"$(ARTIFACT)" \
		"$(ROOT_DIST)/ScummVM.mlp1-xylem.pak.zip" \
		"$(ROOT_DIST)/ScummVM.rgdsplus-xylem.pak.zip"
	@echo "wrote $(ARTIFACT)"
	@echo "wrote $(ROOT_DIST)/ScummVM.mlp1-xylem.pak.zip"
	@echo "wrote $(ROOT_DIST)/ScummVM.rgdsplus-xylem.pak.zip"

# GPL corresponding source for the exact binaries this repo ships. Publish the
# archives next to the artifact; a written offer is weaker than the source.
dist-source:
	@mkdir -p "$(DIST)"
	@python3 "$(REPO_ROOT)/scripts/make-source-archive.py" \
		--lock "$(REPO_ROOT)/core/core.lock.json" \
		--source "$(BUILD)/scummvm-src" \
		--output "$(DIST)/scummvm-corresponding-source.tar.gz" \
		--lock-name leaf-core.lock.json
	@python3 "$(REPO_ROOT)/scripts/make-source-archive.py" \
		--lock "$(REPO_ROOT)/standalone/standalone.lock.json" \
		--source "$(BUILD)/scummvm-standalone-src" \
		--output "$(DIST)/scummvm-standalone-corresponding-source.tar.gz" \
		--lock-name leaf-standalone.lock.json \
		--source-prefix "scummvm-standalone" \
		--downloads "$(BUILD)/downloads"
	@cp "$(REPO_ROOT)/core/core.lock.json" "$(DIST)/core.lock.json"
	@cp "$(REPO_ROOT)/standalone/standalone.lock.json" "$(DIST)/standalone.lock.json"
	@cp "$(REPO_ROOT)/core/core.xylem.lock.json" "$(DIST)/core.xylem.lock.json"
	@cp "$(REPO_ROOT)/standalone/standalone.xylem.lock.json" "$(DIST)/standalone.xylem.lock.json"
	@python3 -c "import hashlib,sys;p=sys.argv[1];print('sha256', hashlib.sha256(open(p,'rb').read()).hexdigest())" \
		"$(DIST)/scummvm-corresponding-source.tar.gz"
	@python3 -c "import hashlib,sys;p=sys.argv[1];print('sha256', hashlib.sha256(open(p,'rb').read()).hexdigest())" \
		"$(DIST)/scummvm-standalone-corresponding-source.tar.gz"
	@echo "wrote $(DIST)/scummvm-corresponding-source.tar.gz"
	@echo "wrote $(DIST)/scummvm-standalone-corresponding-source.tar.gz"
	@echo "core archive includes the exact ScummVM, libretro-deps, and libretro-common commits"
	@echo "standalone archive includes ScummVM, the codec sources and patches, and the build scripts"

$(CONTRACT_DIR):
	@mkdir -p "$(BUILD)"
	@echo "fetching contract $(CONTRACT_REF) from $(CONTRACT_REPO)"
	@(git init -q "$(CONTRACT_DIR)" && \
	  git -C "$(CONTRACT_DIR)" fetch -q --depth 1 "$(CONTRACT_REPO)" "$(CONTRACT_REF)" && \
	  git -C "$(CONTRACT_DIR)" checkout -q --detach FETCH_HEAD) \
		|| (rm -rf "$(CONTRACT_DIR)"; \
		    echo ""; \
		    echo "could not fetch the content-pak contract." >&2; \
		    echo "" >&2; \
		    echo "  It lives in the public leaf-contracts repository. If you have" >&2; \
		    echo "  a local clone, point at it:" >&2; \
		    echo "" >&2; \
		    echo "      make validate CONTRACT_DIR=/path/to/leaf-contracts" >&2; \
		    echo "" >&2; \
		    echo "  Otherwise check your network. Every other target in this" >&2; \
		    echo "  repository is self-contained and still works offline:" >&2; \
		    echo "      make core / standalone / package-mlp1 / dist-pakrat / dist-source" >&2; \
		    echo "" >&2; \
		    exit 1)

validate: | $(CONTRACT_DIR)
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(REPO_ROOT)/pak"

test-wrapper:
	@sh "$(REPO_ROOT)/tests/test-wrapper.sh"

check-xylem: validate test-wrapper package-mlp1-xylem package-rgdsplus-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_mlp1-xylem)" --packaged --platform mlp1-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_rgdsplus-xylem)" --packaged --platform rgdsplus-xylem

check: validate test-wrapper package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(PACKAGE)" --packaged --platform mlp1
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_mlp1-xylem)" --packaged --platform mlp1-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_rgdsplus-xylem)" --packaged --platform rgdsplus-xylem

clean:
	@rm -rf "$(BUILD)/package" "$(BUILD)/mlp1-xylem" "$(BUILD)/rgdsplus-xylem" "$(BUILD)/dist" "$(ROOT_DIST)" "$(BUILD)/contract"

distclean:
	@rm -rf "$(BUILD)" "$(ROOT_DIST)"
