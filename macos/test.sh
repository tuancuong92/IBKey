#!/bin/sh
. "$(dirname "$0")/common.sh"
compile Sources/Settings.swift Sources/Composer.swift Sources/Diagnostics.swift \
    Sources/SettingsModel.swift Sources/SettingsMenu.swift Tests/main.swift -o build/tests
# -wmo: the two files differ only in case, so their object files would collide.
compile -wmo -parse-as-library Sources/Diagnostics.swift Tests/diagnostics.swift \
    -o build/diagnostics-tests
build/tests
build/diagnostics-tests
