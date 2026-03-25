defmodule Mix.Tasks.ValidateRoutes do
  @shortdoc "Validates navigation routes against router definitions"

  @moduledoc """
  Validates that all navigation routes exist in router.ex

  This task extracts routes from the navigation component and validates
  them against the router definitions to ensure consistency.

  ## Usage

      mix validate.routes
      mix validate.routes --verbose
      mix validate.routes --format json

  ## Options

    * `--verbose` - Show detailed validation output
    * `--format` - Output format (text, json, or ci). Default: text
    * `--fail-on-missing` - Exit with error code if any routes are missing

  ## CI/CD Integration

      # Add to your CI pipeline
      mix validate.routes --format ci --fail-on-missing

  ## Examples

      # Basic validation
      mix validate.routes

      # Verbose output with all route details
      mix validate.routes --verbose

      # JSON output for tooling integration
      mix validate.routes --format json

      # CI mode (fails if routes are invalid)
      mix validate.routes --format ci --fail-on-missing

  """

  use Mix.Task

  @navigation_file "apps/prismatic_web/lib/prismatic_web/components/navigation.ex"
  @router_file "apps/prismatic_web/lib/prismatic_web/router.ex"

  defmodule RouteInfo do
    @moduledoc false
    defstruct [:path, :label, :description, :category, :status, :line_number]
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [verbose: :boolean, format: :string, fail_on_missing: :boolean],
        aliases: [v: :verbose, f: :format]
      )

    format = Keyword.get(opts, :format, "text")
    verbose = Keyword.get(opts, :verbose, false)
    fail_on_missing = Keyword.get(opts, :fail_on_missing, false)

    # Extract routes
    nav_routes = extract_navigation_routes()
    router_routes = extract_router_routes()

    # Validate
    {valid, invalid, commented} = validate_routes(nav_routes, router_routes)

    # Output results based on format
    case format do
      "json" -> output_json(valid, invalid, commented)
      "ci" -> output_ci(valid, invalid, commented)
      _ -> output_text(valid, invalid, commented, verbose)
    end

    # Exit with error if requested and there are issues
    if fail_on_missing and (invalid != [] or commented != []) do
      Mix.shell().error("\n❌ Route validation failed")
      exit({:shutdown, 1})
    end
  end

  # Extract routes from navigation.ex
  defp extract_navigation_routes do
    case File.read(@navigation_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        # Extract all href: "..." patterns
        ~r/href:\s*"([^"]+)"/
        |> Regex.scan(content)
        |> Enum.map(fn [_, path] ->
          line_num = find_line_number(lines, path)
          context = extract_context(lines, line_num)

          %RouteInfo{
            path: path,
            label: extract_label(context),
            description: extract_description(context),
            category: categorize_route(path),
            status: if(String.contains?(context, "#"), do: :commented, else: :active),
            line_number: line_num
          }
        end)
        |> Enum.uniq_by(& &1.path)
        |> Enum.sort_by(& &1.path)

      {:error, reason} ->
        Mix.shell().error("Failed to read navigation file: #{inspect(reason)}")
        []
    end
  end

  # Extract routes from router.ex
  defp extract_router_routes do
    case File.read(@router_file) do
      {:ok, content} ->
        # Extract live and get routes
        live_routes =
          ~r/live\s+"([^"]+)"/
          |> Regex.scan(content)
          |> Enum.map(fn [_, path] -> {path, :live} end)

        get_routes =
          ~r/get\s+"([^"]+)"/
          |> Regex.scan(content)
          |> Enum.map(fn [_, path] -> {path, :get} end)

        (live_routes ++ get_routes)
        |> Enum.uniq_by(fn {path, _} -> path end)
        |> Enum.sort()

      {:error, reason} ->
        Mix.shell().error("Failed to read router file: #{inspect(reason)}")
        []
    end
  end

  # Validate routes
  defp validate_routes(nav_routes, router_routes) do
    router_paths = Enum.map(router_routes, fn {path, _} -> path end)

    # Split into valid, invalid, and commented
    {commented, active} = Enum.split_with(nav_routes, &(&1.status == :commented))

    {valid, invalid} =
      Enum.split_with(active, fn route ->
        Enum.any?(router_paths, &routes_match?(route.path, &1))
      end)

    {valid, invalid, commented}
  end

  # Check if routes match (handling parameters)
  defp routes_match?(nav_path, router_path) do
    nav_normalized = String.replace(nav_path, ~r/:\w+/, ":param")
    router_normalized = String.replace(router_path, ~r/:\w+/, ":param")
    nav_normalized == router_normalized or nav_path == router_path
  end

  # Helper functions
  defp find_line_number(lines, path) do
    lines
    |> Enum.with_index(1)
    |> Enum.find_value(fn {line, num} ->
      if String.contains?(line, ~s("#{path}")), do: num
    end) || 0
  end

  defp extract_context(lines, line_num) do
    start_line = max(0, line_num - 5)
    end_line = min(length(lines) - 1, line_num + 2)

    lines
    |> Enum.slice(start_line..end_line)
    |> Enum.join("\n")
  end

  defp extract_label(context) do
    case Regex.run(~r/label:\s*"([^"]+)"/, context) do
      [_, label] -> label
      _ -> ""
    end
  end

  defp extract_description(context) do
    case Regex.run(~r/description:\s*"([^"]+)"/, context) do
      [_, desc] -> desc
      _ -> ""
    end
  end

  defp categorize_route(path) do
    cond do
      String.starts_with?(path, "/dashboard") -> "dashboard"
      String.starts_with?(path, "/llm") -> "llm"
      String.starts_with?(path, "/adapters") -> "storage"
      String.starts_with?(path, "/osint") -> "osint"
      String.starts_with?(path, "/enterprise") -> "enterprise"
      String.starts_with?(path, "/legal") -> "legal"
      String.starts_with?(path, "/hub/agents") or String.starts_with?(path, "/agents") -> "agents"
      String.starts_with?(path, "/analytics") or String.starts_with?(path, "/system") -> "operations"
      String.starts_with?(path, "/settings") -> "settings"
      true -> "other"
    end
  end

  # Output formatters
  defp output_text(valid, invalid, commented, verbose) do
    Mix.shell().info("\n╔══════════════════════════════════════════════════════════╗")
    Mix.shell().info("║         ROUTE VALIDATION REPORT                          ║")
    Mix.shell().info("╚══════════════════════════════════════════════════════════╝\n")

    Mix.shell().info("📊 Summary:")
    Mix.shell().info("  Total Routes:     #{length(valid) + length(invalid) + length(commented)}")
    Mix.shell().info("  ✅ Valid:         #{length(valid)}")
    Mix.shell().info("  ❌ Invalid:       #{length(invalid)}")
    Mix.shell().info("  ⚠️  Commented:    #{length(commented)}")

    if invalid != [] do
      Mix.shell().info("\n❌ Invalid Routes (not found in router):")

      Enum.each(invalid, fn route ->
        Mix.shell().error("  #{route.path}")

        if verbose and route.label != "" do
          Mix.shell().error("    Label: #{route.label}")
        end

        if verbose and route.line_number > 0 do
          Mix.shell().error("    Line: #{route.line_number}")
        end
      end)
    end

    if commented != [] do
      Mix.shell().info("\n⚠️  Commented Routes (disabled):")

      Enum.each(commented, fn route ->
        Mix.shell().info("  #{route.path}")

        if verbose and route.label != "" do
          Mix.shell().info("    Label: #{route.label}")
        end
      end)
    end

    if verbose and valid != [] do
      Mix.shell().info("\n✅ Valid Routes by Category:")

      valid
      |> Enum.group_by(& &1.category)
      |> Enum.sort()
      |> Enum.each(fn {category, routes} ->
        Mix.shell().info("\n  #{String.upcase(category)} (#{length(routes)} routes):")

        Enum.each(routes, fn route ->
          Mix.shell().info("    ✓ #{route.path}")

          if route.label != "" do
            Mix.shell().info("      #{route.label}")
          end
        end)
      end)
    end

    if Enum.empty?(invalid) and Enum.empty?(commented) do
      Mix.shell().info("\n✅ All routes are valid!")
    end
  end

  defp output_json(valid, invalid, commented) do
    data = %{
      summary: %{
        total: length(valid) + length(invalid) + length(commented),
        valid: length(valid),
        invalid: length(invalid),
        commented: length(commented)
      },
      valid_routes: Enum.map(valid, &route_to_map/1),
      invalid_routes: Enum.map(invalid, &route_to_map/1),
      commented_routes: Enum.map(commented, &route_to_map/1)
    }

    Mix.shell().info(Jason.encode!(data, pretty: true))
  end

  defp output_ci(valid, invalid, commented) do
    total = length(valid) + length(invalid) + length(commented)

    if Enum.empty?(invalid) and Enum.empty?(commented) do
      Mix.shell().info("✅ PASS: All #{total} routes are valid")
      :ok
    else
      Mix.shell().error("❌ FAIL: Route validation failed")
      Mix.shell().error("  Valid: #{length(valid)}/#{total}")
      Mix.shell().error("  Invalid: #{length(invalid)}")
      Mix.shell().error("  Commented: #{length(commented)}")

      if invalid != [] do
        Mix.shell().error("\nInvalid routes:")

        Enum.each(invalid, fn route ->
          Mix.shell().error("  - #{route.path}")
        end)
      end

      :error
    end
  end

  defp route_to_map(route) do
    %{
      path: route.path,
      label: route.label,
      description: route.description,
      category: route.category,
      status: route.status,
      line_number: route.line_number
    }
  end
end
