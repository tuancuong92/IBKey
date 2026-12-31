#!/bin/sh
. "$(dirname "$0")/common.sh"
compile Sources/Settings.swift Sources/Composer.swift Tests/main.swift -o build/tests
build/tests
