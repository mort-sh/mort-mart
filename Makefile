# Shortcuts for the catalog gate and release in CONTRIBUTING.md. There is no build: the catalog is JSON manifests,
# skills and pinned submodules.
.DEFAULT_GOAL := help
.PHONY: help setup build test all ci ci-conventions ci-gate ci-integration ship deploy

COMMIT ?= HEAD
OMP ?= latest
# The Claude Code that validates the plugin manifests in ci-gate, run with npx.
CLAUDE_CODE_VERSION ?= 2.1.341

help: ## List the targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  make %-15s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

setup: ## Fetch the extension submodules and enable the hooks: identity-scrub, then the checks before each push
	git submodule update --init
	./plugins/identity-scrub/githooks/install.sh
	@sh scripts/setup-hooks.sh

build: ## No build step: check that the catalog pins match the submodules and the root stays clean
	scripts/check-pins.sh

test: ## Run the tests of the sync, release and integration scripts
	bun test scripts

# Runs $(1) on each in-repo Claude plugin; the submodules are not Claude plugins.
validate = @for dir in plugins/*/; do \
		dir=$${dir%/}; \
		[ -f "$$dir/.claude-plugin/plugin.json" ] || continue; \
		[ "$$(git ls-files -s -- "$$dir" | awk 'NR == 1 {print $$1}')" = 160000 ] && continue; \
		echo "claude plugin validate ./$$dir --strict"; \
		$(1) plugin validate "./$$dir" --strict || exit 1; \
	done

all: build test ## Run the catalog gate on the working tree, with the omp and claude installed here
	$(call validate,claude)
	bun scripts/screenshots.ts --check

ci: ## Run every CI job here, on a clean copy of the last commit (QUICK=1 leaves out the omp integration)
	@sh scripts/ci.sh "$(COMMIT)" ci-conventions ci-gate $(if $(QUICK),,ci-integration)

# One target per CI job. The workflows run the last two.
ci-conventions: ## CI job: the commit subjects, and a pull request's title, are Conventional Commits
	@sh scripts/check-commits.sh

ci-gate: build test ## CI job: the catalog gate, with the omp in .github/omp-version and a pinned Claude Code
	$(call validate,npx -y "@anthropic-ai/claude-code@$(CLAUDE_CODE_VERSION)")
	sh scripts/with-omp.sh "$$(cat .github/omp-version)" bun scripts/screenshots.ts --check

ci-integration: ## CI job: every catalog entry installed and loaded in the newest omp (OMP=<version> picks one)
	sh scripts/with-omp.sh "$(OMP)" bun scripts/catalog-integration.ts

ship: ## Run every CI job on a pull request merged with main, then merge it (PR=12; DRY=1 stops before the merge)
	@DRY="$(DRY)" FORK="$(FORK)" sh scripts/ship.sh "$(PR)"

deploy: ## Publish catalog release VERSION=vX.Y.Z from a clean main that CI passed (scripts/release.sh)
	$(if $(VERSION),,$(error deploy needs VERSION=vX.Y.Z, newer than every catalog tag))
	bash scripts/release.sh $(VERSION) --publish
