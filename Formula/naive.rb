class Naive < Formula
  desc "AI-native game engine — create worlds with YAML, Lua, and natural language"
  homepage "https://github.com/poro/nAIVE"
  # Built by the release workflow with the Git LFS meshes that include_bytes!
  # embeds; GitHub's automatic archives can hold LFS pointers instead.
  url "https://github.com/poro/nAIVE/releases/download/v0.1.28/nAIVE-0.1.28-source.tar.gz"
  sha256 "64f9a784d1a4bfa2205f0de53a4fdeb671bc80660c82b30b9d0500612fcd6ad2"
  license "MIT"

  depends_on "rust" => :build

  # NVIDIA SLANG shader compiler SDK
  resource "slang" do
    on_arm do
      url "https://github.com/shader-slang/slang/releases/download/v2026.2.2/slang-2026.2.2-macos-aarch64.tar.gz"
      sha256 "44dfa55395fd0f1616956f3f2f0a3ec7fff930e33585ec2277abb6427b2a63a9"
    end
    on_intel do
      url "https://github.com/shader-slang/slang/releases/download/v2026.2.2/slang-2026.2.2-macos-x86_64.tar.gz"
      sha256 "af420111d93ebe7f6a31f48c8f7e35d63316b79d8f9e3c344dd77ddef82051e9"
    end
  end

  # The engine built for the browser, which `naive build --target web` copies
  # into each export. It looks for it in ../share/naive/web beside the binary.
  resource "web-player" do
    url "https://github.com/poro/nAIVE/releases/download/v0.1.28/naive-web-player-0.1.28.tar.gz"
    sha256 "6fa1883185b7b1dff94ff713114d72127b5b2b5a781b5a9bb2a5ce45364d7a6b"
  end

  def install
    # Stage SLANG SDK into vendor/ for the build
    resource("slang").stage do
      (buildpath/"vendor").install Dir["*"]
    end

    # Tell shader-slang-sys where to find the SDK
    ENV["SLANG_DIR"] = buildpath/"vendor"

    # Set rpath so the installed binary can find SLANG dylibs at runtime
    ENV["RUSTFLAGS"] = "-C link-arg=-Wl,-rpath,#{lib}"

    # Build and install the naive-runtime crate (produces naive + naive-runtime + naive_mcp binaries)
    system "cargo", "install", *std_cargo_args(path: "crates/naive-runtime")

    # naive-player: naive without Slang, which `naive build` ships in game
    # bundles. Its own cargo install builds it without the slang feature.
    system "cargo", "install", *std_cargo_args(path: "crates/naive-player")

    # Install SLANG shared libraries so they're available at runtime
    lib.install Dir[buildpath/"vendor/lib/*.dylib"]

    # Install SLANG standard library modules (needed at runtime for shader compilation)
    (lib/"slang").install Dir[buildpath/"vendor/lib/slang-standard-module-*"]

    resource("web-player").stage { (share/"naive/web").install Dir["*"] }
  end

  test do
    assert_match "AI-Native Game Engine", shell_output("#{bin}/naive --help 2>&1")
    assert_match "AI-Native Game Engine", shell_output("#{bin}/naive-player --help 2>&1")
    # Game bundles must run without the Slang libraries.
    refute_match(/slang/i, shell_output("otool -L #{bin}/naive-player"))
    # The web player must match this version, or exports would not run.
    assert_path_exists share/"naive/web/pkg/naive_web_bg.wasm"
    assert_match version.to_s, (share/"naive/web/naive-web-player.json").read
  end
end
