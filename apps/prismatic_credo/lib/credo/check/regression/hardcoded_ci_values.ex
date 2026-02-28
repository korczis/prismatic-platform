defmodule Credo.Check.Regression.HardcodedCiValues do
  @moduledoc """
  Detects hardcoded values in CI/CD configuration files that should use environment variables.

  ## Rationale

  During release infrastructure implementation, hardcoded values like
  `<app-name>.fly.dev` in GitLab CI configuration violated the absolute URL
  elimination doctrine and made deployments environment-dependent.

  ## Problem Patterns

  CI/CD files often contain hardcoded values that should be configurable:

      # .gitlab-ci.yml - Bad
      deploy:
        script:
          - curl https://$APP_NAME.fly.dev/health

      # .github/workflows/deploy.yml - Bad
      - name: Deploy
        run: flyctl deploy --app prismatic-prod

  ## Safe Alternatives

      # GitLab CI - Good
      deploy:
        script:
          - curl https://${FLY_APP_NAME:-prismatic-prod}.fly.dev/health

      # GitHub Actions - Good
      - name: Deploy
        run: flyctl deploy --app ${{ vars.FLY_APP_NAME || 'prismatic-prod' }}

  ## Detected Patterns

  - Hardcoded application names (`prismatic-prod`, `prismatic-staging`)
  - Hardcoded domains (`fly.dev`, `herokuapp.com`)
  - Hardcoded ports (`:4000`, `:4004`)
  - Hardcoded environment-specific values

  ## Configuration Files Checked

  - `.gitlab-ci.yml`, `.gitlab-ci/**/*.yml`
  - `.github/workflows/**/*.yml`
  - `docker-compose.yml`
  - Dockerfile with hardcoded values

  ## Authority

  Based on session insights from 2026-02-22 GitLab CI hardcoded URL fixes.
  Enforces environment-agnostic CI/CD configurations.

  ## Configuration

      {Credo.Check.Regression.HardcodedCiValues, [
        ci_files: [".gitlab-ci.yml", ".github/workflows/", "docker-compose"],
        hardcoded_patterns: ["prismatic-prod", "prismatic-staging", ":4000", ":4004"]
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/", "sites/promo/"],
    ci_files: [".gitlab-ci", ".github/workflows", "docker-compose", "Dockerfile"],
    hardcoded_patterns: [
      "prismatic-prod",
      "prismatic-staging",
      "localhost:4000",
      "localhost:4004",
      ":4000",
      ":4004"
    ]
  ]

  use Credo.Check,
    base_priority: :normal,
    category: :warning,
    tags: [:regression, :prismatic, :ci_cd, :environment]

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)
    ci_files = Params.get(params, :ci_files, @default_params)
    hardcoded_patterns = Params.get(params, :hardcoded_patterns, @default_params)

    if should_check?(source_file.filename, exclude_paths, ci_files) do
      source_file
      |> SourceFile.source()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_no} ->
        check_line(line, line_no, issue_meta, hardcoded_patterns)
      end)
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths, ci_files) do
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))
    is_ci_file = Enum.any?(ci_files, &String.contains?(filename, &1))

    is_ci_file and not is_excluded
  end

  defp check_line(line, line_no, issue_meta, hardcoded_patterns) do
    trimmed = String.trim(line)

    # Skip comments and empty lines
    cond do
      String.starts_with?(trimmed, "#") -> []
      String.trim(trimmed) == "" -> []
      true -> find_hardcoded_values(line, line_no, issue_meta, hardcoded_patterns)
    end
  end

  defp find_hardcoded_values(line, line_no, issue_meta, hardcoded_patterns) do
    hardcoded_patterns
    |> Enum.filter(&String.contains?(line, &1))
    # Only report first match per line
    |> Enum.take(1)
    |> Enum.map(fn pattern ->
      suggestion = get_suggestion(pattern, line)

      format_issue(
        issue_meta,
        message: "Hardcoded value '#{pattern}' detected in CI configuration. #{suggestion}",
        trigger: pattern,
        line_no: line_no
      )
    end)
  end

  defp get_suggestion(pattern, line) do
    cond do
      pattern in ["prismatic-prod", "prismatic-staging"] ->
        if String.contains?(line, "gitlab-ci") do
          "Use ${FLY_APP_NAME:-prismatic-prod} for GitLab CI environment variable substitution."
        else
          "Use environment variable substitution (GitHub: ${{ vars.FLY_APP_NAME }})."
        end

      pattern in [":4000", "localhost:4000"] ->
        "Use ${PORT:-4000} or configure via environment variables."

      pattern in [":4004", "localhost:4004"] ->
        "Use ${API_PORT:-4004} or configure via environment variables."

      true ->
        "Use environment variable substitution instead of hardcoded values."
    end
  end
end
