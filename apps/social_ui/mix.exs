defmodule SocialUi.MixProject do
  use Mix.Project

  def project do
    [
      app: :social_ui,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {SocialUi.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Phoenix Framework (match versions from prismatic_web)
      {:phoenix, "~> 1.8.1"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:plug_cowboy, "~> 2.7"},

      # JSON encoding/decoding
      {:jason, "~> 1.4"},

      # UI components (match version from prismatic_web)
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1,
       override: true},

      # All social apps
      {:prismatic_social_core, in_umbrella: true},
      {:app_social_driver, in_umbrella: true},
      {:social_vault, in_umbrella: true},
      {:app_social_agents, in_umbrella: true},
      {:app_social_fb, in_umbrella: true},
      {:social_test_support, in_umbrella: true, only: :test},

      # Testing
      {:mox, "~> 1.0", only: :test}
    ]
  end
end
