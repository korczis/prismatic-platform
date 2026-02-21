defmodule PrismaticLean4.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_lean4,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticLean4.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp description do
    "Lean4 formal verification integration for Prismatic Platform Trinity Bridge"
  end

  defp package do
    [
      name: "prismatic_lean4",
      files: ~w(lib theorems trinity_bridge mix.exs README.md),
      licenses: ["MIT"],
      links: %{"GitHub" => "https://github.com/korczis/prismatic-platform"}
    ]
  end

  defp docs do
    [
      main: "PrismaticLean4",
      extras: ["README.md"]
    ]
  end
end
