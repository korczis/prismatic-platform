defmodule Mix.Tasks.Routes.Snapshot do
  @moduledoc """
  Generates a JSON snapshot of all Phoenix routes.

  Usage:
      mix routes.snapshot
      mix routes.snapshot --output tmp/routes.json

  This task analyzes the Phoenix router and generates a structured JSON
  snapshot of all defined routes, including their HTTP methods, paths,
  controllers, and actions.
  """

  use Mix.Task

  @shortdoc "Generate JSON snapshot of all Phoenix routes"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("compile")
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [output: :string],
        aliases: [o: :output]
      )

    output_path = Map.get(opts, :output) || "tmp/routes_snapshot.json"

    routes = get_all_routes()

    snapshot = %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_routes: length(routes),
      routes: routes
    }

    # Ensure output directory exists
    output_path |> Path.dirname() |> File.mkdir_p!()

    # Write snapshot
    File.write!(output_path, Jason.encode!(snapshot, pretty: true))

    Mix.shell().info("✅ Routes snapshot generated: #{output_path}")
    Mix.shell().info("📊 Total routes: #{length(routes)}")
  end

  defp get_all_routes do
    router = PrismaticWeb.Router

    # Phoenix.Router.routes/1 may not be available at compile time in umbrella apps
    # Use runtime invocation to avoid compilation warnings
    if function_exported?(Phoenix.Router, :routes, 1) do
      apply(Phoenix.Router, :routes, [router])
      |> Enum.map(fn route ->
        %{
          verb: route.verb |> to_string() |> String.upcase(),
          path: route.path,
          controller: route.plug |> inspect(),
          action: route.plug_opts |> to_string(),
          helper: route.helper,
          metadata: route.metadata
        }
      end)
      |> Enum.sort_by(& &1.path)
    else
      Mix.shell().error("Phoenix.Router.routes/1 not available. Ensure Phoenix is loaded.")
      []
    end
  end
end
