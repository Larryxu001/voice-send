set -eu
clang -Wno-deprecated-declarations -framework ScreenCaptureKit -framework ServiceManagement -framework UniformTypeIdentifiers -fobjc-arc -fblocks -framework Cocoa -framework CoreAudio "$@"
