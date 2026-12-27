# OpenPianoVR developer entry points.
# Override the engine binary with: make test GODOT_BIN=/path/to/godot
GODOT_BIN ?= godot

.PHONY: help import test smoke benchmark verify format lint docs-check clean

help:
	@echo "Targets: import, test, smoke, benchmark, verify, format, lint, docs-check, clean"
	@echo "Set GODOT_BIN to the Godot 4.8+ binary if it is not on PATH."

import:
	$(GODOT_BIN) --headless --xr-mode off --path . --import

test:
	GODOT_BIN=$(GODOT_BIN) ./scripts/test.sh

smoke:
	GODOT_BIN=$(GODOT_BIN) ./scripts/smoke.sh

benchmark:
	GODOT_BIN=$(GODOT_BIN) ./scripts/benchmark.sh

verify: test smoke benchmark docs-check

# Optional developer tools (not required to build or run the app):
#   pip install gdtoolkit==4.8.0
format:
	gdformat src tests

lint:
	gdlint src tests

docs-check:
	python3 tools/check_docs.py

clean:
	rm -rf .godot build dist
