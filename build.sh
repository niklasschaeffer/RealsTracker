#!/bin/sh
# Runs the tests, then builds dist/RealsTracker-<version>.zip for CurseForge.
set -e
cd "$(dirname "$0")"
lua5.1 tests/logic_test.lua
lua5.1 tests/addon_test.lua
version=$(sed -n 's/^## Version: *//p' RealsTracker.toc | tr -d '\r')
rm -rf dist
mkdir -p dist/RealsTracker
cp RealsTracker.toc ./*.lua LICENSE README.md CHANGELOG.md dist/RealsTracker/
(cd dist && zip -qr "RealsTracker-$version.zip" RealsTracker)
rm -r dist/RealsTracker
unzip -l "dist/RealsTracker-$version.zip"
