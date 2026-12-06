GO            ?= go
# Tools are installed by each developer, not pinned in go.mod. make check-tools
# tells you what is missing; make install-tools installs the Go-installed ones
# (golangci-lint: see its install page). CI pins the same versions.
GOLANGCI_LINT ?= golangci-lint
GOLANGCI_LINT_MOD     := github.com/golangci/golangci-lint/v2
# Keep in sync with the golangci-lint-action version in .github/workflows/ci.yml.
GOLANGCI_LINT_VERSION := v2.15.0
GOLANGCI_LINT_INSTALL := https://golangci-lint.run/docs/welcome/install/
# mockery v2: .mockery.yaml and the generated mocks use the v2 format, so the
# major version must not change (make mocks refuses any other major).
MOCKERY       ?= mockery
MOCKERY_MOD     := github.com/vektra/mockery/v2
MOCKERY_PKG     := $(MOCKERY_MOD)
MOCKERY_VERSION := v2.53.8
# install-tools installs these (TOOLS=mockery to pick).
TOOLS         ?= mockery
# git-cliff writes CHANGELOG.md from the git history (cliff.toml).
GIT_CLIFF     ?= git-cliff
COVERPROFILE  ?= coverage.out
MODULE        := $(shell awk '/^module / { print $$2; exit }' go.mod)
# Coverage is measured on our code only: generated mocks are left out.
COVER_PKGS     = $(shell $(GO) list ./... | grep -v '^$(MODULE)/mocks/')

.DEFAULT_GOAL := help
# Workflow targets (task, ci, generate) chain their steps as prerequisites,
# which make runs left to right. .NOTPARALLEL keeps that order under make -j:
# go already builds and tests in parallel on its own.
.NOTPARALLEL:
.PHONY: help task ci generate go-generate check-tools check-golangci-lint check-mockery install-tools test cover lint lint-fix fmt fmt-check mod-check mocks test-integration tidy changelog changelog-unreleased clean

help: ## Show available targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*## "}{printf "  %-20s %s\n",$$1,$$2}'

task: generate tidy lint-fix fmt ci ## Before a commit: generate, tidy, fix, format, then run ci (edits files)

ci: mod-check fmt-check lint cover ## All checks, read-only: mod-check, fmt-check, lint, cover (same as CI, minus test-integration)

generate: go-generate mocks ## go generate ./... + regenerate mocks

go-generate: ## go generate ./...
	$(GO) generate ./...

check-tools: check-golangci-lint check-mockery ## Check every tool: missing → error with how to install it; other version → warning

# Each target checks only the tools it runs.
check-golangci-lint:
	@bash scripts/check-tool.sh GOLANGCI_LINT $(GOLANGCI_LINT) $(GOLANGCI_LINT_MOD) $(GOLANGCI_LINT_VERSION) "$(GOLANGCI_LINT_INSTALL)"

check-mockery:
	@bash scripts/check-tool.sh MOCKERY $(MOCKERY) $(MOCKERY_MOD) $(MOCKERY_VERSION) "make install-tools TOOLS=mockery"

install-tools: ## go install the pinned mockery (TOOLS=mockery picks; needs network)
	$(if $(filter-out mockery,$(TOOLS)),$(error unknown TOOLS: $(filter-out mockery,$(TOOLS)); known: mockery))
	$(if $(filter mockery,$(TOOLS)),$(GO) install $(MOCKERY_PKG)@$(MOCKERY_VERSION))

test: ## Run all tests with the race detector
	$(GO) test -race -count=1 ./...

cover: ## Run tests with a coverage summary (mocks excluded)
	$(GO) test -race -covermode=atomic -coverprofile=$(COVERPROFILE) $(COVER_PKGS)
	$(GO) tool cover -func=$(COVERPROFILE) | tail -1

lint: check-golangci-lint ## go vet + golangci-lint
	$(GO) vet ./...
	$(GOLANGCI_LINT) run ./...

lint-fix: check-golangci-lint ## go fix + golangci-lint --fix (edits files)
	$(GO) fix ./...
	$(GOLANGCI_LINT) run --fix ./...

fmt: check-golangci-lint ## Format the code (gofumpt + gci)
	$(GOLANGCI_LINT) fmt ./...

fmt-check: check-golangci-lint ## Fail if any file is not formatted
	$(GOLANGCI_LINT) fmt --diff ./...

mod-check: ## Fail if go.mod/go.sum need tidying (read-only, needs go 1.23+), then verify
	$(GO) mod tidy -diff
	$(GO) mod verify

# The integration tests (TestIntegration, TestConformance) are selected by the
# build tag alone, not by name: the run is unit + integration, against a Consul
# container started by testcontainers.
test-integration: ## Unit + integration tests (build tag integration; needs Docker)
	$(GO) test -race -count=1 -tags integration ./...

# A mockery of another major version would rewrite the mocks in its own
# format: check-mockery only warns about it, so stop here.
mocks: check-mockery ## Regenerate mocks/ with mockery v2 (.mockery.yaml)
	@$(GO) version -m "$$(command -v $(MOCKERY))" | awk -v m='$(MOCKERY_MOD)' '$$1 == "mod" && $$2 == m { ok = 1 } END { exit !ok }' || { \
		echo "error: $(MOCKERY) is not $(MOCKERY_MOD): run make install-tools TOOLS=mockery, or make mocks MOCKERY=/path/to/mockery" >&2; exit 1; }
	$(MOCKERY)

tidy: ## go mod tidy + verify
	$(GO) mod tidy && $(GO) mod verify

changelog: ## Regenerate CHANGELOG.md from the git history (git-cliff)
	$(GIT_CLIFF) -o CHANGELOG.md

changelog-unreleased: ## Preview the next release's changelog section (git-cliff)
	$(GIT_CLIFF) --unreleased

print-%: # make print-COVERPROFILE: print a variable
	@echo '$($*)'

clean: ## Remove build artefacts
	rm -f coverage.out coverage.txt
