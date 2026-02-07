defmodule Mix.Tasks.Openapi.Generate do
  @moduledoc """
  Generate OpenAPI JSON specification file from the API spec module.

  ## Usage

      mix openapi.generate

  This will generate the OpenAPI specification at `priv/openapi.json`.
  """

  use Mix.Task

  @requirements ["app.config", "app.start"]

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("compile")

    # Get the OpenAPI spec from our ApiSpec module
    spec = AppAiDriftWeb.ApiSpec.spec()

    # Convert to JSON
    json = Jason.encode!(spec, pretty: true)

    # Write to file
    path = Path.join([:code.priv_dir(:ai_drift_web), "openapi.json"])
    File.write!(path, json)

    Mix.shell().info("OpenAPI specification generated at: #{path}")
  end
end
