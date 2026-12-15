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
