class Granian < Formula
  include Language::Python::Virtualenv

  desc "Rust HTTP server for Python ASGI/RSGI/WSGI applications"
  homepage "https://github.com/emmett-framework/granian"
  url "https://files.pythonhosted.org/packages/b2/5e/b8d6c268d6fada1ae69c124347f50f46c35be334cd80c7ac99a27782ca9e/granian-2.8.10.tar.gz"
  sha256 "18107b45703806c3976afb0099ccd0fff079c3510be34b85e2e90d2e16953863"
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
    url "https://files.pythonhosted.org/packages/fa/42/02c739ce85fb2ee8d99212c61417da8140c6b87e9d97c430bea520d76044/uvloop-0.23.0.tar.gz"
    sha256 "28d160f51ab4da3b187063652e643dea6831072add4adc1e6d62afbe73b6be27"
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
