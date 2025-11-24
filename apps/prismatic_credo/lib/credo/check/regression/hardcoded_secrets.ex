defmodule Credo.Check.Regression.HardcodedSecrets do
  @moduledoc """
  Detects potential hardcoded secrets, API keys, and passwords.

  ## Rationale

  Hardcoded secrets in source code are security vulnerabilities.
  Use environment variables or secret management systems.

  ## Example

      # Bad
      @api_key "***REMOVED***"  # ❌ Hardcoded secret

      # Good
      def api_key do
        System.get_env("API_KEY")  # ✅ From environment
      end
  """

  @explanation [check: @moduledoc]
  @secret_patterns [
    ~r/api[_-]?key\s*=\s*["'][a-zA-Z0-9]{20,}["']/i,
    ~r/password\s*=\s*["'][^"']+["']/i,
    ~r/secret\s*=\s*["'][a-zA-Z0-9]{20,}["']/i,
    ~r/token\s*=\s*["'][a-zA-Z0-9]{20,}["']/i,
    ~r/sk_live_[a-zA-Z0-9]+/,
    ~r/sk_test_[a-zA-Z0-9]+/,
    ~r/pk_live_[a-zA-Z0-9]+/,
    ~r/Bearer\s+[a-zA-Z0-9\-_]+\.[a-zA-Z0-9\-_]+/
  ]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.lines()
    |> Enum.reduce([], fn {line_no, line_text}, issues ->
      if has_secret?(line_text) do
        [issue_for(issue_meta, line_no) | issues]
      else
        issues
      end
    end)
  end

  defp has_secret?(line) when is_binary(line) do
    # Skip comments
    trimmed = String.trim(line)

    not String.starts_with?(trimmed, "#") and
      Enum.any?(@secret_patterns, &Regex.match?(&1, line))
  end

  defp has_secret?(_), do: false

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "Possible hardcoded secret detected. Use environment variables or secret management.",
      trigger: "secret",
      line_no: line_no
    )
  end
end
