APP_ID := io.github.omarroth.doubletake

.PHONY: deps build install run test audit permissions bundle clean uninstall

deps:
	scripts/build.sh deps

build:
	scripts/build.sh build

install: bundle
	scripts/install.sh

run:
	flatpak run --user $(APP_ID) -help

test:
	scripts/build.sh test

audit:
	scripts/build.sh audit

permissions:
	scripts/audit-permissions.sh installed

bundle:
	scripts/build.sh bundle

clean:
	rm -rf -- .work dist

uninstall:
	flatpak uninstall --user $(APP_ID)
