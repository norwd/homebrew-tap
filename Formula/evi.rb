class Evi < Formula
  desc "Vi 'workalike' with many additional features"
  homepage "https://evi-editor.codeberg.page"
  url "https://codeberg.org/evi-editor/evi.git",
      tag:      "evi10.0-release",
      revision: "2a40db6daa9a6cadb74149e67d2fb6ea0cbceab4"
  license "GPL-3.0-or-later"
  version_scheme 3
  compatibility_version 1
  head "https://codeberg.org/evi-editor/evi.git", branch: "master"

  livecheck do
    url "https://codeberg.org/api/v1/repos/evi-editor/evi/releases/latest"
    strategy :json do |json|
      json["tag_name"]&.delete_prefix("evi")&.delete_suffix("-release")
    end
  end

  depends_on "gettext"
  depends_on "libsodium"
  depends_on "ncurses"
  depends_on "lua" => :optional

  uses_from_macos "perl" => [:build, :test]

  on_linux do
    depends_on "acl"
  end

  conflicts_with "ex-vi", because: "EVi and ex-vi both install ex, vi, and view binaries"
  conflicts_with "macvim", because: "EVi and macvim both install ex, vi, and view binaries"
  conflicts_with "vim", because: "EVi and vim both install ex, vi, and view binaries"
  conflicts_with "vim-classic", because: "EVi and vim-classic both install ex, vi, and view binaries"

  def extra_deps = deps.select { |dep| dep.build? && dep.test? }

  def install
    ENV.prepend_path "PATH", formula_opt_libexec("python@3.14")/"bin"

    # Allow dynamically loading formulae libraries when not linked
    extra_deps.each do |dep|
      extra_rpath = dep.to_formula.opt_lib
      extra_rpath = rpath(target: extra_rpath) if OS.mac? # cannot use $ORIGIN
      ENV.append "LDFLAGS", "-Wl,-rpath,#{extra_rpath}"
    end

    # Allow EVi commit sha to be shown with --version
    head_commit = Utils.safe_popen_read("git", "rev-parse", "--short", "HEAD").strip
    ENV.append "CFLAGS", "-DEVI_VERSION_GIT_SHA='\"#{head_commit}\"'"

    # We specify HOMEBREW_PREFIX as the prefix to make vim look in the
    # the right place (HOMEBREW_PREFIX/share/vim/{vimrc,vimfiles}) for
    # system vimscript files. We specify the normal installation prefix
    # when calling "make install".
    args = %W[
      --prefix=#{HOMEBREW_PREFIX}
      --mandir=#{man}
      --enable-multibyte
      --with-tlib=ncurses
      --enable-cscope
      --enable-terminal
      --disable-gui
      --without-x
      --with-compiledby=Homebrew
    ]

    if build.with? "lua"
      args << "--enable-luainterp=dynamic"
      args << "--with-lua-prefix=#{formula_opt_prefix("lua")}"
    end

    system "./configure", *args
    system "make"
    # Parallel install could miss some symlinks
    # https://github.com/vim/vim/issues/1031 (predates forking, still applies to EVi)
    ENV.deparallelize
    system "make", "install", "prefix=#{prefix}"
    bin.install_symlink "evi" => "vi"
  end

  def caveats
    deps_list = extra_deps.map(&:name).join(", ")
    "Additional features can be enabled by installing: #{deps_list}"
  end

  test do
    assert_match "+gettext", shell_output("#{bin}/evi --version")
    assert_match "+sodium", shell_output("#{bin}/evi --version")

    if build.with? "lua"
      assert_match "+lua", shell_output("#{bin}/evi --version")
    else
      assert_match "-lua", shell_output("#{bin}/evi --version")
    end
  end
end
