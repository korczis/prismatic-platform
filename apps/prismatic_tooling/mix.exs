defmodule PrismaticTooling.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_tooling,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:jason, "~> 1.4"},
      {:finch, "~> 0.13"},
      {:ecto_sql, "~> 3.10"},
      {:prismatic_core, in_umbrella: true}
    ]
  end
end
