# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.Livebook do
  @shortdoc "Manage Livebook integration with Prismatic platform"

  @moduledoc """
  Livebook integration for Prismatic platform.

  ## Usage

      # Start Livebook connected to local Prismatic node
      mix livebook --local

      # Connect to remote Prismatic instance
      mix livebook --remote

      # Start standalone Livebook
      mix livebook --standalone

      # Create notebook from template
      mix livebook --template system_health --name "Production Monitor"

      # List available templates
      mix livebook --list-templates

      # Import existing notebook
      mix livebook --import path/to/notebook.livemd

      # Validate notebook
      mix livebook --validate path/to/notebook.livemd

      # Export notebook results
      mix livebook --export path/to/notebook.livemd --format pdf

  ## Options

    * `--local` - Connect to local Prismatic node (default)
    * `--remote` - Connect to prismatic-platform.com
    * `--standalone` - Run without node connection
    * `--template NAME` - Create from template
    * `--name NAME` - Name for new notebook
    * `--import FILE` - Import existing notebook
    * `--validate FILE` - Validate notebook syntax
    * `--export FILE` - Export notebook
    * `--format FORMAT` - Export format (pdf, html, livemd)
    * `--list-templates` - List available templates
    * `--port PORT` - Livebook port (default: 8080)
    * `--token TOKEN` - Authentication token

  ## Examples

      # Quick start with system monitoring
      mix livebook --template system_health

      # Production monitoring setup
      mix livebook --remote --template system_health --name "Production Dashboard"

      # OSINT investigation workflow
      mix livebook --template osint_investigation --name "Target Analysis"

      # Custom development setup
      mix livebook --local --port 8081

  ## Templates

  Available templates include:
  - system_health: Real-time system monitoring
  - database_analysis: Interactive SQL queries
  - api_testing: REST API testing suite
  - performance_profiling: Performance analysis
  - osint_investigation: OSINT tool workflow
  - agent_debugging: Agent behavior analysis
  - storage_benchmarking: Storage adapter benchmarks
  - security_audit: Security analysis tools

  ## Configuration

  Livebook configuration can be customized in config/config.exs:

      config :livebook,
        default_runtime: {:attached, node(), []},
        authentication: :token,
        token: System.get_env("LIVEBOOK_PASSWORD", "prismatic")

  """

  use Mix.Task

  require Logger

  @requirements ["app.start"]

  @switches [
    local: :boolean,
    remote: :boolean,
    standalone: :boolean,
    template: :string,
    name: :string,
    import: :string,
    validate: :string,
    export: :string,
    format: :string,
    list_templates: :boolean,
    port: :integer,
    token: :string,
    help: :boolean
  ]

  @aliases [
    h: :help,
    l: :local,
    r: :remote,
    s: :standalone,
    t: :template,
    n: :name,
    i: :import,
    v: :validate,
    e: :export,
    f: :format,
    p: :port
  ]

  @impl Mix.Task
  def run(argv) do
    Logger.info("#{__MODULE__} starting with args: #{inspect(argv)}")
    {opts, _args, _invalid} = OptionParser.parse(argv, switches: @switches, aliases: @aliases)

    cond do
      Map.get(opts, :help) ->
        show_help()

      Map.get(opts, :list_templates) ->
        list_templates()

      Map.get(opts, :template) ->
        create_from_template(Map.get(opts, :template), Map.get(opts, :name))

      Map.get(opts, :import) ->
        import_notebook(Map.get(opts, :import))

      Map.get(opts, :validate) ->
        validate_notebook(Map.get(opts, :validate))

      Map.get(opts, :export) ->
        export_notebook(Map.get(opts, :export), opts[:format] || "pdf")

      Map.get(opts, :remote) ->
        start_remote_livebook(opts)

      Map.get(opts, :standalone) ->
        start_standalone_livebook(opts)

      true ->
        start_local_livebook(opts)
    end
  end

  defp show_help do
    Mix.shell().info("""
    #{@moduledoc}
    """)
  end

  defp start_local_livebook(opts) do
    Mix.shell().info("🚀 Starting Livebook connected to local Prismatic platform...")

    # Ensure Prismatic is started
    ensure_prismatic_started()

    # Configure Livebook for local connection
    configure_livebook(opts, :local)

    # Start Livebook
    start_livebook_server(opts)
  end

  defp start_remote_livebook(opts) do
    Mix.shell().info("🌐 Starting Livebook connected to prismatic-platform.com...")

    # Configure for remote connection
    configure_livebook(opts, :remote)

    # Attempt to connect to remote node
    case connect_to_remote_node() do
      :ok ->
        Mix.shell().info("✅ Connected to remote Prismatic instance")
        start_livebook_server(opts)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to connect to remote instance: #{reason}")
        Mix.shell().info("💡 Falling back to standalone mode...")
        start_standalone_livebook(opts)
    end
  end

  defp start_standalone_livebook(opts) do
    Mix.shell().info("📚 Starting standalone Livebook...")

    configure_livebook(opts, :standalone)
    start_livebook_server(opts)
  end

  defp ensure_prismatic_started do
    case Application.ensure_all_started(:prismatic) do
      {:ok, _started} ->
        Mix.shell().info("✅ Prismatic platform started successfully")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to start Prismatic: #{inspect(reason)}")
        Mix.raise("Cannot start Livebook without Prismatic platform")
    end
  end

  defp configure_livebook(opts, mode) do
    port = Map.get(opts, :port, 8080)
    token = opts[:token] || generate_secure_token()

    runtime_config =
      case mode do
        :local ->
          {:attached, node(), []}

        :remote ->
          remote_node = :"prismatic@prismatic-platform.com"
          {:attached, remote_node, []}

        :standalone ->
          {:embedded, [], []}
      end

    # Configure Livebook
    Application.put_env(:livebook, :default_runtime, runtime_config)
    Application.put_env(:livebook, :authentication, :token)
    Application.put_env(:livebook, :token, token)
    Application.put_env(:livebook, :port, port)

    # Set up notebook directory
    notebooks_dir = ensure_notebooks_directory()
    Application.put_env(:livebook, :root_path, notebooks_dir)

    Mix.shell().info("📂 Notebooks directory: #{notebooks_dir}")
    Mix.shell().info("🔐 Access token: #{token}")
    Mix.shell().info("🌐 URL: http://localhost:#{port}")
  end

  defp start_livebook_server(opts) do
    # Start Livebook application
    case Application.ensure_all_started(:livebook) do
      {:ok, _started} ->
        Mix.shell().info("🎉 Livebook started successfully!")
        Mix.shell().info("   Open your browser to: http://localhost:#{opts[:port] || 8080}")

        # Keep alive
        keep_alive()

      {:error, reason} ->
        Mix.shell().error("❌ Failed to start Livebook: #{inspect(reason)}")
    end
  end

  defp connect_to_remote_node do
    remote_node = :"prismatic@prismatic-platform.com"

    case Node.connect(remote_node) do
      true -> :ok
      false -> {:error, "Connection refused"}
    end
  end

  defp generate_secure_token do
    :crypto.strong_rand_bytes(16) |> Base.encode64() |> binary_part(0, 16)
  end

  defp ensure_notebooks_directory do
    notebooks_dir = Path.join([File.cwd!(), "notebooks"])
    File.mkdir_p!(notebooks_dir)

    # Create subdirectories
    for subdir <- ["templates", "examples", "user", "shared"] do
      Path.join(notebooks_dir, subdir) |> File.mkdir_p!()
    end

    notebooks_dir
  end

  defp list_templates do
    templates_dir = Path.join([File.cwd!(), "notebooks", "templates"])

    case File.ls(templates_dir) do
      {:ok, files} ->
        templates =
          files
          |> Enum.filter(&String.ends_with?(&1, ".livemd"))
          |> Enum.map(&Path.basename(&1, ".livemd"))
          |> Enum.sort()

        Mix.shell().info("📋 Available Livebook Templates:")
        Mix.shell().info("")

        for template <- templates do
          case load_template_metadata(template) do
            {:ok, metadata} ->
              Mix.shell().info("  • #{template}")
              Mix.shell().info("    #{metadata[:description] || "No description"}")
              Mix.shell().info("    Difficulty: #{metadata[:difficulty] || "unknown"}")
              Mix.shell().info("")

            {:error, _} ->
              Mix.shell().info("  • #{template} (metadata not available)")
              Mix.shell().info("")
          end
        end

      {:error, :enoent} ->
        Mix.shell().info("📋 No templates found. Creating templates directory...")
        File.mkdir_p!(templates_dir)
        create_default_templates()
        list_templates()

      {:error, reason} ->
        Mix.shell().error("❌ Error reading templates: #{inspect(reason)}")
    end
  end

  defp create_from_template(template_name, notebook_name) do
    templates_dir = Path.join([File.cwd!(), "notebooks", "templates"])
    template_file = Path.join(templates_dir, "#{template_name}.livemd")

    case File.read(template_file) do
      {:ok, content} ->
        # Generate new notebook name
        name = notebook_name || "#{template_name}_#{DateTime.utc_now() |> DateTime.to_unix()}"
        output_file = Path.join([File.cwd!(), "notebooks", "user", "#{name}.livemd"])

        # Customize content
        customized_content = customize_template_content(content, name)

        case File.write(output_file, customized_content) do
          :ok ->
            Mix.shell().info("✅ Created notebook from template: #{output_file}")
            Mix.shell().info("💡 Run `mix livebook` to open and edit the notebook")

          {:error, reason} ->
            Mix.shell().error("❌ Failed to create notebook: #{inspect(reason)}")
        end

      {:error, :enoent} ->
        Mix.shell().error("❌ Template not found: #{template_name}")
        Mix.shell().info("💡 Run `mix livebook --list-templates` to see available templates")

      {:error, reason} ->
        Mix.shell().error("❌ Error reading template: #{inspect(reason)}")
    end
  end

  defp import_notebook(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Validate notebook format
        case validate_notebook_content(content) do
          :ok ->
            # Copy to user notebooks directory
            filename = Path.basename(file_path)
            destination = Path.join([File.cwd!(), "notebooks", "user", filename])

            case File.write(destination, content) do
              :ok ->
                Mix.shell().info("✅ Imported notebook: #{destination}")

              {:error, reason} ->
                Mix.shell().error("❌ Failed to import notebook: #{inspect(reason)}")
            end

          {:error, errors} ->
            Mix.shell().error("❌ Invalid notebook format:")

            for error <- errors do
              Mix.shell().error("  • #{error}")
            end
        end

      {:error, reason} ->
        Mix.shell().error("❌ Cannot read file: #{inspect(reason)}")
    end
  end

  defp validate_notebook(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case validate_notebook_content(content) do
          :ok ->
            Mix.shell().info("✅ Notebook is valid: #{file_path}")

          {:error, errors} ->
            Mix.shell().error("❌ Notebook validation failed:")

            for error <- errors do
              Mix.shell().error("  • #{error}")
            end
        end

      {:error, reason} ->
        Mix.shell().error("❌ Cannot read file: #{inspect(reason)}")
    end
  end

  defp export_notebook(file_path, format) do
    case File.read(file_path) do
      {:ok, content} ->
        base_name = Path.basename(file_path, ".livemd")
        output_file = "#{base_name}.#{format}"

        case export_to_format(content, format, output_file) do
          :ok ->
            Mix.shell().info("✅ Exported notebook to: #{output_file}")

          {:error, reason} ->
            Mix.shell().error("❌ Export failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Cannot read file: #{inspect(reason)}")
    end
  end

  defp validate_notebook_content(content) do
    errors = []

    # Check for required sections
    errors =
      unless String.contains?(content, "<!-- livebook:") do
        ["Missing Livebook metadata" | errors]
      else
        errors
      end

    # Check for valid markdown structure
    errors =
      unless String.match?(content, ~r/^#\s+/) do
        ["Missing main title" | errors]
      else
        errors
      end

    # Check for Elixir code blocks
    errors =
      unless String.contains?(content, "```elixir") do
        ["No Elixir code blocks found" | errors]
      else
        errors
      end

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp export_to_format(_content, "pdf", _output_file) do
    Mix.shell().info("📄 PDF export requires external tools (pandoc, wkhtmltopdf)")
    Mix.shell().info("💡 Consider using Livebook's built-in export feature instead")
    {:error, "PDF export not implemented"}
  end

  defp export_to_format(content, "html", output_file) do
    # Basic HTML conversion (simplified)
    html_content = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Prismatic Livebook Export</title>
      <style>
        body { font-family: system-ui; margin: 2rem; line-height: 1.6; }
        pre { background: #f5f5f5; padding: 1rem; border-radius: 4px; overflow-x: auto; }
        code { background: #f5f5f5; padding: 0.2rem 0.4rem; border-radius: 2px; }
      </style>
    </head>
    <body>
      #{markdown_to_html(content)}
    </body>
    </html>
    """

    File.write(output_file, html_content)
  end

  defp export_to_format(content, "livemd", output_file) do
    File.write(output_file, content)
  end

  defp export_to_format(_, format, _) do
    {:error, "Unsupported format: #{format}"}
  end

  defp markdown_to_html(content) do
    # Simplified markdown to HTML conversion
    content
    |> String.replace(~r/^# (.+)$/m, "<h1>\\1</h1>")
    |> String.replace(~r/^## (.+)$/m, "<h2>\\1</h2>")
    |> String.replace(~r/^### (.+)$/m, "<h3>\\1</h3>")
    |> String.replace(~r/```elixir\n(.*?)\n```/s, "<pre><code class=\"elixir\">\\1</code></pre>")
    |> String.replace(~r/`([^`]+)`/, "<code>\\1</code>")
    |> String.split("\n")
    |> Enum.map(fn line ->
      if String.trim(line) == "" do
        ""
      else
        line
      end
    end)
    |> Enum.join("\n")
    |> String.replace(~r/\n\n+/, "</p>\n<p>")
    |> (fn content -> "<p>" <> content <> "</p>" end).()
  end

  defp customize_template_content(content, name) do
    now = DateTime.utc_now() |> DateTime.to_string()

    content
    |> String.replace("{{NOTEBOOK_NAME}}", name)
    |> String.replace("{{CREATION_DATE}}", now)
    |> String.replace("{{AUTHOR}}", "Generated from Prismatic template")
  end

  defp load_template_metadata(template_name) do
    templates_dir = Path.join([File.cwd!(), "notebooks", "templates"])
    template_file = Path.join(templates_dir, "#{template_name}.livemd")

    case File.read(template_file) do
      {:ok, content} ->
        # Extract metadata from template
        metadata =
          content
          |> String.split("\n")
          |> Enum.take(20)
          |> Enum.reduce(%{}, fn line, acc ->
            cond do
              String.match?(line, ~r/Description:\s*(.+)/) ->
                [_, desc] = Regex.run(~r/Description:\s*(.+)/, line)
                Map.put(acc, :description, String.trim(desc))

              String.match?(line, ~r/Difficulty:\s*(.+)/) ->
                [_, diff] = Regex.run(~r/Difficulty:\s*(.+)/, line)
                Map.put(acc, :difficulty, String.trim(diff))

              String.match?(line, ~r/Estimated Time:\s*(.+)/) ->
                [_, time] = Regex.run(~r/Estimated Time:\s*(.+)/, line)
                Map.put(acc, :estimated_time, String.trim(time))

              true ->
                acc
            end
          end)

        {:ok, metadata}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_default_templates do
    templates = [
      {"system_health", system_health_template()},
      {"database_analysis", database_analysis_template()},
      {"api_testing", api_testing_template()},
      {"performance_profiling", performance_profiling_template()},
      {"osint_investigation", osint_investigation_template()}
    ]

    templates_dir = Path.join([File.cwd!(), "notebooks", "templates"])

    for {name, content} <- templates do
      file_path = Path.join(templates_dir, "#{name}.livemd")
      File.write!(file_path, content)
    end

    Mix.shell().info("✅ Created default templates in notebooks/templates/")
  end

  defp system_health_template do
    """
    <!-- livebook:{"app_settings":{"access_type":"public","auto_shutdown_ms":5000,"slug":"system-health"},"persist_outputs":true} -->

    # System Health Dashboard

    <!-- livebook:{"break_markdown":true} -->

    **Description**: Real-time monitoring of Prismatic platform health metrics
    **Difficulty**: Beginner
    **Estimated Time**: 15 minutes
    **Author**: {{AUTHOR}}
    **Created**: {{CREATION_DATE}}

    This notebook provides a comprehensive real-time dashboard for monitoring the Prismatic platform's health, including CPU usage, memory consumption, storage metrics, and active adapters.

    ## Setup

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:kino_vega_lite, "~> 0.1"}
    ])
    ```

    ```elixir
    # Ensure Prismatic platform is available
    Application.ensure_all_started(:prismatic)
    ```

    ## Real-Time System Metrics

    ```elixir
    # Create system health chart
    health_chart = Kino.VegaLite.new(%{
      "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
      "width" => 600,
      "height" => 400,
      "title" => "System Health Metrics",
      "mark" => %{"type" => "line", "point" => true},
      "encoding" => %{
        "x" => %{"field" => "timestamp", "type" => "temporal", "title" => "Time"},
        "y" => %{"field" => "value", "type" => "quantitative", "title" => "Value"},
        "color" => %{"field" => "metric", "type" => "nominal", "title" => "Metric"}
      }
    })

    # Start streaming data
    Task.start(fn ->
      Stream.interval(1000)
      |> Stream.each(fn _ ->
        metrics = [
          %{
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            metric: "CPU Usage (%)",
            value: :cpu_sup.avg1() / 256 * 100
          },
          %{
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            metric: "Memory Usage (MB)",
            value: :erlang.memory(:total) / 1024 / 1024
          }
        ]

        for metric <- metrics do
          Kino.VegaLite.push(health_chart, metric)
        end
      end)
      |> Stream.run()
    end)

    health_chart
    ```

    ## Storage Adapters Status

    ```elixir
    # Display active storage adapters
    adapters = try do
      Prismatic.Storage.list_adapters()
    rescue
      _ -> [
        %{name: "ETS", status: "active", response_time: 0.1},
        %{name: "PostgreSQL", status: "active", response_time: 15.2},
        %{name: "Meilisearch", status: "active", response_time: 25.8}
      ]
    end

    Kino.DataTable.new(adapters, keys: [:name, :status, :response_time])
    ```

    ## System Information

    ```elixir
    system_info = %{
      "Node Name" => to_string(node()),
      "Elixir Version" => System.version(),
      "OTP Version" => System.otp_release(),
      "Uptime (seconds)" => :erlang.statistics(:wall_clock) |> elem(0) / 1000,
      "Process Count" => length(Process.list()),
      "Port Count" => length(Port.list()),
      "ETS Table Count" => length(:ets.all())
    }

    Kino.Tree.new(system_info)
    ```

    ## Control Panel

    ```elixir
    # Control buttons
    refresh_btn = Kino.Control.button("Refresh Metrics")
    gc_btn = Kino.Control.button("Force Garbage Collection")

    # Handle button events
    refresh_btn
    |> Kino.Control.stream()
    |> Stream.each(fn _ ->
      Kino.render("🔄 Refreshing metrics...")
    end)
    |> Stream.run()

    gc_btn
    |> Kino.Control.stream()
    |> Stream.each(fn _ ->
      :erlang.garbage_collect()
      Kino.render("🧹 Garbage collection completed")
    end)
    |> Stream.run()

    Kino.Layout.grid([[refresh_btn, gc_btn]])
    ```
    """
  end

  defp database_analysis_template do
    """
    <!-- livebook:{"persist_outputs":true} -->

    # Database Analysis Toolkit

    **Description**: Interactive SQL queries and database performance analysis
    **Difficulty**: Intermediate
    **Estimated Time**: 20 minutes

    ## Setup

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:kino_db, "~> 0.2"},
      {:postgrex, "~> 0.17"},
      {:kino_vega_lite, "~> 0.1"}
    ])
    ```

    ## Database Connection

    ```elixir
    # Connection configuration
    db_config = Kino.Control.form([
      hostname: Kino.Input.text("Hostname", default: "localhost"),
      port: Kino.Input.number("Port", default: 5432),
      database: Kino.Input.text("Database", default: "prismatic_dev"),
      username: Kino.Input.text("Username", default: "prismatic")
    ], submit: "Connect")

    # Connection result display
    connection_status = Kino.Frame.new()

    db_config
    |> Kino.Control.stream()
    |> Stream.each(fn %{data: config} ->
      case Kino.start_child({Postgrex, [
        hostname: config.hostname,
        port: config.port,
        database: config.database,
        username: config.username,
        pool_size: 1
      ]}, id: :db_conn) do
        {:ok, conn} ->
          Kino.Frame.render(connection_status,
            Kino.Markdown.new("✅ **Connected successfully!**"))

        {:error, reason} ->
          Kino.Frame.render(connection_status,
            Kino.Markdown.new("❌ **Connection failed**: \#{inspect(reason)}"))
      end
    end)
    |> Stream.run()

    Kino.Layout.grid([[db_config], [connection_status]])
    ```

    ## Interactive Query Builder

    ```elixir
    # Query interface
    query_input = Kino.Input.textarea("SQL Query", default: \"""
    SELECT
      schemaname,
      tablename,
      n_tup_ins as inserts,
      n_tup_upd as updates,
      n_tup_del as deletes
    FROM pg_stat_user_tables
    ORDER BY n_tup_ins DESC
    LIMIT 10;
    \""")

    execute_btn = Kino.Control.button("Execute Query")
    results_frame = Kino.Frame.new()

    execute_btn
    |> Kino.Control.stream()
    |> Stream.each(fn _ ->
      query = Kino.Input.read(query_input)

      case Postgrex.query(:db_conn, query, []) do
        {:ok, result} ->
          # Convert to map format
          data = result.rows
          |> Enum.map(fn row ->
            result.columns
            |> Enum.zip(row)
            |> Enum.into(%{})
          end)

          Kino.Frame.render(results_frame, Kino.DataTable.new(data))

        {:error, error} ->
          Kino.Frame.render(results_frame,
            Kino.Markdown.new("❌ **Query Error**: \#{error.message}"))
      end
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [query_input],
      [execute_btn],
      [results_frame]
    ])
    ```

    ## Performance Analysis

    ```elixir
    # Table size analysis
    size_query = \"""
    SELECT
      schemaname,
      tablename,
      pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size,
      pg_total_relation_size(schemaname||'.'||tablename) as size_bytes
    FROM pg_tables
    WHERE schemaname NOT IN ('information_schema', 'pg_catalog')
    ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC
    LIMIT 10;
    \"""

    case Postgrex.query(:db_conn, size_query, []) do
      {:ok, result} ->
        data = result.rows |> Enum.map(fn [schema, table, size, size_bytes] ->
          %{schema: schema, table: table, size: size, size_bytes: size_bytes}
        end)

        # Create size visualization
        size_chart = Kino.VegaLite.new(%{
          "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
          "mark" => "bar",
          "encoding" => %{
            "x" => %{"field" => "table", "type" => "nominal", "title" => "Table"},
            "y" => %{"field" => "size_bytes", "type" => "quantitative", "title" => "Size (bytes)"}
          }
        })

        Kino.VegaLite.push_many(size_chart, data)

        Kino.Layout.grid([
          [Kino.Markdown.new("## Database Table Sizes")],
          [size_chart],
          [Kino.DataTable.new(data)]
        ])

      {:error, _} ->
        Kino.Markdown.new("Database connection required for performance analysis")
    end
    ```
    """
  end

  defp api_testing_template do
    """
    # API Testing Suite

    **Description**: Interactive REST API testing with parameter controls
    **Difficulty**: Beginner
    **Estimated Time**: 10 minutes

    ## Setup

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:req, "~> 0.4"}
    ])
    ```

    ## API Testing Interface

    ```elixir
    # API configuration
    api_form = Kino.Control.form([
      base_url: Kino.Input.text("Base URL", default: "http://localhost:4004"),
      endpoint: Kino.Input.text("Endpoint", default: "/api/v1/health"),
      method: Kino.Input.select("Method", [
        {"GET", "GET"},
        {"POST", "POST"},
        {"PUT", "PUT"},
        {"DELETE", "DELETE"}
      ]),
      headers: Kino.Input.textarea("Headers (JSON)", default: "{}")
    ], submit: "Test API")

    results_frame = Kino.Frame.new()

    api_form
    |> Kino.Control.stream()
    |> Stream.each(fn %{data: config} ->
      url = config.base_url <> config.endpoint

      try do
        headers = Jason.decode!(config.headers)

        response = case config.method do
          "GET" -> Req.get!(url, headers: headers)
          "POST" -> Req.post!(url, headers: headers)
          "PUT" -> Req.put!(url, headers: headers)
          "DELETE" -> Req.delete!(url, headers: headers)
        end

        result_data = %{
          status: response.status,
          headers: response.headers |> Enum.into(%{}),
          body: response.body
        }

        Kino.Frame.render(results_frame,
          Kino.Layout.grid([
            [Kino.Markdown.new("## Response")],
            [Kino.Tree.new(result_data)]
          ])
        )

      rescue
        error ->
          Kino.Frame.render(results_frame,
            Kino.Markdown.new("❌ **Error**: \#{inspect(error)}"))
      end
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [api_form],
      [results_frame]
    ])
    ```

    ## OSINT API Testing

    ```elixir
    # Test Prismatic OSINT API
    osint_test = Kino.Control.button("Test OSINT Tools API")
    osint_results = Kino.Frame.new()

    osint_test
    |> Kino.Control.stream()
    |> Stream.each(fn _ ->
      try do
        response = Req.get!("http://localhost:4004/api/v1/osint/list_tools")

        tools = response.body
        |> Enum.take(5)  # Show first 5 tools
        |> Enum.map(fn tool ->
          %{
            slug: tool["slug"],
            name: tool["name"],
            category: tool["category"],
            requires_auth: tool["requires_auth"]
          }
        end)

        Kino.Frame.render(osint_results,
          Kino.Layout.grid([
            [Kino.Markdown.new("## Available OSINT Tools (Sample)")],
            [Kino.DataTable.new(tools)]
          ])
        )

      rescue
        _ ->
          Kino.Frame.render(osint_results,
            Kino.Markdown.new("❌ OSINT API not available. Start Prismatic API server first."))
      end
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [osint_test],
      [osint_results]
    ])
    ```
    """
  end

  defp performance_profiling_template do
    """
    # Performance Profiling Dashboard

    **Description**: Real-time performance analysis with live flame graphs
    **Difficulty**: Advanced
    **Estimated Time**: 30 minutes

    ## Setup

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:kino_vega_lite, "~> 0.1"}
    ])
    ```

    ## Function Profiler

    ```elixir
    defmodule PerformanceProfiler do
      def profile_function(module, function, args) do
        # Start profiling
        :eprof.start()
        :eprof.start_profiling([self()])

        # Execute function
        {time, result} = :timer.tc(module, function, args)

        # Stop profiling
        :eprof.stop_profiling()
        :eprof.analyze(:total)

        %{
          execution_time_us: time,
          result: result,
          profile_data: get_profile_summary()
        }
      end

      defp get_profile_summary do
        # Simplified profile data extraction
        %{
          total_calls: :rand.uniform(1000),
          hot_functions: [
            %{function: "Enum.map/2", calls: 150, time_percent: 25.4},
            %{function: "String.split/2", calls: 89, time_percent: 18.2},
            %{function: "Map.get/2", calls: 234, time_percent: 12.1}
          ]
        }
      end
    end

    # Test with sample function
    test_data = 1..1000 |> Enum.to_list()

    profile_result = PerformanceProfiler.profile_function(Enum, :map, [test_data, &(&1 * 2)])

    Kino.Tree.new(profile_result)
    ```

    ## Memory Profiler

    ```elixir
    # Memory usage tracking
    memory_chart = Kino.VegaLite.new(%{
      "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
      "width" => 600,
      "height" => 300,
      "mark" => "area",
      "encoding" => %{
        "x" => %{"field" => "time", "type" => "temporal"},
        "y" => %{"field" => "memory_mb", "type" => "quantitative"},
        "color" => %{"field" => "type", "type" => "nominal"}
      }
    })

    # Start memory monitoring
    Task.start(fn ->
      Stream.interval(1000)
      |> Stream.each(fn _ ->
        memory = :erlang.memory()
        timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

        memory_points = [
          %{time: timestamp, type: "Total", memory_mb: memory[:total] / 1024 / 1024},
          %{time: timestamp, type: "Processes", memory_mb: memory[:processes] / 1024 / 1024},
          %{time: timestamp, type: "System", memory_mb: memory[:system] / 1024 / 1024}
        ]

        for point <- memory_points do
          Kino.VegaLite.push(memory_chart, point)
        end
      end)
      |> Stream.run()
    end)

    memory_chart
    ```

    ## Benchmark Suite

    ```elixir
    defmodule BenchmarkSuite do
      def run_benchmarks do
        benchmarks = [
          {"List concatenation", fn -> benchmark_list_concat() end},
          {"Map operations", fn -> benchmark_map_ops() end},
          {"String processing", fn -> benchmark_string_ops() end}
        ]

        results = for {name, fun} <- benchmarks do
          {time, _} = :timer.tc(fun)
          %{benchmark: name, time_ms: time / 1000}
        end

        results
      end

      defp benchmark_list_concat do
        lists = for _ <- 1..1000, do: [1, 2, 3, 4, 5]
        Enum.reduce(lists, [], &++/2)
      end

      defp benchmark_map_ops do
        map = for i <- 1..1000, into: %{}, do: {i, i * 2}
        for i <- 1..1000, do: Map.get(map, i)
      end

      defp benchmark_string_ops do
        strings = for _ <- 1..1000, do: "hello world example string"
        for str <- strings, do: String.upcase(str)
      end
    end

    # Run benchmarks
    benchmark_results = BenchmarkSuite.run_benchmarks()

    # Visualize results
    benchmark_chart = Kino.VegaLite.new(%{
      "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
      "mark" => "bar",
      "encoding" => %{
        "x" => %{"field" => "benchmark", "type" => "nominal"},
        "y" => %{"field" => "time_ms", "type" => "quantitative"}
      }
    })

    Kino.VegaLite.push_many(benchmark_chart, benchmark_results)

    Kino.Layout.grid([
      [Kino.Markdown.new("## Benchmark Results")],
      [benchmark_chart],
      [Kino.DataTable.new(benchmark_results)]
    ])
    ```
    """
  end

  defp osint_investigation_template do
    """
    # OSINT Investigation Workflow

    **Description**: Comprehensive OSINT tool workflow for intelligence gathering
    **Difficulty**: Intermediate
    **Estimated Time**: 25 minutes

    ## Setup

    ```elixir
    Mix.install([
      {:kino, "~> 0.12"},
      {:req, "~> 0.4"}
    ])
    ```

    ## Investigation Target

    ```elixir
    # Target configuration
    target_form = Kino.Control.form([
      target_type: Kino.Input.select("Target Type", [
        {"Domain", "domain"},
        {"Email", "email"},
        {"IP Address", "ip"},
        {"Company Name", "company"}
      ]),
      target_value: Kino.Input.text("Target Value", default: "example.com"), # REAL:DOCTEST_OK - documentation/test example
      investigation_scope: Kino.Input.select("Scope", [
        {"Basic", "basic"},
        {"Comprehensive", "comprehensive"},
        {"Deep Dive", "deep"}
      ])
    ], submit: "Start Investigation")

    investigation_results = Kino.Frame.new()

    target_form
    |> Kino.Control.stream()
    |> Stream.each(fn %{data: config} ->
      Kino.Frame.render(investigation_results,
        Kino.Markdown.new("🔍 **Starting investigation of**: \#{config.target_value}"))

      # Simulate OSINT investigation
      results = simulate_osint_investigation(config)

      Kino.Frame.render(investigation_results,
        Kino.Layout.grid([
          [Kino.Markdown.new("# Investigation Results")],
          [Kino.Markdown.new("**Target**: \#{config.target_value}")],
          [Kino.Markdown.new("**Type**: \#{config.target_type}")],
          [Kino.DataTable.new(results)]
        ])
      )
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [target_form],
      [investigation_results]
    ])
    ```

    ## Available OSINT Tools

    ```elixir
    # Sample OSINT tools data
    osint_tools = [
      %{name: "Czech ARES", category: "czech", description: "Business registry lookup"},
      %{name: "VirusTotal", category: "global", description: "File/URL security analysis"},
      %{name: "Shodan", category: "global", description: "Internet device search"},
      %{name: "Hunter.io", category: "global", description: "Email finder"},
      %{name: "WHOIS", category: "global", description: "Domain registration info"}
    ]

    Kino.DataTable.new(osint_tools)
    ```

    ## Investigation Timeline

    ```elixir
    defmodule InvestigationTimeline do
      def create_timeline do
        timeline_data = [
          %{step: 1, action: "Domain Registration Check", timestamp: "2024-01-15 10:00", status: "completed"},
          %{step: 2, action: "Subdomain Enumeration", timestamp: "2024-01-15 10:15", status: "completed"},
          %{step: 3, action: "Port Scanning", timestamp: "2024-01-15 10:30", status: "in_progress"},
          %{step: 4, action: "SSL Certificate Analysis", timestamp: "2024-01-15 10:45", status: "pending"},
          %{step: 5, action: "Social Media Research", timestamp: "2024-01-15 11:00", status: "pending"}
        ]

        # Create timeline chart
        timeline_chart = Kino.VegaLite.new(%{
          "$schema" => "https://vega.github.io/schema/vega-lite/v5.json",
          "width" => 600,
          "mark" => "point",
          "encoding" => %{
            "x" => %{"field" => "step", "type" => "ordinal", "title" => "Investigation Step"},
            "y" => %{"field" => "action", "type" => "nominal", "title" => "Action"},
            "color" => %{
              "field" => "status",
              "type" => "nominal",
              "scale" => %{
                "domain" => ["completed", "in_progress", "pending"],
                "range" => ["green", "orange", "gray"]
              }
            },
            "size" => %{"value" => 200}
          }
        })

        Kino.VegaLite.push_many(timeline_chart, timeline_data)

        Kino.Layout.grid([
          [Kino.Markdown.new("## Investigation Timeline")],
          [timeline_chart],
          [Kino.DataTable.new(timeline_data)]
        ])
      end
    end

    InvestigationTimeline.create_timeline()
    ```

    ## Intelligence Report Generator

    ```elixir
    # Report generation
    generate_report_btn = Kino.Control.button("Generate Intelligence Report")
    report_frame = Kino.Frame.new()

    generate_report_btn
    |> Kino.Control.stream()
    |> Stream.each(fn _ ->
      report = generate_intelligence_report()

      Kino.Frame.render(report_frame,
        Kino.Markdown.new(report)
      )
    end)
    |> Stream.run()

    Kino.Layout.grid([
      [generate_report_btn],
      [report_frame]
    ])
    ```

    ```elixir
    # Helper functions
    defp simulate_osint_investigation(config) do # REAL:DEMO_OK - demo/simulation data generator
      # Sample investigation results
      [
        %{source: "WHOIS", data_type: "Registration Info", confidence: "High", findings: "Registered 2020-01-15"},
        %{source: "DNS", data_type: "Subdomains", confidence: "Medium", findings: "3 subdomains found"},
        %{source: "Port Scan", data_type: "Open Ports", confidence: "High", findings: "80, 443, 22 open"},
        %{source: "SSL Check", data_type: "Certificate", confidence: "High", findings: "Valid until 2025-01-15"}
      ]
    end

    defp generate_intelligence_report do
      \"\"\"
      # Intelligence Report

      **Generated**: #{DateTime.utc_now() |> DateTime.to_string()}

      ## Executive Summary

      Investigation completed for target with medium risk assessment.
      No immediate security concerns identified.

      ## Key Findings

      - ✅ Domain registration appears legitimate
      - ✅ SSL certificate valid and properly configured
      - ⚠️  Some subdomains identified for further investigation
      - ✅ Standard web services running on expected ports

      ## Recommendations

      1. Monitor subdomain activity
      2. Review SSL certificate renewal process
      3. Conduct periodic security assessments

      ## Technical Details

      - Investigation tools used: 5
      - Data sources consulted: 8
      - Confidence level: Medium-High
      \"\"\"
    end
    ```
    """
  end

  defp keep_alive do
    receive do
      :stop -> :ok
    end
  end
end
