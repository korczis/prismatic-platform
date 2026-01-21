defmodule PrismaticTraits.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_traits,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      description: description(),
      package: package(),
      aliases: aliases(),
      elixirc_paths: elixirc_paths(Mix.env()),
      test_coverage: [tool: ExCoveralls],
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticTraits.Application, []}
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test
      ]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:typed_struct, "~> 0.3"},

      # Testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:dev, :test]},
      {:mox, "~> 1.1", only: :test}
    ]
  end

  defp description do
    """
    Comprehensive psychological traits and modalities library for LLM personality modeling.
    949 trait modules across 43 categories including cognitive, emotional, behavioral,
    motivational, and specialized psychological traits.
    """
  end

  defp package do
    [
      maintainers: ["Tomas Korcak"],
      licenses: ["MIT"],
      links: %{"GitLab" => @source_url}
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      extras: ["README.md", "TRAITS.md"],
      groups_for_modules: [
        Core: [
          PrismaticTraits,
          PrismaticTraits.TraitBehaviour,
          PrismaticTraits.Manager,
          PrismaticTraits.Mental
        ],
        "Cognitive Traits": ~r/PrismaticTraits\.Cognitive\./,
        "Emotional Traits": ~r/PrismaticTraits\.Emotional\./,
        "Behavioral Traits": ~r/PrismaticTraits\.Behavioral\./,
        "Motivational Traits": ~r/PrismaticTraits\.Motivational\./,
        "Personality Traits": ~r/PrismaticTraits\.Personality\./,
        "Adaptive Traits": ~r/PrismaticTraits\.Adaptive\./,
        "Interpersonal Traits": ~r/PrismaticTraits\.Interpersonal\./,
        "Ethical Traits": ~r/PrismaticTraits\.Ethical\./,
        "Social Traits": ~r/PrismaticTraits\.Social\./
      ]
    ]
  end

  defp aliases do
    [
      "traits.list": ["run -e 'PrismaticTraits.list_all() |> IO.inspect()'"],
      "traits.stats": ["run -e 'PrismaticTraits.stats() |> IO.inspect()'"]
    ]
  end
end
