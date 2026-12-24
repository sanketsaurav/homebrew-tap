# Written by dl/publish.sh on every stunt release. Don't edit by hand.
class Stunt < Formula
  desc "A stunt double for Sign in with Apple and Google"
  homepage "https://github.com/sanketsaurav/stunt"
  version "0.2.0"
  license "MIT"

  on_macos do
    on_arm do
      url "https://dl.sanketsaurav.com/stunt/v0.2.0/stunt_0.2.0_darwin_arm64.tar.gz"
      sha256 "56a0b27609c8cbf77edc02d86cda069e9c9bb27839ff02e875019df93c073792"
    end
    on_intel do
      url "https://dl.sanketsaurav.com/stunt/v0.2.0/stunt_0.2.0_darwin_amd64.tar.gz"
      sha256 "20d8ee1268fe5b4b8e3aef12530854d3e481e69620d56e679108653a990f35c4"
    end
  end

  on_linux do
    on_arm do
      url "https://dl.sanketsaurav.com/stunt/v0.2.0/stunt_0.2.0_linux_arm64.tar.gz"
      sha256 "01d4543969cbbd91a96495668b98d5c77012f02680ceef28afbbc183c00241dd"
    end
    on_intel do
      url "https://dl.sanketsaurav.com/stunt/v0.2.0/stunt_0.2.0_linux_amd64.tar.gz"
      sha256 "463e07bab1c813a813c438a72f392b1d021f4db45282a8c12a2b6a4a140b3743"
    end
  end

  def install
    bin.install "stunt"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/stunt version")
  end
end
