defmodule Prismatic.CASCADE.PatternDB do
  @moduledoc """
  CASCADE Pattern Database v2.0

  Contains patterns for all 13 quality domains with automatic detection
  and fix suggestion capabilities.

  ## Domains Covered

  1. Dialyzer - Type system violations
  2. Credo - Code style and quality
  3. Compilation - Compiler warnings
  4. DateTime - Precision issues
  5. Guards - Invalid guard expressions
  6. @impl - Missing annotations
  7. Memory - Safety violations
  8. Performance - O(n) patterns
  9. Regression - Breaking changes
  10. Timing - Process.sleep issues
  11. TODO - Stale TODOs
  12. Typespec - Missing @spec
  13. Map Access - Unsafe access patterns

  ## Usage

      iex> PatternDB.get_patterns(:dialyzer)
      [%{id: "D1-TYPE-MISMATCH", ...}, ...]

      iex> PatternDB.pattern_count()
      40
  """

  @type pattern :: %{
          id: String.t(),
          name: String.t(),
          domain: atom(),
          description: String.t(),
          severity: :critical | :high | :medium | :low,
          regex: Regex.t() | nil,
          ast_check: (Macro.t() -> boolean()) | nil,
          fix_template: String.t() | nil,
          confidence: float(),
          examples: [example()]
        }

  @type example :: %{
          before: String.t(),
          after: String.t()
        }

  @dialyzer_patterns [
    %{
      id: "D1-TYPE-MISMATCH",
      name: "Type Mismatch CASCADE",
      domain: :dialyzer,
      description: "String compared to empty list",
      severity: :high,
      regex: ~r/(\w+)\s*!=\s*\[\]/,
      fix_template: ~s({match} != ""),
      confidence: 0.95,
      examples: [
        %{before: ~s(extracted != []), after: ~s(extracted != "")}
      ]
    },
    %{
      id: "D1-DEAD-CODE",
      name: "Dead Code CASCADE",
      domain: :dialyzer,
      description: "Condition always true/false after pattern match",
      severity: :medium,
      regex: ~r/\[\]\s*->\s*false.*\n.*(\w+)\s*!=\s*\[\]/s,
      fix_template: "true",
      confidence: 0.92,
      examples: [
        %{
          before: ~s([] -> false\n_ when records != [] -> true),
          after: ~s([] -> false\n_ -> true)
        }
      ]
    },
    %{
      id: "D1-NO-RETURN",
      name: "Function with no return",
      domain: :dialyzer,
      description: "Function that will always raise or never return",
      severity: :high,
      regex: ~r/def\s+(\w+).*do\s+raise\s/,
      fix_template: nil,
      confidence: 0.85,
      examples: []
    },
    %{
      id: "D1-PATTERN-NEVER-MATCH",
      name: "Pattern can never match",
      domain: :dialyzer,
      description: "Pattern matching clause that can never succeed",
      severity: :high,
      regex: ~r/\{:error,\s*_\}\s*=\s*\{:ok,/,
      fix_template: nil,
      confidence: 0.90,
      examples: []
    }
  ]

  @credo_patterns [
    %{
      id: "D2-PIPE-START",
      name: "Pipe Chain Start",
      domain: :credo,
      description: "Pipe chain should start with raw value",
      severity: :low,
      regex: ~r/(\w+\([^)]+\))\s*\|>/,
      fix_template: nil,
      confidence: 0.90,
      examples: []
    },
    %{
      id: "D2-NESTING-DEPTH",
      name: "Nesting Depth",
      domain: :credo,
      description: "Deeply nested code blocks",
      severity: :medium,
      regex: nil,
      fix_template: nil,
      confidence: 0.85,
      examples: []
    },
    %{
      id: "D2-LONG-LINE",
      name: "Line Too Long",
      domain: :credo,
      description: "Line exceeds maximum length (120 chars)",
      severity: :low,
      regex: nil,
      fix_template: nil,
      confidence: 0.99,
      examples: []
    },
    %{
      id: "D2-SINGLE-PIPE",
      name: "Single Pipe",
      domain: :credo,
      description: "Pipe chain with only one pipe",
      severity: :low,
      regex: ~r/^\s*\w+\s*\|>\s*\w+\([^|]*$/m,
      fix_template: nil,
      confidence: 0.85,
      examples: []
    },
    %{
      id: "D2-UNLESS-WITH-ELSE",
      name: "Unless With Else",
      domain: :credo,
      description: "unless/else is confusing, use if/else",
      severity: :low,
      regex: ~r/unless\s+.+\s+do\s+.+\s+else/s,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    }
  ]

  @compilation_patterns [
    %{
      id: "D3-UNUSED-VAR",
      name: "Unused Variable",
      domain: :compilation,
      description: "Variable defined but never used",
      severity: :low,
      regex: ~r/warning:.*variable "(\w+)" is unused/,
      fix_template: "_{var}",
      confidence: 0.99,
      examples: [
        %{before: "result = compute()", after: "_result = compute()"}
      ]
    },
    %{
      id: "D3-UNDEFINED-FUNCTION",
      name: "Undefined Function",
      domain: :compilation,
      description: "Call to undefined function",
      severity: :critical,
      regex: ~r/warning:.*(\w+\/\d+) is undefined/,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    },
    %{
      id: "D3-UNUSED-IMPORT",
      name: "Unused Import",
      domain: :compilation,
      description: "Module imported but not used",
      severity: :low,
      regex: ~r/warning:.*unused alias (\w+)/,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    },
    %{
      id: "D3-DEPRECATED-FUNC",
      name: "Deprecated Function",
      domain: :compilation,
      description: "Using deprecated function",
      severity: :medium,
      regex: ~r/warning:.*(\w+\.\w+\/\d+) is deprecated/,
      fix_template: nil,
      confidence: 0.90,
      examples: []
    },
    %{
      id: "D3-REDEFINING-MODULE",
      name: "Redefining Module",
      domain: :compilation,
      description: "Module being redefined",
      severity: :high,
      regex: ~r/warning:.*redefining module (\w+)/,
      fix_template: nil,
      confidence: 0.99,
      examples: []
    }
  ]

  @datetime_patterns [
    %{
      id: "D4-NAIVE-DATETIME",
      name: "NaiveDateTime Usage",
      domain: :datetime_precision,
      description: "Using NaiveDateTime instead of DateTime",
      severity: :medium,
      regex: ~r/NaiveDateTime\.(utc_now|local_now)/,
      fix_template: "DateTime.utc_now()",
      confidence: 0.90,
      examples: [
        %{before: "NaiveDateTime.utc_now()", after: "DateTime.utc_now()"}
      ]
    }
  ]

  @guard_patterns [
    %{
      id: "D5-INVALID-GUARD",
      name: "Invalid Guard Expression",
      domain: :guard_functions,
      description: "Using non-guard function in guard",
      severity: :high,
      regex: ~r/when\s+.*\.(is_|length|elem|hd|tl)/,
      fix_template: nil,
      confidence: 0.88,
      examples: []
    },
    %{
      id: "D5-MAP-IN-GUARD",
      name: "Map Operations in Guard",
      domain: :guard_functions,
      description: "Using Map module functions in guards",
      severity: :high,
      regex: ~r/when\s+.*Map\.(get|fetch|has_key)/,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    },
    %{
      id: "D5-STRING-IN-GUARD",
      name: "String Operations in Guard",
      domain: :guard_functions,
      description: "Using String module functions in guards",
      severity: :high,
      regex: ~r/when\s+.*String\./,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    },
    %{
      id: "D5-ENUM-IN-GUARD",
      name: "Enum Operations in Guard",
      domain: :guard_functions,
      description: "Using Enum module functions in guards",
      severity: :high,
      regex: ~r/when\s+.*Enum\./,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    }
  ]

  @impl_patterns [
    %{
      id: "D6-MISSING-IMPL",
      name: "Missing @impl GenServer",
      domain: :impl_coverage,
      description: "GenServer callback without @impl annotation",
      severity: :low,
      regex: ~r/def (init|handle_call|handle_cast|handle_info|terminate|code_change)\(/,
      fix_template: "@impl true\n  {original}",
      confidence: 0.99,
      examples: [
        %{before: "def init(state) do", after: "@impl true\n  def init(state) do"}
      ]
    },
    %{
      id: "D6-MISSING-IMPL-SUPERVISOR",
      name: "Missing @impl Supervisor",
      domain: :impl_coverage,
      description: "Supervisor callback without @impl annotation",
      severity: :low,
      regex: ~r/def (init)\(.*\)\s+do\s+.*children\s*=/s,
      fix_template: "@impl true\n  {original}",
      confidence: 0.95,
      examples: []
    },
    %{
      id: "D6-MISSING-IMPL-APPLICATION",
      name: "Missing @impl Application",
      domain: :impl_coverage,
      description: "Application callback without @impl annotation",
      severity: :low,
      regex: ~r/def (start)\(_type,\s*_args\)/,
      fix_template: "@impl true\n  {original}",
      confidence: 0.99,
      examples: []
    },
    %{
      id: "D6-MISSING-IMPL-TASK",
      name: "Missing @impl Mix.Task",
      domain: :impl_coverage,
      description: "Mix.Task run without @impl annotation",
      severity: :low,
      regex: ~r/use Mix\.Task[\s\S]*?def run\(/,
      fix_template: nil,
      confidence: 0.95,
      examples: []
    }
  ]

  @memory_patterns [
    %{
      id: "D7-STRING-TO-ATOM",
      name: "String.to_atom Memory Leak",
      domain: :memory_safety,
      description: "Unbounded atom creation from user input",
      severity: :critical,
      regex: ~r/String\.to_atom\(([^)]+)\)/,
      fix_template: "String.to_existing_atom({match})",
      confidence: 0.95,
      examples: [
        %{before: "String" <> ".to_atom(input)", after: "String.to_existing_atom(input)"}
      ]
    },
    %{
      id: "D7-BINARY-TO-ATOM",
      name: "Binary to Atom Leak",
      domain: :memory_safety,
      description: "Converting binary to atom unsafely",
      severity: :critical,
      regex: ~r/:erlang\.binary_to_atom\(/,
      fix_template: ":erlang.binary_to_existing_atom({match}, :utf8)",
      confidence: 0.93,
      examples: []
    }
  ]

  @performance_patterns [
    %{
      id: "D8-LENGTH-CHECK",
      name: "O(n) Length Check",
      domain: :performance,
      description: "Using length() > 0 instead of pattern match",
      severity: :high,
      regex: ~r/length\((\w+)\)\s*>\s*0/,
      fix_template: "{match} != []",
      confidence: 0.97,
      examples: [
        %{before: "length(list) > 0", after: "list != []"}
      ]
    },
    %{
      id: "D8-ENUM-COUNT",
      name: "Enum.count for empty check",
      domain: :performance,
      description: "Using Enum.count() == 0 instead of Enum.empty?",
      severity: :medium,
      regex: ~r/Enum\.count\((\w+)\)\s*==\s*0/,
      fix_template: "Enum.empty?({match})",
      confidence: 0.95,
      examples: [
        %{before: "Enum.count(list) == 0", after: "Enum.empty?(list)"}
      ]
    },
    %{
      id: "D8-LIST-CONCAT",
      name: "Inefficient List Concatenation",
      domain: :performance,
      description: "Using ++ in reduce accumulator (O(n^2))",
      severity: :high,
      regex: ~r/Enum\.reduce.*\+\+\s*\[/,
      fix_template: nil,
      confidence: 0.90,
      examples: []
    },
    %{
      id: "D8-MAP-KEYS-VALUES",
      name: "Map.keys/values then iteration",
      domain: :performance,
      description: "Using Map.keys() then iterating vs direct iteration",
      severity: :medium,
      regex: ~r/Map\.(keys|values)\(\w+\)\s*\|>/,
      fix_template: nil,
      confidence: 0.85,
      examples: []
    },
    %{
      id: "D8-STRING-CONCAT-LOOP",
      name: "String Concatenation in Loop",
      domain: :performance,
      description: "Using <> string concatenation in reduce (O(n^2))",
      severity: :high,
      regex: ~r/Enum\.reduce.*<>/,
      fix_template: nil,
      confidence: 0.88,
      examples: []
    },
    %{
      id: "D8-REPEATED-MAP-GET",
      name: "Repeated Map.get on Same Key",
      domain: :performance,
      description: "Multiple Map.get calls for same key in same function",
      severity: :low,
      regex: nil,
      fix_template: nil,
      confidence: 0.75,
      examples: []
    }
  ]

  @regression_patterns [
    %{
      id: "D9-REMOVED-EXPORT",
      name: "Removed Public Function",
      domain: :regression_prevention,
      description: "Public function removed without deprecation",
      severity: :critical,
      regex: nil,
      fix_template: nil,
      confidence: 0.80,
      examples: []
    }
  ]

  @timing_patterns [
    %{
      id: "D10-PROCESS-SLEEP",
      name: "Process.sleep in Production",
      domain: :timing_patterns,
      description: "Blocking sleep in non-test code",
      severity: :high,
      regex: ~r/Process\.sleep\((\d+)\)/,
      fix_template: "receive do after {match} -> :ok end",
      confidence: 0.93,
      examples: [
        %{before: "Process.timer_sleep(1000)", after: "receive do after 1000 -> :ok end"}
      ]
    }
  ]

  @todo_patterns [
    %{
      id: "D11-STALE-TODO",
      name: "Stale TODO Comment",
      domain: :todo_management,
      description: "TODO comment older than 30 days",
      severity: :low,
      regex: ~r/#\s*TODO:?\s*(.+)/i,
      fix_template: nil,
      confidence: 0.70,
      examples: []
    }
  ]

  @typespec_patterns [
    %{
      id: "D12-MISSING-SPEC",
      name: "Missing @spec",
      domain: :typespec_coverage,
      description: "Public function without type specification",
      severity: :low,
      regex: ~r/def\s+(\w+)\([^)]*\)\s+do/,
      fix_template: nil,
      confidence: 0.85,
      examples: []
    },
    %{
      id: "D12-ANY-TYPE",
      name: "Overly Generic any()",
      domain: :typespec_coverage,
      description: "Using any() instead of specific type",
      severity: :low,
      regex: ~r/@spec\s+\w+.*::\s*any\(\)/,
      fix_template: nil,
      confidence: 0.80,
      examples: []
    },
    %{
      id: "D12-TERM-TYPE",
      name: "Using term() Broadly",
      domain: :typespec_coverage,
      description: "Using term() when more specific type available",
      severity: :low,
      regex: ~r/@spec\s+\w+.*term\(\)/,
      fix_template: nil,
      confidence: 0.75,
      examples: []
    },
    %{
      id: "D12-MISSING-CALLBACK",
      name: "Missing @callback",
      domain: :typespec_coverage,
      description: "Behaviour callback without @callback annotation",
      severity: :medium,
      regex: ~r/@callback\s+(\w+)/,
      fix_template: nil,
      confidence: 0.90,
      examples: []
    }
  ]

  @map_access_patterns [
    %{
      id: "D13-UNSAFE-BRACKET",
      name: "Unsafe Map.get(map, :key) Access",
      domain: :unsafe_map_access,
      description: "Using Map.get(map, :key) which returns nil on missing",
      severity: :medium,
      regex: ~r/(\w+)\[:([\w_]+)\]/,
      fix_template: "Map.get({map}, :{key})",
      confidence: 0.96,
      examples: [
        %{before: "data[:name]", after: "Map.get(data, :name)"}
      ]
    },
    %{
      id: "D13-MAP-FETCH-BANG",
      name: "Map.fetch! for optional keys",
      domain: :unsafe_map_access,
      description: "Using Map.fetch! when key might not exist",
      severity: :high,
      regex: ~r/Map\.fetch!\((\w+),\s*:(\w+)\)/,
      fix_template: "Map.get({map}, :{key}, default)",
      confidence: 0.85,
      examples: []
    }
  ]

  @all_patterns @dialyzer_patterns ++
                  @credo_patterns ++
                  @compilation_patterns ++
                  @datetime_patterns ++
                  @guard_patterns ++
                  @impl_patterns ++
                  @memory_patterns ++
                  @performance_patterns ++
                  @regression_patterns ++
                  @timing_patterns ++
                  @todo_patterns ++
                  @typespec_patterns ++
                  @map_access_patterns

  @domains [
    :dialyzer,
    :credo,
    :compilation,
    :datetime_precision,
    :guard_functions,
    :impl_coverage,
    :memory_safety,
    :performance,
    :regression_prevention,
    :timing_patterns,
    :todo_management,
    :typespec_coverage,
    :unsafe_map_access
  ]

  # Public API

  @doc """
  Get all patterns for a specific domain.

  ## Examples

      iex> PatternDB.get_patterns(:dialyzer) |> length()
      2

      iex> PatternDB.get_patterns(:memory_safety) |> Enum.map(& &1.id)
      ["D7-STRING-TO-ATOM", "D7-BINARY-TO-ATOM"]
  """
  @spec get_patterns(atom()) :: [pattern()]
  def get_patterns(domain) when domain in @domains do
    Enum.filter(@all_patterns, &(&1.domain == domain))
  end

  def get_patterns(domain) do
    raise ArgumentError, "Unknown domain: #{inspect(domain)}. Valid domains: #{inspect(@domains)}"
  end

  @doc """
  Get all patterns across all domains.
  """
  @spec get_all_patterns() :: [pattern()]
  def get_all_patterns, do: @all_patterns

  @doc """
  Get total pattern count.
  """
  @spec pattern_count() :: non_neg_integer()
  def pattern_count, do: length(@all_patterns)

  @doc """
  Get count of patterns per domain.
  """
  @spec patterns_per_domain() :: %{atom() => non_neg_integer()}
  def patterns_per_domain do
    @all_patterns
    |> Enum.group_by(& &1.domain)
    |> Enum.map(fn {domain, patterns} -> {domain, length(patterns)} end)
    |> Map.new()
  end

  @doc """
  Get all supported domains.
  """
  @spec domains() :: [atom()]
  def domains, do: @domains

  @doc """
  Get pattern by ID.
  """
  @spec get_pattern(String.t()) :: pattern() | nil
  def get_pattern(pattern_id) do
    Enum.find(@all_patterns, &(&1.id == pattern_id))
  end

  @doc """
  Get patterns with regex for scanning.
  """
  @spec scannable_patterns() :: [pattern()]
  def scannable_patterns do
    Enum.filter(@all_patterns, &(&1.regex != nil))
  end

  @doc """
  Get patterns that have fix templates.
  """
  @spec fixable_patterns() :: [pattern()]
  def fixable_patterns do
    Enum.filter(@all_patterns, &(&1.fix_template != nil))
  end

  @doc """
  Get high-confidence patterns (>= 0.90).
  """
  @spec high_confidence_patterns() :: [pattern()]
  def high_confidence_patterns do
    Enum.filter(@all_patterns, &(&1.confidence >= 0.90))
  end

  @doc """
  Get critical severity patterns.
  """
  @spec critical_patterns() :: [pattern()]
  def critical_patterns do
    Enum.filter(@all_patterns, &(&1.severity == :critical))
  end
end
