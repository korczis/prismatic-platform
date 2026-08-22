defmodule PrismaticConversations.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_conversations,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [
        ignore_modules: [
          # Ecto schemas require PostgreSQL (integration-tested separately)
          PrismaticConversations.Source,
          PrismaticConversations.ImportRun,
          PrismaticConversations.Conversation,
          PrismaticConversations.Message,
          PrismaticConversations.ContentBlock,
          PrismaticConversations.Attachment,
          PrismaticConversations.Repo
        ],
        threshold: 90
      ],
      docs: [
        main: "PrismaticConversations",
        extras: ["README.md"]
      ]
    ]
  end

  def application do
    [
      mod: {PrismaticConversations.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:ecto, "~> 3.11"},
      {:ecto_sql, "~> 3.11"},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end
end
