#!/bin/bash
# Prints the Homebrew cask for a release. It goes in Casks/foni.rb in the
# 609-RESEARCH/homebrew-tap repository.
#
# Usage: scripts/generate-cask.sh <version> <path to foni.dmg>
set -euo pipefail

VERSION="$1"
SHA256="$(shasum -a 256 "$2" | cut -d' ' -f1)"

cat <<CASK
cask "foni" do
  version "$VERSION"
  sha256 "$SHA256"

  url "https://github.com/609-RESEARCH/foni/releases/download/v#{version}/foni.dmg"
  name "foni"
  desc "Private dictation that runs entirely on your Mac"
  homepage "https://github.com/609-RESEARCH/foni"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "foni.app"

  uninstall quit: "app.foni.dictation"

  # The speech model in ~/Library/Application Support/FluidAudio is left in place:
  # other apps built on the same engine may share it. See the README to remove it.
  zap trash: [
    "~/Library/Caches/app.foni.dictation",
    "~/Library/HTTPStorages/app.foni.dictation",
    "~/Library/Preferences/app.foni.dictation.plist",
  ]

  caveats <<~EOS
    foni isn't notarized yet. On first launch, approve it in
    System Settings > Privacy & Security > Open Anyway.
  EOS
end
CASK
