class Granian < Formula
  include Language::Python::Virtualenv

  desc "Rust HTTP server for Python ASGI/RSGI/WSGI applications"
  homepage "https://github.com/emmett-framework/granian"
  url "https://files.pythonhosted.org/packages/18/fc/1f88736b1b91b8387fc4c861ed2e8261289455a3fb0ff5a2b730be0bed2a/granian-3.0.0.tar.gz"
  sha256 "c046ebbac4bbff2b521307fac3b232c54768ca166952bd1020f4cbf03cf6f39e"
  license "BSD-3-Clause"

  bottle do
    root_url "https://ghcr.io/v2/ingmarstein/paperless-ngx"
    manifest_sha256 "2c24ba476af7ccb6a4a55fd598b34e46841d4505cd02465c337f10e77aaa33bc"
    sha256 cellar: :any, arm64_golden_gate: "5c7992977b801aaea30585e76039fd751d6a38095b0590f6220c71072eb59e4c"
    sha256 cellar: :any, arm64_tahoe:       "77d5e66f6204bc868c7f8bd27a9abeff8c9036d0c0c5c39d83d4f3e3e5fcaca5"
    sha256 cellar: :any, x86_64_linux:      "90c7cbc2da64ec26a539d0326fedb7e150821f7af4e366a3d80d93dcd805ad7d"
  end

  depends_on "maturin" => :build
  depends_on "rust" => :build
  depends_on "python@3.14"

  on_linux do
    depends_on "patchelf" => :build
  end

  pypi_packages extra_packages: ["uvloop"]

  resource "click" do
    url "https://files.pythonhosted.org/packages/45/37/edbf1b0707709013c0cf2e8317e03d97ed29bf4cac709fe328904ae92a38/click-8.5.1.tar.gz"
    sha256 "9bbfada76703fd1d784b83eea012e3e8c6a001a876543ef104fa56aaaeb072b4"
  end

  resource "uvloop" do
    url "https://files.pythonhosted.org/packages/4f/07/10cae3b876535a0b9d7fedbafb15a25b3c076aad6908cf06810c9447c453/uvloop-0.24.0.tar.gz"
    sha256 "5249873ab53a31c2593c5edcfe0cbb334c733b3f15740e0b8576bb3b66c7ce3b"
  end

  def python3
    "python3.14"
  end

  def install
    resources.each do |r|
      r.stage do
        system python3, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."
      end
    end
    system python3, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."
  end

  test do
    (testpath/"test.py").write <<~PYTHON
      import granian
      from granian._granian import ASGIWorker
      print(f"granian {granian.__version__}")
    PYTHON
    system python3, testpath/"test.py"
  end
end
