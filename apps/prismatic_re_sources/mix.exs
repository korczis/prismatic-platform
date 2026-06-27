defmodule PrismaticReSources.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :prismatic_re_sources,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      mod: {PrismaticReSources.Application, []},
      extra_applications: [:logger, :ssl, :crypto]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Source behaviour implemented by the Sreality adapter.
      {:prismatic_osint_core, in_umbrella: true},
      # HTTP client stack — matches prismatic_property_intelligence (Tesla + hackney).
      {:tesla, "~> 1.8"},
      {:hackney, "~> 1.18"},
      {:jason, "~> 1.4"},
      # Testing
      {:bypass, "~> 2.1", only: :test}
    ]
  end
end
