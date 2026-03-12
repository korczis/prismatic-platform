defmodule PrismaticAudio.MixProject do
  use Mix.Project

  # ARCHER SUPREME TACTICAL FIX: Skip NIF compilation until toolchain fixed
  # Issue: Apple clang 17.0.0 produces ThinLTO summaries incompatible with Rust linker
  # Error: "Invalid summary version 12. Version should be in the range [1-10]"
  # To re-enable: Set PRISMATIC_AUDIO_NIF=1 environment variable
  @skip_nif System.get_env("PRISMATIC_AUDIO_NIF") != "1"

  def project do
    base_config = [
      app: :prismatic_audio,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      description: description(),
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ]
    ]

    # Only include rustler_crates when NIF compilation is enabled
    if @skip_nif do
      base_config
    else
      Keyword.put(base_config, :rustler_crates, rustler_crates())
    end
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticAudio.Application, []}
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp description do
    """
    PrismaticAudio - Isolated Speech-to-Text processing system with hybrid multi-provider routing.
    Provides real-time audio transcription via cloud providers (Deepgram, AssemblyAI) with local
    Whisper fallback for privacy-preserving scenarios.
    """
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    base_deps = [
      {:prismatic_core, in_umbrella: true},
      {:telemetry, "~> 1.2"},
      {:telemetry_poller, "~> 1.0"},
      {:req, "~> 0.5"},
      {:stream_data, "~> 1.1", only: :test},
      {:excoveralls, "~> 0.18", only: :test}
    ]

    # Only include rustler when NIF compilation is enabled
    if @skip_nif do
      base_deps
    else
      base_deps ++ [{:rustler, "~> 0.34 or ~> 0.35 or ~> 0.36 or ~> 0.37"}]
    end
  end

  defp rustler_crates do
    [
      prismatic_audio_native: [
        path: "native/prismatic_audio_native",
        mode: rustler_mode(Mix.env())
      ]
    ]
  end

  defp rustler_mode(:prod), do: :release
  defp rustler_mode(_), do: :debug
end
