defmodule Mix.Tasks.Quality.DatetimePrecision do
  @moduledoc """
  DateTime precision validation - ensures DateTime.utc_now() |> DateTime.truncate(:second) calls are truncated.

  ## Rationale

  Ecto's `:utc_datetime` type requires `:second` precision, but `DateTime.utc_now() |> DateTime.truncate(:second)`
  returns `:microsecond` precision by default. This mismatch causes database errors
  when storing timestamps.

  ## Pattern Detection

  Detects `DateTime.utc_now() |> DateTime.truncate(:second)` calls that are NOT followed by `|> DateTime.truncate(:second)`
  in schema contexts (Ecto changesets, schema modules, and contexts).

  ## Usage

      mix quality.datetime_precision
      mix quality.datetime_precision --count-only
      mix quality.datetime_precision --verbose

  ## Safe Pattern

      # WRONG - will cause Ecto precision errors
      %{inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)}

      # CORRECT - truncated to second precision
      %{inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)}

  ## Allowed Locations

  - Non-Ecto contexts where microsecond precision is desired
  - Test files (test data often doesn't persist)
  """

  use Mix.Task

  @shortdoc "Detect untruncated DateTime.utc_now() |> DateTime.truncate(:second) calls"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          count_only: :boolean,
          verbose: :boolean
        ],
        aliases: [c: :count_only, v: :verbose]
      )

    count_only = Keyword.get(opts, :count_only, false)
    verbose = Keyword.get(opts, :verbose, false)

    unless count_only do
      Mix.shell().info("DateTime Precision Check")
      Mix.shell().info("=" <> String.duplicate("=", 40))
      Mix.shell().info("")
    end

    violations = scan_for_violations()
    violations = filter_exemptions(violations)

    if count_only do
      if Enum.empty?(violations) do
        :ok
      else
        {:error, length(violations)}
      end
    else
      if Enum.empty?(violations) do
        Mix.shell().info("No DateTime precision violations found")
        :ok
      else
        print_violations(violations, verbose)
        {:error, length(violations)}
      end
    end
  end

  defp scan_for_violations do
    lib_files = Path.wildcard("apps/*/lib/**/*.ex")

    Enum.flat_map(lib_files, fn file ->
      scan_file(file)
    end)
  end

  defp scan_file(file) do
    case File.read(file) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          find_violations_in_line(file, line, line_num, lines)
        end)

      {:error, _} ->
        []
    end
  end

  defp find_violations_in_line(file, line, line_num, all_lines) do
    # Skip comments and doc strings
    trimmed = String.trim(line)

    if String.starts_with?(trimmed, "#") or
         String.starts_with?(trimmed, "@doc") or
         String.starts_with?(trimmed, "@moduledoc") do
      []
    else
      # Pattern: DateTime.utc_now() |> DateTime.truncate(:second) not followed by truncate on same or next line
      if String.contains?(line, "DateTime.utc_now() |> DateTime.truncate(:second)") do
        # Check if truncate is on the same line
        has_truncate_same_line = String.contains?(line, "DateTime.truncate")

        # Check if truncate is on the next line (pipe continuation)
        next_line = Enum.at(all_lines, line_num) || ""

        has_truncate_next_line =
          String.contains?(next_line, "|> DateTime.truncate") or
            String.contains?(next_line, "DateTime.truncate")

        # Check for inline truncate pattern: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), ...)
        has_inline_truncate = Regex.match?(~r/DateTime\.truncate\s*\(\s*DateTime\.utc_now/, line)

        if has_truncate_same_line or has_truncate_next_line or has_inline_truncate do
          []
        else
          context = determine_context(file, line, all_lines, line_num)

          [
            %{
              file: relative_path(file),
              line: line_num,
              content: String.trim(line),
              context: context,
              severity: context_severity(context)
            }
          ]
        end
      else
        []
      end
    end
  end

  defp determine_context(file, _line, _all_lines, _line_num) do
    cond do
      # Schema modules
      String.contains?(file, "/schema/") or String.ends_with?(file, "_schema.ex") ->
        :schema

      # Ecto changesets
      String.contains?(file, "/changesets/") or String.ends_with?(file, "_changeset.ex") ->
        :changeset

      # Context modules (Phoenix contexts)
      Regex.match?(~r{lib/[^/]+/[a-z_]+\.ex$}, file) and
          not String.contains?(file, "application.ex") ->
        :context

      # Migration files
      String.contains?(file, "/migrations/") ->
        :migration

      # General lib code
      true ->
        :general
    end
  end

  defp context_severity(:schema), do: :critical
  defp context_severity(:changeset), do: :critical
  defp context_severity(:context), do: :high
  defp context_severity(:migration), do: :high
  defp context_severity(:general), do: :medium

  defp filter_exemptions(violations) do
    Enum.reject(violations, fn v ->
      # Exemptions for non-Ecto contexts
      exempted_patterns = [
        # Test files
        ~r{/test/},
        ~r{_test\.exs?$},
        # Non-persisted timestamps (telemetry, logs, etc.)
        ~r{/telemetry/},
        ~r{/logging/},
        # Quality tools themselves
        ~r{lib/mix/tasks/quality/}
      ]

      Enum.any?(exempted_patterns, &Regex.match?(&1, v.file))
    end)
  end

  defp relative_path(full_path) do
    cwd = File.cwd!()
    String.replace_prefix(full_path, cwd <> "/", "")
  end

  defp print_violations(violations, verbose) do
    by_severity =
      violations
      |> Enum.group_by(& &1.severity)
      |> Enum.sort_by(fn {severity, _} ->
        case severity do
          :critical -> 0
          :high -> 1
          :medium -> 2
          :low -> 3
        end
      end)

    Mix.shell().info("DateTime Precision Violations Found:\n")

    for {severity, items} <- by_severity do
      emoji = severity_emoji(severity)

      Mix.shell().info(
        "#{emoji} #{severity |> to_string() |> String.upcase()} (#{length(items)}):"
      )

      items
      |> Enum.sort_by(& &1.file)
      |> Enum.each(fn v ->
        Mix.shell().info("  #{v.file}:#{v.line}")

        if verbose do
          Mix.shell().info("    Context: #{v.context}")
          Mix.shell().info("    Code: #{String.slice(v.content, 0, 60)}")
        end
      end)

      Mix.shell().info("")
    end

    total = length(violations)
    critical = Enum.count(violations, &(&1.severity == :critical))
    high = Enum.count(violations, &(&1.severity == :high))

    Mix.shell().info("=" <> String.duplicate("=", 40))
    Mix.shell().info("Total: #{total} violations")
    Mix.shell().info("  Critical: #{critical}")
    Mix.shell().info("  High: #{high}")
    Mix.shell().info("  Medium: #{total - critical - high}")
    Mix.shell().info("")

    Mix.shell().info(
      "Fix: Add |> DateTime.truncate(:second) after DateTime.utc_now() |> DateTime.truncate(:second)"
    )

    Mix.shell().info("=" <> String.duplicate("=", 40))
  end

  defp severity_emoji(:critical), do: "[CRITICAL]"
  defp severity_emoji(:high), do: "[HIGH]"
  defp severity_emoji(:medium), do: "[MEDIUM]"
  defp severity_emoji(:low), do: "[LOW]"
end
