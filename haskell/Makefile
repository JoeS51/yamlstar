include ../common/init.mk
include $(COMMON)/common.mk

# Haskell/Cabal configuration
CABAL := cabal

# Build directory for cleaning
MAKES-CLEAN := \
  dist-newstyle \
  .cabal \

# Extra library and include paths for libyamlstar
export LIBRARY_PATH := $(ROOT)/libyamlstar/lib:$(LIBRARY_PATH)
export C_INCLUDE_PATH := $(ROOT)/libyamlstar/lib:$(C_INCLUDE_PATH)
export DYLD_LIBRARY_PATH := $(ROOT)/libyamlstar/lib:$(DYLD_LIBRARY_PATH)

# Cabal configure options
CABAL_OPTS := \
  --extra-lib-dirs=$(ROOT)/libyamlstar/lib \
  --extra-include-dirs=$(ROOT)/libyamlstar/lib


build: $(LIBYAMLSTAR-SO)
	$(CABAL) build $(CABAL_OPTS)

test: $(LIBYAMLSTAR-SO)
	$(CABAL) test $(CABAL_OPTS)$(if $v, --test-show-details=direct)

repl: $(LIBYAMLSTAR-SO)
	$(CABAL) repl $(CABAL_OPTS)

clean::
	$(CABAL) clean
	$(RM) -r dist-newstyle

.PHONY: build test repl clean
