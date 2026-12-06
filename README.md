# runtimevar-consul

[![tag](https://img.shields.io/github/tag/peczenyj/runtimevar-consul.svg)](https://github.com/peczenyj/runtimevar-consul/releases)
![Go Version](https://img.shields.io/badge/Go-%3E%3D%201.26.9-%23007d9c)
[![GoDoc](https://pkg.go.dev/badge/github.com/peczenyj/runtimevar-consul)](http://pkg.go.dev/github.com/peczenyj/runtimevar-consul)
[![CI](https://github.com/peczenyj/runtimevar-consul/actions/workflows/ci.yml/badge.svg)](https://github.com/peczenyj/runtimevar-consul/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/peczenyj/runtimevar-consul/graph/badge.svg?token=9y6f3vGgpr)](https://codecov.io/gh/peczenyj/runtimevar-consul)
[![CodeQL](https://github.com/peczenyj/runtimevar-consul/actions/workflows/github-code-scanning/codeql/badge.svg)](https://github.com/peczenyj/runtimevar-consul/actions/workflows/github-code-scanning/codeql)
[![Dependency Review](https://github.com/peczenyj/runtimevar-consul/actions/workflows/dependency-review.yml/badge.svg)](https://github.com/peczenyj/runtimevar-consul/actions/workflows/dependency-review.yml)
[![SLSA Build L2](https://img.shields.io/badge/SLSA-Build_L2-2ea44f)](https://github.com/peczenyj/runtimevar-consul/attestations)
[![License](https://img.shields.io/github/license/peczenyj/runtimevar-consul)](./LICENSE)
[![Latest release](https://img.shields.io/github/release/peczenyj/runtimevar-consul.svg)](https://github.com/peczenyj/runtimevar-consul/releases/latest)
[![GitHub Release Date](https://img.shields.io/github/release-date/peczenyj/runtimevar-consul.svg)](https://github.com/peczenyj/runtimevar-consul/releases/latest)
[![Last commit](https://img.shields.io/github/last-commit/peczenyj/runtimevar-consul.svg)](https://github.com/peczenyj/runtimevar-consul/commit/HEAD)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](https://github.com/peczenyj/runtimevar-consul/blob/main/CONTRIBUTING.md#pull-request-process)

Third-party driver for [`gocloud.dev/runtimevar`](https://pkg.go.dev/gocloud.dev/runtimevar) to read from Consul KV.

| Driver | Backend | Import |
|---|---|---|
| [`consulvar`](./consulvar) | HashiCorp Consul KV | `github.com/peczenyj/runtimevar-consul/consulvar` |

## Quick start — `consulvar`

```go
import (
    "context"
    "fmt"

    _ "github.com/peczenyj/runtimevar-consul/consulvar" // registers the consul:// scheme
    "gocloud.dev/runtimevar"
)

func main() {
    ctx := context.Background()
    v, err := runtimevar.OpenVariable(ctx, "consul://services/auth/db_url?decoder=string")
    if err != nil { panic(err) }
    defer v.Close()

    snap, err := v.Latest(ctx)
    if err != nil { panic(err) }
    fmt.Println(snap.Value.(string))
}
```

The opener reads Consul connection info from the standard environment variables (`CONSUL_HTTP_ADDR`, `CONSUL_HTTP_TOKEN`, …) via `api.DefaultConfig()`. For more control, construct a `*consul/api.Client` yourself and call `consulvar.OpenVariable(client, key, opts)`.

## Development
Install the toolchain:

```bash
# golangci-lint v2 — see https://golangci-lint.run/docs/welcome/install/
curl -sSfL https://raw.githubusercontent.com/golangci/golangci-lint/master/install.sh | sh -s -- -b $(go env GOPATH)/bin v2.15.0
make install-tools # mockery v2, only needed to regenerate mocks
# git-cliff: https://git-cliff.org/docs/installation
```

Requires Go 1.26.9 or newer (the `go` directive in `go.mod`).

Common commands (`make help` lists them all):

```bash
make ci                 # pre-push gate: mod-check + fmt-check + lint + unit tests with coverage
make test               # unit tests
make test-integration   # unit + integration (requires Docker)
make lint
make fmt
make changelog-unreleased
```

Run `make ci` and `make test-integration` before pushing — together they mirror the GitHub Actions checks. Both CI and `make ci` run on whatever Go toolchain is installed; the minimum supported version is recorded by the `go` directive in `go.mod` and is not otherwise enforced.

## Commit messages

This repo follows [Conventional Commits](https://www.conventionalcommits.org/) so `git cliff` can generate Keep a Changelog sections. Use `feat:`, `fix:`, `chore:`, `docs:`, `test:`, `ci:`, `build:` prefixes.

## Branching

- `devel` is the integration branch. All PRs target `devel`.
- `main` holds release commits only; tags `vX.Y.Z` are cut on `main`.

## Releasing

`main` is protected: it only changes through a pull request, and release tags
are cut on it. Pull requests are squash-merged, so `main` and `devel` hold the
same content through different commits.

```bash
# 1. preview the upcoming changelog section
GIT_CLIFF_TAG=vX.Y.Z make changelog-unreleased

# 2. add the new section to CHANGELOG.md by hand, starting from the preview,
#    with its compare link at the bottom of the file; merge it into devel
#    through a pull request like any other change

# 3. start the release branch off devel and record main as merged into it;
#    -s ours keeps devel's files exactly as they are
git fetch origin
git switch -c release/X.Y.Z origin/devel
git merge -s ours origin/main -m "Merge main into release/X.Y.Z"

# 4. open a pull request from the release branch into main and squash-merge it
#    once CI passes
gh pr create --base main --title "Release vX.Y.Z"

# 5. tag the resulting commit on main and push the tag
git fetch origin && git tag -a vX.Y.Z -m "vX.Y.Z" origin/main && git push origin vX.Y.Z
```

Step 3 is safe only because nothing reaches `main` except releases cut from
`devel`: `-s ours` would silently drop a change made on `main` alone. There is
no merge back into `devel` afterwards, since `devel` already has everything.

Do not run `make changelog` for a release: it regenerates the whole file from
the git history and discards the sections that were edited by hand.

The `release.yml` workflow, triggered by the `vX.Y.Z` tag, then publishes the
GitHub Release with a source archive, `SHA256SUMS`, and signed SLSA build
provenance. Verify a release as described in [`SECURITY.md`](./SECURITY.md).

## License

MIT — see [LICENSE](./LICENSE).
