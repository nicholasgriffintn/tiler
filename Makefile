BUILD ?= .build

.PHONY: app check test
app:
	xcodebuild build

check:
	xcodebuild install DSTROOT="$(abspath $(BUILD))/Local"
	codesign --verify --strict "$(BUILD)/Local/Applications/Tiler.app"

test:
	mkdir -p "$(BUILD)"
	swiftc -swift-version 6 -warnings-as-errors Sources/Accessibility.swift Sources/Layout.swift Sources/Geometry.swift Sources/Bindings.swift Sources/Shortcut.swift Sources/KeyName.swift Tests/*.swift -o "$(BUILD)/TilerTests"
	"$(BUILD)/TilerTests"
