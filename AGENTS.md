# runtimevar-consul

`runtimevar-consul` is a Go library providing a driver for [`gocloud.dev/runtimevar`](https://pkg.go.dev/gocloud.dev/runtimevar) backed by HashiCorp Consul KV. It allows applications to watch Consul KV keys and react to changes in real-time.

## Project Overview

- **Main Technology:** Go (>= 1.26.9)
- **Primary Dependency:** [`github.com/hashicorp/consul/api`](https://github.com/hashicorp/consul) and [`gocloud.dev/runtimevar`](https://gocloud.dev).
- **Architecture:** 
  - `consulvar/`: Public API and `runtimevar` URL opener registration.
  - `consulvar/consulapi/`: Public interfaces for Consul dependencies to enable clean mocking.
  - `consulvar/internal/driver/`: Internal implementation of the `runtimevar.Driver` interface using Consul blocking queries.
  - `mocks/`: Generated mocks for behavioral testing, kept in a root directory to avoid import restrictions and coverage pollution.
- **Automation:** [`Makefile`](./Makefile) defines common development tasks.

## Building and Running

The project uses `make` (Makefile) as the task runner.

- **Build:** `go build ./...`
- **Unit Tests:** `make test`
- **Integration Tests:** `make test-integration` (Requires Docker for Consul test container)
- **Linting:** `make lint` (Uses `golangci-lint`)
- **Formatting:** `make fmt`
- **Full CI Gate:** `make ci` (Tidy check + Format check + Lint + Unit with coverage; integration tests run separately)

## Development Conventions

- **Branching Model:**
  - `devel`: Integration branch. All pull requests should target `devel`.
  - `main`: Release branch. Tags and releases are cut from `main`.
- **Commit Messages:** Follow [Conventional Commits](https://www.conventionalcommits.org/).
  - Used prefixes: `feat:`, `fix:`, `chore:`, `docs:`, `test:`, `ci:`, `build:`.
  - `git-cliff` is used to generate `CHANGELOG.md`.
- **Testing Standards:**
  - **Naming:** Use `_test` package for external API tests and `_internal_test.go` suffix for testing package internals.
  - **Mocks:** Use `mockery v2` (configured via `.mockery.yaml`) to generate mocks in the root `mocks/` directory.
  - **Conformance:** The driver must pass the `gocloud.dev/runtimevar/drivertest` conformance suite (see `consulvar/conformance_internal_test.go`).
  - **Assertions:** Use `github.com/stretchr/testify` for assertions.
  - **Integration:** Integration tests use `testcontainers-go` to spin up a real Consul instance.
- **Dependency Management:**
  - Maintain `go.mod` and `go.sum` via `make tidy`.
  - Avoid raising the minimum Go version floor (currently 1.26.9, set by `github.com/hashicorp/consul/api`) unless necessary.
- **Tooling:**
  - `golangci-lint` for static analysis.
  - `git-cliff` for changelog management.
  - `mockery` for mock generation.
  - `codecov` for coverage reporting (90% threshold).
