class Granian < Formula
  include Language::Python::Virtualenv

  desc "Rust HTTP server for Python ASGI/RSGI/WSGI applications"
  homepage "https://github.com/emmett-framework/granian"
  url "https://files.pythonhosted.org/packages/18/fc/1f88736b1b91b8387fc4c861ed2e8261289455a3fb0ff5a2b730be0bed2a/granian-3.0.0.tar.gz"
  sha256 "c046ebbac4bbff2b521307fac3b232c54768ca166952bd1020f4cbf03cf6f39e"
  license "BSD-3-Clause"

  bottle do
    root_url "https://ghcr.io/v2/ingmarstein/paperless-ngx"
    manifest_sha256 "efbf34179b629ae7205052d588ae834e43cbd6829b6202169506bab76f18486d"
    sha256 cellar: :any, arm64_golden_gate: "4181bf4af297ea071433b45b2d667c82912b7f0d173ed22da7eb96a08c355751"
    sha256 cellar: :any, arm64_tahoe:       "6374adde22d69ac460b7c22741e42c4c9297bcf29a9fa9ec6e9d47062292b7b7"
    sha256 cellar: :any, x86_64_linux:      "569873fbbf11e18a96df0713f92ada9be92dfade5fd6b2eb961d1bddca31bdac"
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
