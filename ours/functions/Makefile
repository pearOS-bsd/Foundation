# Foundation function layer: build ours with the pear_ prefix and diff it
# against the Foundation of the host (macOS: Apple's; FreeBSD: whatever is installed).
CC ?= clang
OBJCFLAGS ?= -fobjc-arc -Wall -Wno-deprecated-declarations -g -O1
SRC = $(wildcard src/*.m)
TEST = test/fn_diff.m test/fn_runtime.m
FOUNDATION_LDFLAGS ?= -framework Foundation

.PHONY: test clean
test: build/fn_diff
	./build/fn_diff

build/fn_diff: $(SRC) $(TEST) $(wildcard src/*.inc) include/pear_rename.h test/pear_decl.h test/constants_list.inc
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_FN_PREFIX=pear_ -Iinclude -Itest -o $@ $(SRC) $(TEST) $(FOUNDATION_LDFLAGS)

clean:
	rm -rf build

# dylib for DYLD_INSERT_LIBRARIES on macOS: ours, bound over Apple's by dyld interposing
.PHONY: interpose
interpose: build/libpearFoundationFunctions.dylib
build/libpearFoundationFunctions.dylib: ../classes/src/NSAssertionHandler.m ../classes/src/NSProcessInfo.m ../classes/src/NSUUID.m ../classes/src/NSPropertyListSerialization.m $(SRC) $(wildcard src/*.inc) interpose/pear_interpose.m include/pear_rename.h test/pear_decl.h
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -dynamiclib -DPEAR_FN_PREFIX=pear_ -DPEAR_CLASS_PREFIX=PF -Iinclude -Itest -I../classes/include -I../classes/src -install_name @rpath/libpearFoundationFunctions.dylib -o $@ $(SRC) ../classes/src/NSAssertionHandler.m ../classes/src/NSProcessInfo.m ../classes/src/NSUUID.m ../classes/src/NSPropertyListSerialization.m interpose/pear_interpose.m $(FOUNDATION_LDFLAGS)
