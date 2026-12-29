ARCH = $(shell uname -m)
BINARY = .build/Ember
SWIFTC = xcrun swiftc -target $(ARCH)-apple-macosx13.0 -swift-version 5 -module-cache-path .build/modules -O
CORE = $(wildcard Sources/*.swift)
UI = $(wildcard App/*.swift)
COMPONENTS = App/Palette.swift App/AttackCounter.swift
TEST_UI = App/PanelLayout.swift App/HistoryModel.swift $(COMPONENTS)
APP_BUNDLE = Rainstone.app
APP = $(HOME)/Applications/$(APP_BUNDLE)
CONTENTS = $(APP)/Contents
LEGACY_TABLES = cards.tsv secrets.tsv traits.tsv discovery.tsv related.tsv
CARD_VERSION = 260747
CARD_SOURCE = https://api.hearthstonejson.com/v1/$(CARD_VERSION)
DATA = .build/data/$(CARD_VERSION)
ICONSET = .build/Rainstone.iconset

.PHONY: app data test check-components run package
app: $(BINARY) .build/Rainstone.icns Resources/Info.plist LICENSE THIRD_PARTY_NOTICES.md
	mkdir -p "$(CONTENTS)/MacOS" "$(CONTENTS)/Resources"
	cp "$(BINARY)" "$(CONTENTS)/MacOS/Ember"
	set -e; for table in $(LEGACY_TABLES); do rm -f "$(CONTENTS)/Resources/$$table"; done
	cp .build/Rainstone.icns THIRD_PARTY_NOTICES.md "$(CONTENTS)/Resources/"
	cp LICENSE "$(CONTENTS)/Resources/LICENSE.txt"
	cp Resources/Info.plist "$(CONTENTS)/"
	codesign --force --sign - "$(APP)"
	codesign --verify --deep --strict "$(APP)"
	touch "$(APP)"

data: $(DATA)/cards.json $(DATA)/CardDefs.base.xml

$(DATA)/cards.json:
	mkdir -p $(DATA)
	curl -fsSL --compressed --retry 3 --max-time 120 $(CARD_SOURCE)/zhCN/cards.json -o $@.tmp
	mv $@.tmp $@

$(DATA)/CardDefs.base.xml:
	mkdir -p $(DATA)
	curl -fsSL --compressed --retry 3 --max-time 120 $(CARD_SOURCE)/CardDefs.base.xml -o $@.tmp
	mv $@.tmp $@

.build/Rainstone.icns: Resources/Rainstone.png
	mkdir -p $(ICONSET)
	set -e; for size in 16 32 128 256 512; do \
		sips -Z $$size $< --out $(ICONSET)/icon_$${size}x$$size.png >/dev/null; \
		sips -Z $$((size * 2)) $< --out $(ICONSET)/icon_$${size}x$$size@2x.png >/dev/null; \
	done
	iconutil -c icns $(ICONSET) -o $@

.build/Ember-arm64: ARCH = arm64
.build/Ember-x86_64: ARCH = x86_64
.build/Ember .build/Ember-arm64 .build/Ember-x86_64: $(CORE) $(UI) Makefile
	mkdir -p .build/modules
	$(SWIFTC) $(CORE) $(UI) -o $@

check-components: .build/attack-preview
	.build/attack-preview

.build/attack-preview: $(COMPONENTS) Tests/Components/AttackPreview.swift Makefile
	mkdir -p .build/modules
	$(SWIFTC) $(COMPONENTS) Tests/Components/AttackPreview.swift -o $@

test: check-components data .build/tests
	.build/tests -AppleLanguages '(zh-Hans)'
	.build/tests -AppleLanguages '(en)'

.build/tests: $(CORE) $(TEST_UI) $(wildcard Tests/*.swift) Makefile
	mkdir -p .build/modules
	$(SWIFTC) $(CORE) $(TEST_UI) Tests/*.swift -o $@

run: app
	open "$(APP)"

.build/Ember-universal: .build/Ember-arm64 .build/Ember-x86_64
	lipo -create $^ -output $@

package: .build/Ember-universal
	set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; app="$$work/$(APP_BUNDLE)"; \
	$(MAKE) app APP="$$app" BINARY="$<"; \
	for arch in arm64 x86_64; do lipo "$$app/Contents/MacOS/Ember" -verify_arch "$$arch"; done; \
	test "$$(find "$$app/Contents/Resources" -type f | wc -l)" -eq 3; \
	ditto -c -k --norsrc --keepParent "$$app" "$$work/Rainstone-macOS.zip"; \
	ditto -x -k "$$work/Rainstone-macOS.zip" "$$work/check"; \
	codesign --verify --deep --strict "$$work/check/$(APP_BUNDLE)"; \
	mv "$$work/Rainstone-macOS.zip" .build/; \
	cd .build && shasum -a 256 Rainstone-macOS.zip > Rainstone-macOS.zip.sha256
