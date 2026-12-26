# ArcOS monorepo. Each project has its own Justfile; run its recipes from here as
# `just <project>::<recipe>` (e.g. `just copr::rpms`, `just arcos::build`) or from inside
# its directory.

mod arcos
mod copr
mod sysext

[private]
default:
    @just --list --list-submodules

# Enable repo-managed git hooks (.githooks/pre-commit: syntax, systemd verify, and arcos KVM VM test)
setup-hooks:
    git config core.hooksPath .githooks
    @echo "Git hooks enabled (core.hooksPath = .githooks)"
