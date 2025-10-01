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
      releases: releases(),

      # Test coverage configuration
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.json": :test,
        "coveralls.xml": :test,
        "coveralls.github": :test,
        "test.all": :test,
        "test.unit": :test,
        "test.integration": :test,
        "test.e2e": :test,
        "test.property": :test,
        "test.contract": :test,
        "test.performance": :test,
        ci: :test,
        "ci.full": :test
      ]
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
      {:phoenix_live_view, ">= 0.0.0"},

      # HTTP client for LLM provider integrations
      {:req, "~> 0.5"},

      # Fault tolerance libraries
      {:retry, "~> 0.19"},
      # Exponential backoff for retries
      {:fuse, "~> 2.5"},
      # Circuit breakers for fault isolation

      # Development and quality tools
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:styler, "~> 1.0", only: [:dev, :test], runtime: false},
      {:bunt, "~> 1.0", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Test coverage
      {:excoveralls, "~> 0.18", only: :test},

      # Property-based testing
      {:stream_data, "~> 1.0", only: :test},

      # Security audit
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.13", only: [:dev, :test], runtime: false}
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
      precommit: [
        "compile --warning-as-errors",
        "deps.unlock --unused",
        "format",
        "credo --strict",
        "test"
      ],
      docs: ["docs", "cmd mix docs"],
      quality: ["format", "credo --strict", "dialyzer"],
      "docs.serve": ["docs", "cmd --app prismatic_web mix phx.server"],

      # Testing aliases
      "test.all": ["test --cover"],
      "test.unit": ["test test/**/schemas/ test/**/llm/"],
      "test.integration": ["test test/**/integration/ --timeout 120000"],
      "test.e2e": ["test test/**/end_to_end/ --timeout 300000"],
      "test.property": ["test test/**/property_test.exs --max-failures 1"],
      "test.contract": ["test test/**/contract_test.exs"],
      "test.performance": ["test test/**/performance/ --timeout 600000"],

      # Coverage aliases
      coverage: ["coveralls"],
      "coverage.detail": ["coveralls.detail"],
      "coverage.html": ["coveralls.html"],
      "coverage.json": ["coveralls.json"],
      "coverage.xml": ["coveralls.xml"],
      "coverage.github": ["coveralls.github"],

      # Security aliases
      audit: ["deps.audit", "hex.audit", "sobelow --config"],

      # CI/CD aliases
      ci: ["quality", "test.all", "coverage.json", "audit"],
      "ci.full": [
        "quality",
        "test.unit",
        "test.integration",
        "test.contract",
        "test.property",
        "coverage.json",
        "audit"
      ]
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
          prismatic_crawler: :permanent,
          prismatic_agents: :permanent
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
