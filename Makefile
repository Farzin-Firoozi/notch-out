.PHONY: generate test build run hooks release

XCODEBUILD = xcodebuild -project NotchOut.xcodeproj -scheme NotchOut -configuration Debug -derivedDataPath build

generate:
	xcodegen generate

test: generate
	python3 scripts/check-site-languages.py
	cd Packages/NotchOutCore && swift test
	$(XCODEBUILD) test

build: generate
	$(XCODEBUILD) build

run: build
	@pkill -x NotchOut && sleep 1 || true
	open build/Build/Products/Debug/NotchOut.app

hooks:
	git config core.hooksPath .githooks

release:
	./scripts/release.sh
