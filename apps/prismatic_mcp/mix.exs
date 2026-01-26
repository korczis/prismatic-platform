defmodule PrismaticMcp.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_mcp,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      aliases: aliases()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :runtime_tools, :os_mon],
      mod: {Prismatic.MCP.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:nimble_options, "~> 1.1"},
      {:gen_state_machine, "~> 3.0"},
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # HTTP client for external MCP servers (Variant A)
      {:req, "~> 0.5"},

      # Connection pooling (Variant A)
      {:poolboy, "~> 1.5"},

      # WebSocket support
      {:websock, "~> 0.5"},
      {:websock_adapter, "~> 0.5"},

      # Circuit breaker
      {:fuse, "~> 2.5"},

      # JSON Schema validation
      {:ex_json_schema, "~> 0.10"},

      # Testing
      {:mox, "~> 1.1", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:propcheck, "~> 1.4", only: :test},

      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_kernel, in_umbrella: true}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp aliases do
    [
      test: ["test --warnings-as-errors"],
      "test.cover": ["coveralls.html"]
    ]
  end
end
