class Spkaloud < Formula
  desc "Record and review local screen and microphone feedback"
  homepage "https://github.com/spilist/spkaloud"
  url "https://github.com/spilist/spkaloud.git", using: :git, tag: "v0.4.0"
  license "MIT"
  head "https://github.com/spilist/spkaloud.git", using: :git, branch: "main"

  depends_on "rust" => :build
  depends_on macos: :sequoia

  def install
    system "make", "bundle"
    libexec.install "target/build/spkaloud.app"
    bin.install_symlink libexec/"spkaloud.app/Contents/MacOS/spka"
  end

  def caveats
    "Run spka menu to open the menu bar app. Quit before upgrading."
  end

  test do
    assert_match "spka #{version}", shell_output("#{bin}/spka --version") unless build.head?
    assert_match "--crop pick", shell_output("#{bin}/spka review --help")
    system "/usr/bin/codesign", "--verify", "--deep", "--strict", libexec/"spkaloud.app"
  end
end
