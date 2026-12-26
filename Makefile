APP ?= $(HOME)/Applications/Tiler.app
BUILD ?= .build
FLAGS = -swift-version 6 -warnings-as-errors -whole-module-optimization -target $(shell uname -m)-apple-macosx14.0
SOURCES = $(wildcard Sources/*.swift)

.PHONY: app check test
app:
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	swiftc $(FLAGS) -O $(SOURCES) -o "$(APP)/Contents/MacOS/Tiler"
	cp Info.plist "$(APP)/Contents/"
	cp Tiler.icns "$(APP)/Contents/Resources/"
	codesign --force --sign - "$(APP)"
	codesign --verify --strict "$(APP)"

check:
	plutil -lint Info.plist
	swiftc $(FLAGS) -typecheck $(SOURCES)

test:
	mkdir -p "$(BUILD)"
	swiftc $(FLAGS) Sources/Layout.swift Sources/Geometry.swift Sources/Bindings.swift Sources/Shortcut.swift Sources/KeyName.swift Tests/*.swift -o "$(BUILD)/TilerTests"
	"$(BUILD)/TilerTests"
