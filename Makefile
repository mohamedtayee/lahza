.PHONY: build test app run release dmg clean

build:
	swift build

test:
	swift test

# Debug build wrapped in build/Lahza.app.
app:
	Scripts/bundle.sh debug

# Build, then (re)launch the app.
run: app
	-pkill -x Lahza
	open build/Lahza.app

release:
	Scripts/bundle.sh release

# Universal release packed into build/Lahza-<version>.dmg.
dmg:
	Scripts/package.sh

clean:
	swift package clean
	rm -rf build
