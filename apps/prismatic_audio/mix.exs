defmodule PrismaticAudio.MixProject do
  use Mix.Project

  def project do
    [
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
      rustler_crates: rustler_crates()
    ]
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
    [
      {:telemetry, "~> 1.2"},
      {:telemetry_poller, "~> 1.0"},
      {:rustler, "~> 0.34 or ~> 0.35 or ~> 0.36 or ~> 0.37"},
      {:req, "~> 0.5"}
    ]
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
