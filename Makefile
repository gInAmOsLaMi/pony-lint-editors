PONYC ?= ponyc
BUILD_DIR := build

.PHONY: all test package lint

all: $(BUILD_DIR)/pony_lint_fixer

$(BUILD_DIR)/pony_lint_fixer: pony_lint_fixer/*.pony
	mkdir -p $(BUILD_DIR)
	$(PONYC) --debug --thin-lto -b pony_lint_fixer -o $(BUILD_DIR) pony_lint_fixer

$(BUILD_DIR)/pony_lint_fixer_test: pony_lint_fixer/*.pony pony_lint_fixer/tests/*.pony
	mkdir -p $(BUILD_DIR)
	$(PONYC) --debug --thin-lto -b pony_lint_fixer_test -o $(BUILD_DIR) pony_lint_fixer/tests

$(BUILD_DIR)/pony_lint_mcp: pony_lint_fixer/*.pony pony_lint_mcp/*.pony
	mkdir -p $(BUILD_DIR)
	$(PONYC) --debug --thin-lto -b pony_lint_mcp -o $(BUILD_DIR) pony_lint_mcp

$(BUILD_DIR)/pony_lint_mcp_test: pony_lint_fixer/*.pony pony_lint_mcp/*.pony pony_lint_mcp/tests/*.pony $(BUILD_DIR)/pony_lint_mcp
	mkdir -p $(BUILD_DIR)
	$(PONYC) --debug --thin-lto -b pony_lint_mcp_test -o $(BUILD_DIR) pony_lint_mcp/tests

test: $(BUILD_DIR)/pony_lint_fixer_test $(BUILD_DIR)/pony_lint_mcp_test
	./$(BUILD_DIR)/pony_lint_fixer_test
	./$(BUILD_DIR)/pony_lint_mcp_test
	node --test vscode/test/lint.test.js
	python3 tools/package_vscode.py
	python3 tools/install_zed.py

package: test
	./install.sh

lint:
	pony-lint pony_lint_fixer
