defmodule Credo.Check.Warning.HardcodedLocalhost do
  @moduledoc """
  Detects hardcoded localhost URLs which break in production environments.

  ## Rationale

  Based on NMND (No Mercy, No Doubts) doctrine enforcement, hardcoded localhost
  URLs prevent applications from working in production, staging, and distributed
  environments. They indicate configuration that should be externalized and
  environment-specific.

  ## Historical Context

  - NMND optimized scanner: Line warnings on hardcoded localhost patterns
  - Production failures: Services unable to connect to hardcoded localhost URLs
  - Deployment issues: Applications broken when moved between environments
  - Development coupling: Code tied to specific development machine setup

  ## Safe Alternatives

  - Use environment variables or application configuration
  - Use relative URLs for same-host services
  - Use service discovery mechanisms
  - Use configuration patterns that support multiple environments
  - Use Docker networking or service names in containerized environments

  ## Example

      # Bad
      defmodule MyApp.ApiClient do
        def base_url, do: "http://localhost:8080"  # ❌ Hardcoded localhost

        def fetch_data() do
          HTTPoison.get(base_url() <> "/api/data")  # ❌ Won't work in production
        end

        def webhook_url do
          "http://localhost:4000/webhooks/stripe"  # ❌ Development-only URL
        end
      end

      # Good - Environment-based configuration
      defmodule MyApp.ApiClient do
        def base_url, do: Application.compile_env!(:my_app, :api_base_url)  # ✅ Configurable

        def fetch_data() do
          HTTPoison.get(base_url() <> "/api/data")  # ✅ Works in all environments
        end

        def webhook_url do
          Application.get_env(:my_app, :webhook_base_url) <> "/webhooks/stripe"  # ✅ Configurable
        end
      end

      # Good - Runtime configuration
      defmodule MyApp.ApiClient do
        def fetch_data() do
          base_url = Application.get_env(:my_app, :api_base_url, "https://api.example.com")
          HTTPoison.get("\#{base_url}/api/data")  # ✅ Runtime configuration
        end
      end

      # Good - Relative URLs for same-host services
      def webhook_url do
        "/webhooks/stripe"  # ✅ Relative URL works everywhere
      end

      # Good - Service discovery
      def fetch_data() do
        base_url = ServiceDiscovery.get_service_url(:api_service)
        HTTPoison.get(base_url <> "/api/data")  # ✅ Dynamic service location
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_config_files: true,
    exclude_dev_files: true
  ]

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  alias Credo.Check.Params
  alias Credo.IssueMeta

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_config_files = Params.get(params, :exclude_config_files, @default_params)
    exclude_dev_files = Params.get(params, :exclude_dev_files, @default_params)

    if should_check?(source_file.filename, exclude_test_files, exclude_config_files, exclude_dev_files) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files, exclude_config_files, exclude_dev_files) do
    # Skip test files if configured
    is_test_file = String.ends_with?(filename, "_test.exs") or
                   String.contains?(filename, "/test/")

    # Skip config files that may have environment-specific localhost settings
    is_config_file = String.contains?(filename, "/config/") or
                     String.ends_with?(filename, ".exs") and String.contains?(filename, "config")

    # Skip development-specific files
    is_dev_file = String.contains?(filename, "/dev/") or
                  String.contains?(filename, "dev.ex") or
                  String.contains?(filename, "development")

    cond do
      exclude_test_files and is_test_file -> false
      exclude_config_files and is_config_file -> false
      exclude_dev_files and is_dev_file -> false
      true -> true
    end
  end

  # Match string literals containing http://localhost
  defp traverse({:__block__, _, args} = ast, issues, issue_meta) do
    new_issues = Enum.reduce(args, [], fn arg, acc ->
      case check_for_localhost(arg, issue_meta) do
        nil -> acc
        issue -> [issue | acc]
      end
    end)
    {ast, new_issues ++ issues}
  end

  # Match binary/string literals
  defp traverse({:<<>>, meta, segments} = ast, issues, issue_meta) do
    # Check if any segment contains localhost
    case check_binary_segments(segments) do
      true ->
        line_no = extract_line_number(meta)
        issue = issue_for(issue_meta, line_no, "hardcoded localhost URL")
        {ast, [issue | issues]}
      false ->
        {ast, issues}
    end
  end

  # Match simple string literals
  defp traverse({string, meta} = ast, issues, issue_meta) when is_binary(string) do
    case String.contains?(string, "localhost") and
         (String.contains?(string, "http://localhost") or String.contains?(string, "https://localhost")) do
      true ->
        line_no = extract_line_number(meta)
        issue = issue_for(issue_meta, line_no, "hardcoded localhost URL")
        {ast, [issue | issues]}
      false ->
        {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp check_for_localhost(ast, issue_meta) do
    case ast do
      {string, meta} when is_binary(string) ->
        case String.contains?(string, "localhost") and
             (String.contains?(string, "http://localhost") or String.contains?(string, "https://localhost")) do
          true ->
            line_no = extract_line_number(meta)
            issue_for(issue_meta, line_no, "hardcoded localhost URL")
          false ->
            nil
        end
      _ ->
        nil
    end
  end

  defp check_binary_segments(segments) do
    Enum.any?(segments, fn
      {string, _} when is_binary(string) ->
        String.contains?(string, "localhost") and
        (String.contains?(string, "http://localhost") or String.contains?(string, "https://localhost"))
      _ ->
        false
    end)
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line)
      _ -> 1
    end
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message: "#{trigger} found. Use environment variables or application configuration instead.",
      trigger: trigger,
      line_no: line_no,
      severity: :high
    )
  end
end