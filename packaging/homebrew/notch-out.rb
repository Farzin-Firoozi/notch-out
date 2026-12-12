cask "notch-out" do
  version "1.1.0"
  # Written by scripts/release.sh.
  sha256 "3e5adba29d4c770c17e0e9c9ea943246256d2986fbb44be5c7b57d7e2c33163f"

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
