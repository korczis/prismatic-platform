defmodule PrismaticVisitorIntelligence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_visitor_intelligence,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      test_coverage: [tool: ExCoveralls],
      aliases: aliases(),
      deps: deps()
    ]
  end

  def application do
    [
      mod: {PrismaticVisitorIntelligence.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:prismatic, in_umbrella: true},
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage, in_umbrella: true},

      # Broadway for high-throughput ingestion
      {:broadway, "~> 1.1"},

      # GenStage for streaming
      {:gen_stage, "~> 1.2"},

      # Flow for parallel processing
      {:flow, "~> 1.2"},

      # JSON encoding
      {:jason, "~> 1.2"},

      # Plug.Crypto - HMAC-signed, expiring, subject-bound tokens for GDPR
      # erasure/export authorization (see GDPR.TokenSecret).
      #
      # This was {:phoenix, "~> 1.8"} solely for Phoenix.Token. That pulled the whole
      # web framework into a domain app. Phoenix.Token.sign/verify with a BINARY secret
      # is a verbatim pass-through to Plug.Crypto.sign/verify
      # (deps/phoenix/lib/phoenix/token.ex:139-143 and :231-235), so the swap is
      # byte-identical — same salt, same opts, same token format, previously issued
      # tokens still verify. Phoenix's own `byte_size(secret) >= 20` guard is not lost:
      # GDPR.TokenSecret.fetch!/0 already enforces a stricter 32-byte minimum.
      {:plug_crypto, "~> 2.0"},

      # HTTP client
      {:req, "~> 0.5"},

      # WebSocket server (Cowboy)
      {:cowboy, "~> 2.7"},

      # Telemetry
      {:telemetry, "~> 1.2"},

      # Testing
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.16", only: :test}
    ]
  end

  defp aliases do
    []
  end
end
