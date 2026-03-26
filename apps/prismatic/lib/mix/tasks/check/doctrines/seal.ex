# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Seal do
  @moduledoc """
  SEAL (Security Enforcement Absolute Lock) doctrine enforcement.

  Detects: SQL injection, hardcoded secrets, code eval, command injection,
  sensitive data in logs, open redirects.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @checks [
    {:sql_injection, ~r/Repo\.query.*".*#\{|fragment\(".*#\{|Ecto\.Adapters\.SQL\.query.*".*#\{/,
     "SQL_INJECTION",
     "String interpolation in SQL query. Use parameterized: fragment(\"?\", ^value).",
     "SEAL:RAW_SQL_OK"},
    {:code_eval, ~r/Code\.(eval_string|eval_quoted|eval_file|compile_string)\(/, "CODE_INJECTION",
     "Code.eval detected (code injection risk). Use compile-time macros instead.",
     "SEAL:CODE_EVAL_OK"},
    {:command_injection, ~r/(System\.cmd|:os\.cmd)\(.*#\{/, "COMMAND_INJECTION",
     "System.cmd with interpolated input. Use explicit arg list.", "SEAL:SYSTEM_CMD_OK"},
    {:open_redirect, ~r/redirect\(.*conn\.params\[|redirect\(.*params\["/, "OPEN_REDIRECT",
     "Redirect using user-supplied URL. Validate against allowed paths.", "SEAL:REDIRECT_OK"}
  ]

  @secret_pattern ~r/(password|secret|api_key|token|credential)\s*[:=]\s*"[^"]{8,}/i
  @log_sensitive ~r/Logger\.(info|debug|warn|warning|error)\(.*(?:password|secret|token|api_key)/i

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    full_content = Helpers.read_file(file)

    if Helpers.exempt?(full_content, file, :seal) or Helpers.comment_only_changes?(file) do
      []
    else
      # In --changed mode, only scan newly-added lines to avoid
      # false positives from pre-existing violations in unchanged code.
      scan_content = Helpers.scannable_content(file, opts)

      pattern_violations =
        Enum.flat_map(@checks, fn {_id, pattern, check_name, message, marker} ->
          if Helpers.has_marker?(full_content, "# #{marker}") do
            []
          else
            Helpers.scan_lines(scan_content, pattern)
            |> Enum.map(fn {line, _} ->
              Helpers.violation(file, check_name, message, :seal, line)
            end)
          end
        end)

      secret_violations =
        if Helpers.has_marker?(full_content, "# SEAL:HARDCODED_OK") do
          []
        else
          Helpers.scan_lines(scan_content, @secret_pattern)
          |> Enum.map(fn {line, _} ->
            Helpers.violation(
              file,
              "HARDCODED_SECRET",
              "Hardcoded secret detected. Use System.get_env/1.",
              :seal,
              line
            )
          end)
        end

      log_violations =
        if Helpers.has_marker?(full_content, "# SEAL:LOG_SENSITIVE_OK") do
          []
        else
          Helpers.scan_lines(scan_content, @log_sensitive)
          |> Enum.map(fn {line, _} ->
            Helpers.violation(
              file,
              "LOG_SENSITIVE",
              "Sensitive data in log. Redact before logging.",
              :seal,
              line
            )
          end)
        end

      pattern_violations ++ secret_violations ++ log_violations
    end
  end
end
