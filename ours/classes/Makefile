# Foundation classes: build ours with the PF class prefix and diff it against the host's Foundation.
CC ?= clang
OBJCFLAGS ?= -fobjc-arc -Wall -Wno-deprecated-declarations -g -O1
FOUNDATION_LDFLAGS ?= -framework Foundation
.PHONY: test clean
test: build/class_diff build/affine_diff build/uuid_diff build/assert_diff build/procinfo_diff build/notif_diff build/plist_diff build/data_diff build/date_diff build/number_diff
	@rc=0; for t in class_diff affine_diff uuid_diff assert_diff "procinfo_diff aa \"b c\"" notif_diff plist_diff data_diff date_diff number_diff; do eval ./build/$$t || { echo "FAILED: $$t"; rc=1; }; done; exit $$rc
build/class_diff: src/NSIndexSet.m src/NSIndexSet.h include/pear_class_rename.h test/class_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSIndexSet.m test/class_diff.m $(FOUNDATION_LDFLAGS)
build/affine_diff: src/NSAffineTransform.m src/NSAffineTransform.h include/pear_class_rename.h test/affine_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSAffineTransform.m test/affine_diff.m $(FOUNDATION_LDFLAGS)
build/uuid_diff: src/NSUUID.m src/NSUUID.h include/pear_class_rename.h test/uuid_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSUUID.m test/uuid_diff.m $(FOUNDATION_LDFLAGS)
build/assert_diff: src/NSAssertionHandler.m src/NSAssertionHandler.h include/pear_class_rename.h test/assert_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSAssertionHandler.m test/assert_diff.m $(FOUNDATION_LDFLAGS)
build/procinfo_diff: src/NSProcessInfo.m src/NSUUID.m src/NSProcessInfo.h include/pear_class_rename.h test/procinfo_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSProcessInfo.m src/NSUUID.m test/procinfo_diff.m $(FOUNDATION_LDFLAGS)
build/notif_diff: src/NSNotificationCenter.m src/NSNotificationCenter.h include/pear_class_rename.h test/notif_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSNotificationCenter.m test/notif_diff.m $(FOUNDATION_LDFLAGS)
build/plist_diff: src/NSPropertyListSerialization.m src/NSPropertyListSerialization.h include/pear_class_rename.h test/plist_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSPropertyListSerialization.m test/plist_diff.m $(FOUNDATION_LDFLAGS)
build/data_diff: src/NSData.m src/NSData.h include/pear_class_rename.h test/data_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSData.m test/data_diff.m $(FOUNDATION_LDFLAGS)
build/date_diff: src/NSDate.m src/NSDate.h include/pear_class_rename.h test/date_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSDate.m test/date_diff.m $(FOUNDATION_LDFLAGS)
build/number_diff: src/NSNumber.m src/NSNumber.h include/pear_class_rename.h test/number_diff.m
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -DPEAR_CLASS_PREFIX=PF -Iinclude -Isrc -o $@ src/NSNumber.m test/number_diff.m $(FOUNDATION_LDFLAGS)
clean:
	rm -rf build
