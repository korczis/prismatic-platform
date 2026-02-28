defmodule Mix.Tasks.Sparkline.Openapi.Generate do
  @moduledoc """
  Generates OpenAPI JSON specification for the Sparkline API.

  ## Usage

      mix sparkline.openapi.generate
      mix sparkline.openapi.generate --output /path/to/spec.json
  """

  use Mix.Task

  @shortdoc "Generates OpenAPI JSON specification"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("compile")
    Application.ensure_all_started(:sparkline)

    {opts, _} = OptionParser.parse!(args, strict: [output: :string])
    output_path = Keyword.get(opts, :output, "priv/static/openapi.json")

    spec = SparklineWeb.ApiSpec.spec()
    json = Jason.encode!(spec, pretty: true)

    # Ensure directory exists
    output_path
    |> Path.dirname()
    |> File.mkdir_p!()

    File.write!(output_path, json)

    Mix.shell().info("OpenAPI spec generated at: #{output_path}")
  end
end
