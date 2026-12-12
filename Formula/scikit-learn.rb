class ScikitLearn < Formula
  include Language::Python::Virtualenv

  desc "Python module for machine learning"
  homepage "https://scikit-learn.org"
  url "https://files.pythonhosted.org/packages/6a/da/b51443e5b14fa8958d7b48adf27efd7f81b6086a30531ba38b04d03d36ef/scikit_learn-1.10.0.tar.gz"
  sha256 "e69db5781da26e02a7b626538ca35738036431239ca29b45ce7c37a9bdc2c219"
  license "BSD-3-Clause"

  bottle do
    root_url "https://ghcr.io/v2/ingmarstein/paperless-ngx"
    manifest_sha256 "275df95518dba54cf8d09fee83d88c4e45a6a1372ac35769cac21ae3b19760c7"
    sha256 cellar: :any, arm64_golden_gate: "000407d1e3749df9c9df7c5e76e5b89e981f70e595865e61d8f96eed01278ecb"
    sha256 cellar: :any, arm64_tahoe:       "2b5d40d5144c78f0586efc51fc3504bcce3b7d9f5e9728902498e0593acd0549"
    sha256 cellar: :any, x86_64_linux:      "ef2af6b036ae2c12a0f6d9ed3e0aa93fcf23ac164abbaabaff70e5c48dd77c67"
  end

  depends_on "cython" => :build
  depends_on "meson" => :build
  depends_on "ninja" => :build
  depends_on "pkgconf" => :build
  depends_on "python-setuptools" => :build
  depends_on "rust" => :build
  depends_on "libomp"
  depends_on "numpy"
  depends_on "python@3.14"
  depends_on "scipy"

  on_linux do
    depends_on "patchelf" => :build
  end

  pypi_packages exclude_packages: %w[numpy scipy]

  resource "cloudpickle" do
    url "https://files.pythonhosted.org/packages/59/df/0bf7ef6c2534c140bb4c3d787e1557542e50a96b393659efaa4f39f9a45a/cloudpickle-3.1.3.tar.gz"
    sha256 "cbe9fde14429a5db009ea05ce94e5182cf998c97b96918d50c10f73f9c2f4f33"
  end

  resource "joblib" do
    url "https://files.pythonhosted.org/packages/d5/1d/537ab090f302b838943a1b56497dd53059b9a9b46a074936470173a2e207/joblib-1.6.0.tar.gz"
    sha256 "2ccc96785b12046c08fd6d55839c12857831b54a3c1673ffadd2f04bfc4eda03"
  end

  resource "narwhals" do
    url "https://files.pythonhosted.org/packages/bd/9c/99e9985bc677f8ec846638c3ba2bc359ffa26f73bf5e598168b5dcfcd39d/narwhals-2.31.0.tar.gz"
    sha256 "f41ade477d3e252841b2dc89b6085933f598560859fc32413f8b0dab636a8aec"
  end

  resource "threadpoolctl" do
    url "https://files.pythonhosted.org/packages/56/97/b4748951a683e369513691c8eea33d100298d556308dcb0ab66b132a67f0/threadpoolctl-3.8.0.tar.gz"
    sha256 "01080674ad7ac6182429c918a79de92da789bb448acc02fc0b620b1abd6b6137"
  end

  def python3
    "python3.14"
  end

  def install
    # Install deps and sklearn into shared site-packages (like numpy/scipy)
    resources.each do |r|
      next if r.name == "cloudpickle"

      r.stage do
        system python3, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."
      end
    end
    system python3, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."
    # cloudpickle's source distribution uses the legacy flit metadata table,
    # which flit_core 4 rejects, so install its wheel instead of building it.
    cloudpickle = resource("cloudpickle")
    wheel_args = std_pip_args(build_isolation: true) - ["--no-binary=:all:"]
    system python3, "-m", "pip", "install", *wheel_args, "cloudpickle==#{cloudpickle.version}"
  end

  post_install_steps do
    remove "{{HOMEBREW_PREFIX}}/lib/python*.*/site-packages/sklearn/**/*.pyc"
  end

  test do
    (testpath/"test.py").write <<~PYTHON
      from sklearn.datasets import load_iris
      from sklearn.model_selection import train_test_split
      from sklearn.neighbors import KNeighborsClassifier

      X, y = load_iris(return_X_y=True)
      X_train, X_test, y_train, y_test = train_test_split(X, y, random_state=0)
      clf = KNeighborsClassifier()
      clf.fit(X_train, y_train)
      score = clf.score(X_test, y_test)
      assert score > 0.9, f"Expected accuracy > 0.9, got {score}"
    PYTHON
    system python3, testpath/"test.py"
  end
end
