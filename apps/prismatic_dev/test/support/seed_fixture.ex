defmodule Prismatic.Dev.SeedFixture do
  @moduledoc """
  Test helper: a git fixture repository with a fake Mix build directory whose
  `compile.elixir` manifest carries the repository's absolute path, exactly
  where Mix records `File.cwd!()` (element 5 of the 10-tuple).
  """

  alias Prismatic.Dev.GitFixture

  @files %{
    "mix.exs" =>
      "defmodule Fx.MixProject do\n  use Mix.Project\n  def project, do: [app: :fx]\nend\n",
    "mix.lock" => "%{}\n",
    "config/config.exs" => "import Config\n",
    "apps/app/mix.exs" => "defmodule App.MixProject do\nend\n",
    "apps/app/lib/app.ex" => "defmodule App do\nend\n"
  }

  @doc "Initialise a main fixture repository with project files; returns its canonical root."
  @spec init_repo!(Path.t()) :: String.t()
  def init_repo!(dir), do: GitFixture.init_main!(dir, @files)

  @doc "Add a commit touching `rel` in `root`; returns its sha."
  @spec commit!(String.t(), String.t(), String.t()) :: String.t()
  def commit!(root, rel, content) do
    GitFixture.write_files!(root, %{rel => content})
    GitFixture.git!(root, ["add", "-A"])
    GitFixture.git!(root, ["commit", "-q", "-m", "fixture #{rel}"])
    GitFixture.git!(root, ["rev-parse", "HEAD"])
  end

  @doc "The manifest term Mix would write for app `app` compiled under `root`."
  @spec manifest_term(String.t(), String.t()) :: tuple()
  def manifest_term(root, app \\ "app") do
    app_dir = Path.join([root, "apps", app])

    sources = %{
      "lib/app.ex" =>
        {:source, 20, 1_787_000_000, <<9, 9, 9>>, [], [], [], [],
         [{Path.join(root, "README.md"), {0, 0}, nil}], [App], []}
    }

    {28, %{App => {:module, ["lib/app.ex"], nil, false, 1}}, sources, %{}, [],
     {[], ["lib"], app_dir, false}, %{local: [], config: [], lock: [], compile_env: []},
     1_787_000_001, 1_787_000_002, {%{}, %{}}}
  end

  @doc """
  Create `build_dir/lib/<app>/{.mix/compile.elixir,ebin/...}` recording `root`
  as the compile cwd. Returns `build_dir`.
  """
  @spec write_build!(Path.t(), String.t(), String.t()) :: Path.t()
  def write_build!(build_dir, root, app \\ "app") do
    mix_dir = Path.join([build_dir, "lib", app, ".mix"])
    ebin = Path.join([build_dir, "lib", app, "ebin"])
    File.mkdir_p!(mix_dir)
    File.mkdir_p!(ebin)

    File.write!(
      Path.join(mix_dir, "compile.elixir"),
      :erlang.term_to_binary(manifest_term(root, app), [:compressed])
    )

    File.write!(Path.join(mix_dir, "compile.lock"), "")
    File.write!(Path.join(ebin, "Elixir.App.beam"), "beam-bytes")

    File.write!(
      Path.join(ebin, [app, ".app"] |> IO.iodata_to_binary()),
      "{application, app, []}."
    )

    build_dir
  end

  @doc "Decode the `compile.elixir` manifest of `app` under `build_dir`."
  @spec read_manifest!(Path.t(), String.t()) :: tuple()
  def read_manifest!(build_dir, app \\ "app") do
    [build_dir, "lib", app, ".mix", "compile.elixir"]
    |> Path.join()
    |> File.read!()
    |> :erlang.binary_to_term()
  end

  @doc "The compile cwd recorded in the manifest of `app` under `build_dir`."
  @spec recorded_cwd!(Path.t(), String.t()) :: String.t()
  def recorded_cwd!(build_dir, app \\ "app") do
    {_, _, cwd, _} = build_dir |> read_manifest!(app) |> elem(5)
    cwd
  end
end
