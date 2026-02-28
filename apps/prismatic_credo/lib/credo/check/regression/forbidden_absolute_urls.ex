defmodule Credo.Check.Regression.ForbiddenAbsoluteUrls do
  @moduledoc """
  Detects hardcoded absolute URLs that violate the NO ABSOLUTE URLS doctrine.

  ## Doctrine

  The ABSOLUTE URL ELIMINATION DOCTRINE requires:
  - Internal links MUST be relative for portability and performance
  - Only meta tags, email links, and external references may use absolute URLs
  - Development URLs MUST be configurable via environment variables

  ## Rationale

  Hardcoded absolute URLs create:
  - Environment coupling (dev/staging/prod)
  - Performance overhead (DNS resolution)
  - Portability issues (localhost dependencies)
  - Deployment complexity

  ## Violations Detected

  - `http://localhost:4000` - Hardcoded development URLs
  - `https://prismatic-reality.com` - Hardcoded production URLs (in non-config)
  - Template internal absolute URLs (except meta tags)

  ## Safe Alternatives

  - Internal navigation: Use relative URLs (`href="/path"`)
  - API calls: Use relative URLs (`fetch("/api/endpoint")`)
  - Configuration: Use environment variables (`System.get_env("BASE_URL")`)
  - Templates: Use relative paths except for meta tags

  ## Examples

      # Bad - hardcoded absolute URLs
      @api_base "http://localhost:4000"
      redirect(conn, external: "https://prismatic-reality.com/login")

      # Good - configurable URLs
      @api_base System.get_env("API_BASE_URL", "http://localhost:4000")
      redirect(conn, to: "/login")  # Relative URL

      # Good - external URLs are allowed
      link = "https://github.com/korczis/prismatic-platform"

  Authority: ARCHER SUPREME - COSMIC CLEARANCE
  Policy: .aiad/policies/absolute-url-elimination-doctrine.policy.md
  """

  @explanation [check: @moduledoc]

  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/"]
  ]

  use Credo.Check,
    base_priority: :high,
    category: :warning,
    tags: [:regression, :prismatic, :doctrine, :urls]

  alias Credo.Check.Params

  @hardcoded_localhost_patterns [
    ~r/http:\/\/localhost:\d+/,
    ~r/https:\/\/localhost:\d+/,
    ~r/http:\/\/127\.0\.0\.1:\d+/,
    ~r/https:\/\/127\.0\.0\.1:\d+/
  ]

  @hardcoded_production_patterns [
    ~r/https?:\/\/prismatic-reality\.com/,
    ~r/https?:\/\/prismatic-prod\.fly\.dev/,
    ~r/https?:\/\/prismatic-staging\.fly\.dev/
  ]

  @allowed_contexts [
    "og:",
    "twitter:",
    "canonical",
    "github.com",
    "gitlab.com",
    "linkedin.com",
    "email",
    "mail",
    "hexdocs.pm",
    "hex.pm"
  ]

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      source_file
      |> SourceFile.source()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_no} ->
        check_line(line, line_no, issue_meta)
      end)
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    not Enum.any?(exclude_paths, &String.contains?(filename, &1)) and
      not String.contains?(filename, "prismatic_credo/")
  end

  defp check_line(line, line_no, issue_meta) do
    trimmed = String.trim(line)

    cond do
      String.starts_with?(trimmed, "#") ->
        []

      String.starts_with?(trimmed, "@moduledoc") ->
        []

      String.starts_with?(trimmed, "@doc") ->
        []

      has_allowed_context?(line) ->
        []

      true ->
        find_violations(line, line_no, issue_meta)
    end
  end

  defp find_violations(line, line_no, issue_meta) do
    localhost_issues =
      @hardcoded_localhost_patterns
      |> Enum.filter(&Regex.match?(&1, line))
      |> Enum.map(fn _pattern ->
        format_issue(
          issue_meta,
          message:
            "Hardcoded localhost URL detected. Use environment variables or relative URLs.",
          trigger: "localhost",
          line_no: line_no
        )
      end)
      |> Enum.take(1)

    production_issues =
      @hardcoded_production_patterns
      |> Enum.filter(&Regex.match?(&1, line))
      |> Enum.map(fn _pattern ->
        format_issue(
          issue_meta,
          message:
            "Hardcoded production URL detected. Use environment variables or relative URLs.",
          trigger: "production_url",
          line_no: line_no
        )
      end)
      |> Enum.take(1)

    localhost_issues ++ production_issues
  end

  defp has_allowed_context?(line) do
    Enum.any?(@allowed_contexts, &String.contains?(line, &1))
  end
end
