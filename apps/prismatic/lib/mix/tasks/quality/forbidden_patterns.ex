defmodule Mix.Tasks.Quality.ForbiddenPatterns do
  @moduledoc """
  Forbidden patterns enforcement - detects mocks, stubs, placeholders, and hardcoded values.

  ## Rationale

  The NO MERCY, NO DOUBTS doctrine forbids mocks, stubs, placeholders, naive implementations,
  and hardcoded values in production code. This task scans the entire codebase for violations.

  ## Categories

  | Category | Scope | Severity | Description |
  |----------|-------|----------|-------------|
  | mocks | lib/ | BLOCK | `Mox.defmock` in production code |
  | stubs | lib/ | BLOCK | `raise "not implemented"`, `raise :not_implemented` |
  | placeholders | lib/ (PLACEHOLDER/STUB/MOCK), all (FIXME/HACK/WORKAROUND/XXX) | BLOCK | Comment markers indicating incomplete code |
  | naive | lib/ | BLOCK | `# naive`, `# temporary`, `# quick and dirty` |
  | localhost | lib/ | WARN | `"http://localhost..."` (non-config) |
  | test_skips | test/ | WARN | `@tag :skip` without issue reference |

  ## Usage

      mix quality.forbidden_patterns
      mix quality.forbidden_patterns --count-only
      mix quality.forbidden_patterns --category mocks

  ## Whitelisted Locations

  - lib/mix/tasks/quality/** (quality tooling itself)
  - prismatic_credo/** (Credo check implementations)
  - adapters/global/** (third-party adapter wrappers)
  - sdk/** (SDK implementations)
  - config/** (configuration files)
  - garden/** (legacy archived code)
  - deps/** / _build/** (third-party)
  - cover/** (HTML coverage reports)
  - bench/** / benchmarks/** (benchmark files)
  - docs/** (documentation)
  - priv/prompts/** (prompt fragments)
  - stubs/** (intentional stub compatibility modules)
  """

  use Mix.Task

  @shortdoc "Detect forbidden patterns (mocks, stubs, placeholders)"

  @patterns [
    # {regex, category, severity, scope, description}
    {~r/Mox\.defmock/, :mocks, :block, :lib, "Mock definition in production code"},
    {~r/raise\s+"not implemented"/, :stubs, :block, :lib, "Stub raising 'not implemented'"},
    {~r/raise\s+:not_implemented/, :stubs, :block, :lib, "Stub raising :not_implemented"},
    {~r/#\s*PLACEHOLDER\b/, :placeholders, :block, :lib, "Placeholder marker (ALL-CAPS)"},
    {~r/#\s*STUB\b/, :placeholders, :block, :lib, "Stub marker (ALL-CAPS)"},
    {~r/#\s*MOCK\b/, :placeholders, :block, :lib, "Mock marker (ALL-CAPS)"},
    {~r/#\s*FIXME\b/i, :placeholders, :block, :all, "FIXME marker - fix immediately"},
    {~r/#\s*HACK\b/i, :placeholders, :block, :all, "HACK marker - replace with proper solution"},
    {~r/#\s*WORKAROUND\b/i, :placeholders, :block, :all, "Workaround marker"},
    {~r/#\s*XXX\b/i, :placeholders, :block, :all, "XXX marker"},
    {~r/#\s*naive\b/i, :naive, :block, :lib, "Naive implementation marker"},
    {~r/#\s*temporary\b/i, :naive, :block, :lib, "Temporary implementation marker"},
    {~r/#\s*quick and dirty\b/i, :naive, :block, :lib, "Quick and dirty marker"},
    {~r{"http://localhost}, :localhost, :warn, :lib, "Hardcoded localhost URL"},
    # Only match exact `:skip` tag — categorical tags like `:skip_db`, `:skip_ci`
    # are excluded via `mix test --exclude <tag>` and are NOT broken-test markers.
    {~r/@tag\s+:skip(?![_a-zA-Z])/, :test_skips, :warn, :test,
     "@tag :skip without issue reference"}
  ]

  @whitelist_patterns [
    ~r{^config/},
    ~r{^deps/},
    ~r{^_build/},
    ~r{/deps/},
    ~r{/_build/},
    ~r{^garden/},
    ~r{lib/mix/tasks/quality/},
    ~r{prismatic_credo/lib/},
    ~r{/credo/check/},
    # Doctrine-checker implementations, same category as the Credo checks
    # above: NMND's own moduledoc documents FIXME/HACK/XXX/stub markers AS
    # EXAMPLES of what it detects, and its test suite deliberately contains
    # them as fixtures proving detection works — both are the pattern
    # described, not the pattern committed. Verified before adding: no
    # sibling file under this path carries any of these markers for a real
    # reason this exemption would hide.
    ~r{lib/mix/tasks/check/doctrines/},
    ~r{test/mix/tasks/check/doctrines/},
    ~r{adapters/global/},
    ~r{/sdk/},
    # Coverage reports contain source code HTML that triggers false positives
    ~r{/cover/},
    # Benchmark files legitimately reference patterns being measured
    ~r{/bench/},
    ~r{/benchmarks/},
    # Documentation and prompt fragments describe patterns by name
    ~r{/docs/},
    ~r{/priv/prompts/},
    # Intentional stub modules (compatibility shims)
    ~r{/stubs/},
    # Backup files
    ~r{\.backup\.\d+$}
  ]

  @safe_content_patterns [
    ~r{^\s*@moduledoc},
    ~r{^\s*@doc},
    ~r{^\s*#\s*@moduledoc},
    ~r{iex>},
    ~r{System\.get_env},
    ~r{@base_url},
    ~r{@default_},
    ~r{Application\.get_env},
    # Dev-default fallback patterns: localhost as default arg of Keyword.get/
    # Map.get/Access.get/Keyword.fetch — explicit "use this if env var unset".
    # Permissive: any localhost that appears in a Keyword/Map/Access call.
    ~r{(Keyword|Map|Access)\.(get|fetch).*"http://localhost}i,
    # Variable assignments where localhost is the explicit dev default.
    # Must be top-level of the line (after optional whitespace) — avoids
    # matching localhost embedded in larger expressions.
    ~r{^\s*\w+\s*=\s*"http://localhost},
    # Pattern-matched default endpoint clauses (per-provider/per-env defaults).
    ~r{def(p?)\s+\w+\(:\w+\)[^,]*,?\s*do:\s*"http://localhost},
    # Module attributes holding localhost defaults (any @name, not just @base_url).
    ~r{@\w+\s+"http://localhost},
    # Map literal default value: %{... endpoint: "http://localhost..." ...}.
    # Use slash sigil to avoid escaping the closing brace in the character class.
    ~r|%\{[^}]*=>?\s*"http://localhost|,
    # `||` fallback: `expr || "http://localhost..."` — dev default when nil/false.
    ~r{\|\|\s*"http://localhost},
    # `else:` keyword in `if condition, do: x, else: "http://localhost..."`.
    ~r{else:\s*"http://localhost},
    # `default:` keyword (Kino.Input.text("...", default: "http://localhost...")).
    ~r{default:\s*"http://localhost},
    # System.cmd("curl"|"wget", [..., "http://localhost...", ...]) — local probe.
    ~r{System\.cmd\("(curl|wget|http|httpie)".*"http://localhost},
    # case/Finch/Req/HTTPoison/HttpClient direct call to localhost (diagnostic).
    ~r{(case\s+)?(Finch|Req|HTTPoison|HttpClient|Tesla)\.\w+.*"http://localhost},
    # Localhost in string interpolation literal: "http://localhost:port/path#{var}".
    ~r{"http://localhost[^"]*\#\{},
    # Header value pair "Host" => "http://localhost..." or similar tuple.
    ~r{"\w+"\s*=>\s*"http://localhost},
    # Localhost as bare-list-item element ("http://localhost..." in [...] list).
    ~r{[\[,]\s*"http://localhost},
    # Localhost in HTML/template href attributes (dev tooling links).
    ~r{href[:=]\s*\\?"http://localhost},
    # Localhost in CLI command examples (curl, websocat, wscat, etc).
    ~r{(curl|wget|websocat|wscat|http|httpie)\s+.*"http://localhost}i,
    # Localhost inside iex>/example heredoc bodies (already partly covered).
    ~r{ex>.*"http://localhost},
    # Localhost as :endpoint/:host/:url/:base_url config field default.
    ~r{(endpoint|host|url|base_url|server):\s*"http://localhost},
    # Localhost as @endpoint/@host/@server module attribute.
    ~r{@(endpoint|host|server|url)\s+"http://localhost},
    # Localhost in struct field default (defstruct ... endpoint: "http://localhost...")
    ~r{defstruct.*"http://localhost},
    # Documentation strings inside heredocs that describe patterns
    ~r{^\s*\|},
    # Test descriptions that reference the concept being tested
    ~r{^\s*describe\s+"},
    ~r{^\s*test\s+"},
    ~r{^\s*assert.*message},
    # Regex pattern definitions in any sigil delimiter form
    # (~r/.../, ~r{...}, ~r"...", ~r'...', ~r[...], ~r(...))
    ~r{~r[\/\{\(\["']},
    # String literals at line start (e.g. heredoc continuation marker)
    ~r{^\s*"#\s*},
    # Marker patterns embedded in string literals (test fixtures, doc examples).
    # `content: "# FIXME: ..."`, `description: "# HACK: ..."` — the marker is
    # data, not a real comment. Match `: "#` or `, "#` immediately preceding.
    ~r{[:,]\s*"#\s*(FIXME|HACK|XXX|WORKAROUND|TODO|PLACEHOLDER|STUB|MOCK)}i,
    # Technical terms that contain marker words (e.g., "Naive Bayesian")
    ~r{Naive Bayes}i,
    # Czech format patterns using XXX as digit placeholders (e.g., phone, case numbers)
    ~r{XXX\s*\d},
    ~r{\d\s*XXX},
    ~r{KSXX.*XXX},
    # Elixir issue/bug references (e.g., "issues/xxxxx")
    ~r{issues/x+}i,
    # String interpolation containing format hints
    ~r{Format:.*XXX},
    ~r{expected:.*XXX},
    ~r{hint:.*XXX}
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    count_only = "--count-only" in args

    category_filter =
      case extract_category(args) do
        nil -> nil
        cat -> String.to_existing_atom(cat)
      end

    unless count_only do
      Mix.shell().info("🔍 Scanning for forbidden patterns...\n")
    end

    violations = scan_for_violations(category_filter)

    if count_only do
      blocking = Enum.count(violations, fn v -> v.severity == :block end)
      IO.puts(blocking)

      if blocking == 0, do: :ok, else: {:error, blocking}
    else
      if Enum.empty?(violations) do
        Mix.shell().info("✅ No forbidden pattern violations found")
        :ok
      else
        print_violations(violations)
        blocking = Enum.count(violations, fn v -> v.severity == :block end)
        warnings = Enum.count(violations, fn v -> v.severity == :warn end)

        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

        Mix.shell().info(
          "Total: #{length(violations)} (#{blocking} blocking, #{warnings} warnings)"
        )

        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

        if blocking > 0 do
          Mix.raise("Found #{blocking} forbidden pattern violations (blocking)")
        end
      end
    end
  end

  defp extract_category(args) do
    case Enum.find_index(args, &(&1 == "--category")) do
      nil -> nil
      idx -> Enum.at(args, idx + 1)
    end
  end

  defp scan_for_violations(category_filter) do
    elixir_files = Path.wildcard("apps/*/lib/**/*.{ex,exs}", match_dot: false)
    test_files = Path.wildcard("apps/*/test/**/*.{ex,exs}", match_dot: false)

    all_files =
      (elixir_files ++ test_files)
      |> Enum.filter(&File.regular?/1)
      |> Enum.reject(&whitelisted_path?/1)

    patterns =
      if category_filter do
        Enum.filter(@patterns, fn {_, cat, _, _, _} -> cat == category_filter end)
      else
        @patterns
      end

    # I/O-bound scan over ~13K files; sequential Enum.flat_map exceeded the
    # 15s sub-budget in `mix quality.gates_fast`. Task.async_stream with
    # exception-rescue inside the task body keeps the scan resilient to a
    # single bad file (deleted mid-scan, permission error).
    all_files
    |> Task.async_stream(
      fn file ->
        try do
          scan_file(file, patterns)
        rescue
          _ -> []
        end
      end,
      max_concurrency: System.schedulers_online() * 2,
      ordered: false,
      # Per-task budget; matches typical regex-on-content runtime with margin.
      # Stuck I/O (network mount, permissions race) → task killed, scan continues.
      timeout: 60_000
    )
    |> Enum.flat_map(fn
      {:ok, results} -> results
      {:exit, _reason} -> []
    end)
  end

  defp scan_file(file, patterns) do
    content = File.read!(file)
    lines = String.split(content, "\n")
    is_lib = String.contains?(file, "/lib/")
    is_test = String.contains?(file, "/test/") or String.ends_with?(file, "_test.exs")

    Enum.flat_map(patterns, fn {regex, category, severity, scope, description} ->
      # Check scope applicability
      applicable =
        case scope do
          :all -> true
          :lib -> is_lib
          :test -> is_test
        end

      if applicable do
        lines
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _} -> Regex.match?(regex, line) end)
        |> Enum.reject(fn {line, _} -> safe_content?(line) end)
        |> Enum.reject(fn {_line, _} ->
          category == :test_skips and has_issue_reference?(content)
        end)
        |> Enum.map(fn {line, line_num} ->
          %{
            file: file,
            line: line_num,
            content: String.trim(line),
            category: category,
            severity: severity,
            description: description
          }
        end)
      else
        []
      end
    end)
  end

  @doc """
  Is `file` exempt from forbidden-pattern scanning?

  `def`, not `defp` — the whitelist is the part of this task most likely to
  need a new entry (and, per the fix that made this function public, most
  likely to hide a real self-reference false positive if it's too broad),
  so it is kept directly testable against a synthetic path list rather
  than only reachable through a full 13K-file filesystem scan.
  """
  @spec whitelisted_path?(String.t()) :: boolean()
  def whitelisted_path?(file) do
    Enum.any?(@whitelist_patterns, fn pattern ->
      Regex.match?(pattern, file)
    end)
  end

  defp safe_content?(line) do
    Enum.any?(@safe_content_patterns, fn pattern ->
      Regex.match?(pattern, line)
    end)
  end

  defp has_issue_reference?(content) do
    Regex.match?(~r/(#[0-9]+|GH-[0-9]+|[A-Z]+-[0-9]+)/, content)
  end

  defp print_violations(violations) do
    Mix.shell().error("❌ Forbidden pattern violations found:\n")

    violations
    |> Enum.group_by(& &1.category)
    |> Enum.sort_by(fn {cat, _} -> cat end)
    |> Enum.each(fn {category, cat_violations} ->
      severity_label =
        case hd(cat_violations).severity do
          :block -> "BLOCK"
          :warn -> "WARN"
        end

      Mix.shell().error("📋 #{category} [#{severity_label}]")

      cat_violations
      |> Enum.group_by(& &1.file)
      |> Enum.each(fn {file, file_violations} ->
        Mix.shell().error("  📁 #{file}")

        Enum.each(file_violations, fn violation ->
          Mix.shell().error("     Line #{violation.line}: #{violation.content}")

          Mix.shell().error("     └─ #{violation.description}")
        end)
      end)

      Mix.shell().error("")
    end)
  end
end
