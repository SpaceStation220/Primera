#!/bin/sh

#Project dependencies file
#Final authority on what's required to fully build the project

# byond version. Also must be updated in .tgs.yml
export BYOND_MAJOR=516
export BYOND_MINOR=1694

#rust_g git tag
export RUST_G_VERSION=7.0.0
export RUST_UTILS_VERSION=0.2.1

# Bun version
export BUN_VERSION=1.3.5

# SpacemanDMM git tag
export SPACEMAN_DMM_VERSION=suite-1.11

# Python version for mapmerge and other tools
export PYTHON_VERSION=3.11.0

#dreamluau repo
export DREAMLUAU_REPO="tgstation/dreamluau"

#dreamluau git tag
export DREAMLUAU_VERSION=0.1.2

#hypnagogic repo
export CUTTER_REPO=spacestation13/hypnagogic

#hypnagogic git tag
export CUTTER_VERSION=v5.0.1

# byond-runtime repo (e.g. "org/byond-runtime") and release tag.
# Set BYOND_RUNTIME_VERSION="auto" to resolve to "byond-${BYOND_MAJOR}.${BYOND_MINOR}",
# pin an explicit release tag, or leave empty to skip download in PreCompile.sh.
export BYOND_RUNTIME_REPO="SpaceStation220/byond-runtime"
export BYOND_RUNTIME_VERSION="auto"

