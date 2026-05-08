defmodule Prismatic.Umbrella.MixProject do
  use Mix.Project

  def project do
    [
      apps_path: "apps",
      version: "0.1.0",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      listeners: [Phoenix.CodeReloader],
      releases: releases()
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Dependencies can be Hex packages:
  #
  #   {:mydep, "~> 0.3.0"}
  #
  # Or git/path repositories:
  #
  #   {:mydep, git: "https://github.com/elixir-lang/mydep.git", tag: "0.1.0"}
  #
  # Type "mix help deps" for more examples and options.
  #
  # Dependencies listed here are available only for this project
  # and cannot be accessed from applications inside the apps/ folder.
  defp deps do
    [
      # Required to run "mix format" on ~H/.heex files from the umbrella root
      {:phoenix_live_view, "~> 1.1.0"},

      # Development and quality tools
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:bunt, "~> 1.0", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  #
  # Aliases listed here are available only for this project
  # and cannot be accessed from applications inside the apps/ folder.
  defp aliases do
    [
      # run `mix setup` in all child apps
      setup: ["cmd mix setup"],
      precommit: ["compile --warning-as-errors", "deps.unlock --unused", "format", "credo --strict", "test"],
      docs: ["docs", "cmd mix docs"],
      quality: ["format", "credo --strict", "dialyzer"],
      "docs.serve": ["docs", "do --app prismatic_web cmd mix phx.server"]
    ]
  end

  # Release configuration for production deployment
  defp releases do
    [
      prismatic: [
        include_executables_for: [:unix],
        applications: [
          prismatic: :permanent,
          prismatic_web: :permanent,
          prismatic_crawler: :permanent
        ],
        version: "0.1.0",
        steps: [:assemble, &copy_bin_files/1]
      ]
    ]
  end

  # Copy custom scripts to release bin directory
  defp copy_bin_files(release) do
    File.cp!("rel/migrate.sh", Path.join([release.path, "bin", "migrate"]))
    File.chmod!(Path.join([release.path, "bin", "migrate"]), 0o755)
    release
  end
end
