# 说明：默认走 scripts/build.sh（纯 clang + swiftc，无需 Xcode）。
# 有完整 Xcode 的环境可以用 `make swiftpm`。

.PHONY: build app run probe snapshot check icon dmg clean swiftpm

build:
	./scripts/build.sh release

app: build
	@echo "App: dist/WattMeter.app"

run: build
	open dist/WattMeter.app

probe: build
	./.build/bin/wattprobe

icon:
	./scripts/make-icon.sh

dmg: build
	SKIP_BUILD=1 ./scripts/package-dmg.sh

snapshot: build
	./scripts/snapshot-all.sh

check:
	python3 scripts/check-l10n.py

swiftpm:
	swift build -c release

clean:
	rm -rf .build .build-* dist dist-*
