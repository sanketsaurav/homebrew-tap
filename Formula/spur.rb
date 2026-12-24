# Written by dl/publish.sh on every spur release. Don't edit by hand.
class Spur < Formula
  desc "A full dev stack for every git worktree"
  homepage "https://github.com/sanketsaurav/spur"
  version "0.4.0"
  license "MIT"

  on_macos do
    on_arm do
      url "https://dl.sanketsaurav.com/spur/v0.4.0/spur_0.4.0_darwin_arm64.tar.gz"
      sha256 "45ca3cf1aa4d336208f0c06ec5e28a4d4e301b9304d732ecd59edfcc5ded0eb8"
    end
    on_intel do
      url "https://dl.sanketsaurav.com/spur/v0.4.0/spur_0.4.0_darwin_amd64.tar.gz"
      sha256 "f85ec027aaede4b06c942ed482357015338555df2bb9535038b6e3155bb9ced9"
    end
  end

  on_linux do
    on_arm do
      url "https://dl.sanketsaurav.com/spur/v0.4.0/spur_0.4.0_linux_arm64.tar.gz"
      sha256 "23651b512b7f55dde36f37084cd4a00e96cb3b88f689750706b591380b5befea"
    end
    on_intel do
      url "https://dl.sanketsaurav.com/spur/v0.4.0/spur_0.4.0_linux_amd64.tar.gz"
      sha256 "4e799a079c07f07241997a80d64a0171e0af105ebaa2973c9dd2c5a38c95f17d"
    end
  end

  def install
    bin.install "spur"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/spur version")
  end
end
