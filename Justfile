# ArcOS monorepo. Each project has its own Justfile; run its recipes from here as
# `just <project>::<recipe>` (e.g. `just copr::rpms`, `just arcos::build`) or from inside
# its directory.

mod arcos
mod copr
mod sysext

[private]
default:
    @just --list --list-submodules
