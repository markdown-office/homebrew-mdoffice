class Mdoffice < Formula
  desc "Markdown to Word and to PowerPoint, as a command-line tool"
  homepage "https://github.com/markdown-office/mdoffice"
  license "MIT"

  # This is a formula and not a cask, and it has to stay one.
  #
  # Homebrew re-adds the quarantine flag to what a *cask* downloads, because a
  # cask's payload is an application bundle that has to be opened. `mdoffice` is
  # a command: it installs into `$(brew --prefix)/bin` and there is no bundle to
  # open. As a cask it would give every user a Gatekeeper dialog over a
  # program that has no application.

  on_macos do
    on_arm do
      url "https://github.com/markdown-office/mdoffice/releases/download/v0.3.0/mdoffice-0.3.0-macos-arm64"
      sha256 "deb2402d361f87626912d34d17091b251767e521ef99d4accf132fd9ce95d054"
    end

    on_intel do
      url "https://github.com/markdown-office/mdoffice/releases/download/v0.3.0/mdoffice-0.3.0-macos-x86_64"
      sha256 "f469b81d39f2044451567f7440dbc7b2678ffb6fb60c23764b6df6906647cdc8"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/markdown-office/mdoffice/releases/download/v0.3.0/mdoffice-0.3.0-linux-x86_64"
      sha256 "5f575db2978d8c6f1fcc0cd5bd881219e9bd75eaf45247b4cc05f01b160e73ac"
    end

    on_arm do
      url "https://github.com/markdown-office/mdoffice/releases/download/v0.3.0/mdoffice-0.3.0-linux-aarch64"
      sha256 "0d1a70fbde8e33122e720105ea0faf0a907f787630672b5d89054e5436ac46d3"
    end
  end

  def install
    # A bare download is staged under the name its URL ends in, and the only
    # file in the staging directory is the one that was downloaded.
    binaries = Dir["mdoffice-*"]
    raise "expected one mdoffice binary, found #{binaries.inspect}" unless binaries.one?

    bin.install binaries.first => "mdoffice"
  end

  def caveats
    return unless OS.mac?

    <<~EOS
      The macOS binary is ad-hoc signed, not notarised. Homebrew quarantines
      casks and not formulae, so nothing here is quarantined and Gatekeeper does
      not ask. A copy fetched from the release page with a browser is
      quarantined, and that one needs `xattr -d com.apple.quarantine mdoffice`
      before it will run.
    EOS
  end

  test do
    assert_match "mdoffice", shell_output("#{bin}/mdoffice --version")
  end
end
