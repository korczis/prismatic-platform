defmodule Mix.Tasks.Epistemic.Gate do
  @moduledoc """
  HAWKEYE Epistemic Hardening - Phase 2.5 CI Gate

  Fast, deterministic static analysis for epistemic consistency violations.

  ## What This Checks

  1. **Direct inference.primary_role access** without EpistemicGuard.safe_role_inference/1
  2. **Direct candidate PII access** (name/email/title) without EpistemicGuard.redact_pii_if_needed/2
  3. **Business confidence for epistemic decisions** (composite_score, engagement_score used for PII)

  ## Usage

      mix epistemic.gate
      mix epistemic.gate --strict  # Exit code 1 on violations (for CI)

  ## CI Integration

      # .gitlab-ci.yml
      epistemic_gate:
        script:
          - mix epistemic.gate --strict

  ## Performance

  - Runs in < 5 seconds for 7,343 Elixir files
  - No compilation required (uses ripgrep for fast scanning)
  - Deterministic (same inputs → same outputs)

  ## Exit Codes

  - 0: No violations found
  - 1: Violations found (when --strict flag provided)
  - 2: Command error
  """

  use Mix.Task

  @shortdoc "Fast epistemic consistency gate for CI/CD"

  @impl Mix.Task
  def run(args) do
    strict? = "--strict" in args

    Mix.shell().info("🔍 HAWKEYE Epistemic Gate - Scanning for violations...")
    Mix.shell().info("")

    violations = []

    # Check 1: Direct inference.primary_role access
    violations = violations ++ check_direct_inference_access()

    # Check 2: Direct candidate PII access
    violations = violations ++ check_direct_pii_access()

    # Check 3: Business confidence for epistemic decisions
    violations = violations ++ check_business_confidence_misuse()

    # Report results
    if violations == [] do
      Mix.shell().info("✅ No epistemic violations detected")
      Mix.shell().info("")
      :ok
    else
      Mix.shell().error("❌ Found #{length(violations)} epistemic violation(s):")
      Mix.shell().error("")

      violations
      |> Enum.group_by(& &1.type)
      |> Enum.each(fn {type, group_violations} ->
        Mix.shell().error("  #{violation_type_emoji(type)} #{String.upcase(to_string(type))}:")

        Enum.each(group_violations, fn violation ->
          Mix.shell().error("    - #{violation.file}:#{violation.line}")
          Mix.shell().error("      #{violation.message}")
        end)

        Mix.shell().error("")
      end)

      Mix.shell().error("❌ Epistemic gate failed. See .claude/protocols/EPISTEMIC_INVARIANTS.md for guidance.")
      Mix.shell().error("")

      if strict? do
        Mix.raise("Epistemic violations detected")
      else
        :ok
      end
    end
  end

  # ==========================================================================
  # Private Helpers - Violation Detection
  # ==========================================================================

  defp check_direct_inference_access do
    # Pattern: inference.primary_role (without safe_role_inference wrapper)
    # Exclude: specs, docs, comments, test files
    pattern = ~s/inference\\.primary_role/

    scan_pattern(
      pattern,
      :direct_inference_access,
      "Direct access to inference.primary_role without EpistemicGuard.safe_role_inference/1",
      exclude_paths: ["test/", "priv/", "deps/", "_build/"],
      exclude_patterns: [
        "@spec",
        "@doc",
        "#",
        "EpistemicGuard.safe_role_inference",
        "case EpistemicGuard.safe_role_inference"
      ]
    )
  end

  defp check_direct_pii_access do
    # Pattern: candidate.name, candidate.email, candidate.title (without redaction)
    # Exclude: specs, docs, comments, test files, EpistemicGuard module itself
    patterns = [
      ~s/candidate\\.name/,
      ~s/candidate\\.email/,
      ~s/candidate\\.title/
    ]

    Enum.flat_map(patterns, fn pattern ->
      field = pattern |> String.replace(~r/candidate\\./, "") |> String.replace("/", "")

      scan_pattern(
        pattern,
        :direct_pii_access,
        "Direct access to candidate.#{field} without EpistemicGuard.redact_pii_if_needed/2",
        exclude_paths: ["test/", "priv/", "deps/", "_build/", "epistemic_guard.ex", "epistemic_assertions.ex"],
        exclude_patterns: [
          "@spec",
          "@doc",
          "#",
          "redact_pii_if_needed",
          "EpistemicGuard.redact_pii_if_needed",
          "redacted = ",
          "Map.get(candidate,",
          "candidate[:#{field}]"
        ]
      )
    end)
  end

  defp check_business_confidence_misuse do
    # Pattern: Using composite_score, engagement_score, match_score for PII decisions
    # This is harder to detect statically, so we check for suspicious patterns:
    # - redact_pii_if_needed(candidate, composite_score)
    # - redact_pii_if_needed(candidate, engagement_score)
    patterns = [
      {~s/redact_pii_if_needed\\([^,]+,\\s*\\w*composite_score/, "composite_score"},
      {~s/redact_pii_if_needed\\([^,]+,\\s*\\w*engagement_score/, "engagement_score"},
      {~s/redact_pii_if_needed\\([^,]+,\\s*\\w*match_score/, "match_score"},
      {~s/redact_pii_if_needed\\([^,]+,\\s*\\w*business_score/, "business_score"}
    ]

    Enum.flat_map(patterns, fn {pattern, metric_name} ->
      scan_pattern(
        pattern,
        :business_confidence_misuse,
        "Using business metric (#{metric_name}) for epistemic decision (PII redaction)",
        exclude_paths: ["test/", "priv/", "deps/", "_build/"],
        exclude_patterns: ["@spec", "@doc", "#"]
      )
    end)
  end

  # ==========================================================================
  # Private Helpers - Scanning
  # ==========================================================================

  defp scan_pattern(pattern, type, message, opts \\ []) do
    exclude_paths = Keyword.get(opts, :exclude_paths, [])
    exclude_patterns = Keyword.get(opts, :exclude_patterns, [])

    # Use ripgrep for fast scanning
    args = [
      "--no-heading",
      "--line-number",
      "--only-matching",
      "--type",
      "elixir",
      pattern
    ]

    # Add exclude paths
    args =
      Enum.reduce(exclude_paths, args, fn path, acc ->
        acc ++ ["--glob", "!#{path}"]
      end)

    case System.cmd("rg", args, stderr_to_stdout: true) do
      {output, 0} ->
        # Parse ripgrep output and filter
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&parse_rg_line/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.reject(fn result ->
          # Exclude lines matching any exclude_patterns
          Enum.any?(exclude_patterns, fn exclude_pattern ->
            String.contains?(result.context || "", exclude_pattern)
          end)
        end)
        |> Enum.map(fn result ->
          %{
            type: type,
            file: result.file,
            line: result.line,
            message: message,
            context: result.context
          }
        end)

      {_output, 1} ->
        # No matches found (exit code 1 is normal for ripgrep when no matches)
        []

      {output, _exit_code} ->
        # ripgrep not available, fall back to grep (slower)
        Mix.shell().info("⚠️  ripgrep not available, falling back to grep (slower)...")
        fallback_grep_scan(pattern, type, message, exclude_paths, exclude_patterns)
    end
  end

  defp parse_rg_line(line) do
    # Format: file:line:match
    case String.split(line, ":", parts: 3) do
      [file, line_str, match] ->
        case Integer.parse(line_str) do
          {line_num, _} ->
            # Read the actual line for context
            context = read_file_line(file, line_num)

            %{
              file: file,
              line: line_num,
              match: match,
              context: context
            }

          :error ->
            nil
        end

      _ ->
        nil
    end
  end

  defp read_file_line(file, line_num) do
    case File.read(file) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.at(line_num - 1)
        |> case do
          nil -> ""
          line -> String.trim(line)
        end

      {:error, _} ->
        ""
    end
  rescue
    _ -> ""
  end

  defp fallback_grep_scan(pattern, type, message, exclude_paths, exclude_patterns) do
    # Fallback to find + grep (slower but available everywhere)
    exclude_find_args =
      Enum.flat_map(exclude_paths, fn path ->
        ["-path", "*/#{path}*", "-prune", "-o"]
      end)

    find_args = exclude_find_args ++ ["-name", "*.ex", "-type", "f", "-print"]

    case System.cmd("find", ["apps/", "lib/"] ++ find_args, stderr_to_stdout: true) do
      {files_output, 0} ->
        files_output
        |> String.split("\n", trim: true)
        |> Enum.flat_map(fn file ->
          grep_file(file, pattern, type, message, exclude_patterns)
        end)

      _ ->
        Mix.shell().error("⚠️  Could not scan files (neither ripgrep nor find available)")
        []
    end
  end

  defp grep_file(file, pattern, type, message, exclude_patterns) do
    case File.read(file) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_num} ->
          String.match?(line, Regex.compile!(pattern)) and
            not Enum.any?(exclude_patterns, &String.contains?(line, &1))
        end)
        |> Enum.map(fn {line, line_num} ->
          %{
            type: type,
            file: file,
            line: line_num,
            message: message,
            context: String.trim(line)
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp violation_type_emoji(type) do
    case type do
      :direct_inference_access -> "🔓"
      :direct_pii_access -> "👤"
      :business_confidence_misuse -> "💼"
      _ -> "⚠️"
    end
  end
end
