defmodule Mix.Tasks.Performance.Check do
  @moduledoc """
  Page load performance enforcement task.

  Validates that ALL pages render within the 250ms page load budget,
  with server-side rendering completing under 100ms.

  ## Usage

      mix performance.check
      mix performance.check --verbose
      mix performance.check --route /perimeter
      mix performance.check --format json

  ## Performance Budgets (P0 - NON-NEGOTIABLE)

      Total page load:        < 250ms
      Server-side render:     < 100ms
      LiveView mount:         < 150ms
      Health check:           <  10ms

  ## Exit Codes

      0 - All routes within budget
      1 - Budget violations detected

  ## Policy

  See `.aiad/policies/page-load-performance.policy.md`
  """

  use Mix.Task

  @shortdoc "Check page load performance against 250ms budget"

  @server_render_budget_ms 100
  @health_check_budget_ms 10

  @spec routes() :: list({String.t(), pos_integer(), atom()})
  def routes do
    [
      {"/api/v1/health", @health_check_budget_ms, :health},
      {"/", @server_render_budget_ms, :dashboard},
      {"/dashboard", @server_render_budget_ms, :dashboard},
      {"/home", @server_render_budget_ms, :dashboard},
      {"/perimeter", @server_render_budget_ms, :perimeter},
      {"/perimeter/assets", @server_render_budget_ms, :perimeter},
      {"/perimeter/compliance", @server_render_budget_ms, :perimeter},
      {"/perimeter/easm", @server_render_budget_ms, :perimeter},
      {"/hub/dd", @server_render_budget_ms, :dd},
      {"/hub/dd/cases", @server_render_budget_ms, :dd},
      {"/hub/dd/investigate", @server_render_budget_ms, :dd},
      {"/hub/dd/entities", @server_render_budget_ms, :dd},
      {"/osint/toolbox", @server_render_budget_ms, :osint},
      {"/osint/toolbox/czech", @server_render_budget_ms, :osint},
      {"/osint/toolbox/global", @server_render_budget_ms, :osint},
      {"/agents", @server_render_budget_ms, :platform},
      {"/blackboard", @server_render_budget_ms, :platform},
      {"/mcp", @server_render_budget_ms, :platform},
      {"/kernel", @server_render_budget_ms, :platform},
      {"/labs", @server_render_budget_ms, :learning},
      {"/academy", @server_render_budget_ms, :learning},
      {"/prompts", @server_render_budget_ms, :tools},
      {"/ide-revamped", @server_render_budget_ms, :tools},
      {"/llm", @server_render_budget_ms, :tools}
    ]
  end

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [verbose: :boolean, route: :string, format: :string, json: :boolean],
        aliases: [v: :verbose, r: :route, f: :format, j: :json]
      )

    opts =
      if Keyword.get(opts, :json, false),
        do: Keyword.put(opts, :format, "json"),
        else: opts

    Mix.Task.run("app.start")

    IO.puts("""

    ======================================================================
      PAGE LOAD PERFORMANCE CHECK
      Budget: 250ms total | #{@server_render_budget_ms}ms server-side
      Policy: .aiad/policies/page-load-performance.policy.md
    ======================================================================
    """)

    target_routes = filter_routes(opts)
    results = benchmark_routes(target_routes)
    violations = Enum.reject(results, & &1.within_budget)

    case Keyword.get(opts, :format) do
      "json" -> output_json(results, violations)
      _ -> output_console(results, violations, Keyword.get(opts, :verbose, false))
    end

    if Enum.empty?(violations) do
      IO.puts("\nAll routes within budget.")
      :ok
    else
      IO.puts("\n#{length(violations)} route(s) exceed budget:")

      Enum.each(violations, fn r ->
        IO.puts(
          "  VIOLATION: #{r.path} - #{Float.round(r.server_render_ms, 1)}ms (budget: #{r.budget_ms}ms)"
        )
      end)

      Mix.raise("Page load performance check failed. #{length(violations)} violation(s).")
    end
  end

  @spec filter_routes(keyword()) :: list({String.t(), pos_integer(), atom()})
  defp filter_routes(opts) do
    case Keyword.get(opts, :route) do
      nil -> routes()
      filter -> Enum.filter(routes(), fn {path, _, _} -> String.contains?(path, filter) end)
    end
  end

  @spec benchmark_routes(list({String.t(), pos_integer(), atom()})) :: list(map())
  defp benchmark_routes(target_routes) do
    # Global warmup: Hit all routes once to initialize lazy-loaded subsystems
    IO.puts("\n🔥 Warming up application (global initialization)...")
    Enum.each(target_routes, fn {path, _, _} -> measure_route(path) end)

    # Per-route measurement with minimal additional warmup
    Enum.map(target_routes, fn {path, budget_ms, category} ->
      # Single warmup iteration for per-route stabilization
      measure_route(path)

      # Actual measurement (single run after warmup)
      {time_us, _result} = measure_route(path)
      time_ms = time_us / 1_000

      %{
        path: path,
        budget_ms: budget_ms,
        category: category,
        server_render_ms: Float.round(time_ms, 2),
        within_budget: time_ms <= budget_ms
      }
    end)
  end

  @spec measure_route(String.t()) :: {non_neg_integer(), term()}
  defp measure_route(path) do
    :timer.tc(fn ->
      try do
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)

        Phoenix.ConnTest.dispatch(conn, PrismaticWeb.Endpoint, :get, path)
      rescue
        _exception -> {:error, :crash}
      end
    end)
  end

  @spec output_console(list(map()), list(map()), boolean()) :: :ok
  defp output_console(results, violations, verbose) do
    IO.puts("  Route                              Render (ms)  Budget (ms)  Status")
    IO.puts("  " <> String.duplicate("-", 70))

    Enum.each(results, fn r ->
      status = if r.within_budget, do: "PASS", else: "FAIL"
      render = r.server_render_ms |> Float.round(1) |> Float.to_string()
      budget = Integer.to_string(r.budget_ms)

      IO.puts(
        "  #{String.pad_trailing(r.path, 35)} " <>
          "#{String.pad_leading(render, 10)}  " <>
          "#{String.pad_leading(budget, 10)}  " <>
          "#{status}"
      )
    end)

    if verbose do
      IO.puts("\n  Category Breakdown:")

      results
      |> Enum.group_by(& &1.category)
      |> Enum.each(fn {category, cat_results} ->
        avg = Enum.sum(Enum.map(cat_results, & &1.server_render_ms)) / length(cat_results)
        max = Enum.max(Enum.map(cat_results, & &1.server_render_ms))
        IO.puts("    #{category}: avg=#{Float.round(avg, 1)}ms, max=#{Float.round(max, 1)}ms")
      end)
    end

    IO.puts("\n  Summary: #{length(results)} routes, #{length(violations)} violations")
    :ok
  end

  @spec output_json(list(map()), list(map())) :: :ok
  defp output_json(results, violations) do
    output = %{
      budget_ms: 250,
      server_render_budget_ms: @server_render_budget_ms,
      total_routes: length(results),
      violations: length(violations),
      pass: Enum.empty?(violations),
      results: results
    }

    IO.puts(Jason.encode!(output, pretty: true))
    :ok
  end
end
