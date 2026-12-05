#!/bin/zsh
set -eu
cd "${0:A:h}"
apps=(./*.app(N))
if (( ${#apps} != 1 )); then
    echo "Keep this setup file beside the viewer app, then try again."
    exit 1
fi
export VIEWER_APP_PATH="${apps[1]:A}"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cat > "$scratch/main.swift" <<'SWIFT'
import AppKit
import CoreServices
import ImageIO
import UniformTypeIdentifiers

let app = URL(fileURLWithPath: ProcessInfo.processInfo.environment["VIEWER_APP_PATH"]!)
guard let bundleID = Bundle(url: app)?.bundleIdentifier else { exit(1) }
let status = LSRegisterURL(app as CFURL, true)
guard status == noErr else {
    print("macOS could not register the app (error \(status)).")
    exit(1)
}
let types = CGImageSourceCopyTypeIdentifiers() as! [String]
var failed = [String]()
var matched = 0
for id in Set(types).sorted() {
    guard let type = UTType(id), type.conforms(to: .image) else { continue }
    if NSWorkspace.shared.urlForApplication(toOpen: type)?.standardizedFileURL != app.standardizedFileURL {
        _ = LSSetDefaultRoleHandlerForContentType(id as CFString, .viewer, bundleID as CFString)
    }
    if NSWorkspace.shared.urlForApplication(toOpen: type)?.standardizedFileURL == app.standardizedFileURL {
        matched += 1
    } else {
        failed.append(id)
    }
}
print("Verified \(app.deletingPathExtension().lastPathComponent) as the default for \(matched) image types.")
if !failed.isEmpty { print("Could not verify: " + failed.joined(separator: ", ")) }
exit(matched > 0 && failed.isEmpty ? 0 : 1)
SWIFT
xcrun swift -module-cache-path "${TMPDIR:-/tmp}/PiccoloModuleCache" "$scratch/main.swift"
