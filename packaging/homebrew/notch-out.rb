cask "notch-out" do
  version "0.1.0"
  # Written by scripts/release.sh.
  sha256 "85db8a10fb5119521e57298b1b82924b0e04d6f60075a96f6a5d404d1ff46d20"

  url "https://github.com/Farzin-Firoozi/notch-out/releases/download/v#{version}/NotchOut-#{version}.zip"
  name "Notch Out"
  desc "Reminds you to rest your eyes, right from the notch"
  homepage "https://github.com/Farzin-Firoozi/notch-out"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "NotchOut.app"

  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/NotchOut.app"]
  end

  uninstall quit: "io.github.farzin-firoozi.NotchOut"

  zap trash: [
    "~/Library/Application Support/NotchOut",
    "~/Library/Preferences/io.github.farzin-firoozi.NotchOut.plist",
  ]

  caveats <<~EOS
    Notch Out is ad-hoc signed and not notarized (no Apple Developer ID).
    This cask clears the quarantine flag so that it opens normally.
  EOS
end
