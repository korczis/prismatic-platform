# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Zero do
  @moduledoc """
  ZERO (Zero Error Runtime Operations) doctrine enforcement.

  Detects runtime error patterns: bare rescue, String.to_atom,
  unsafe binary_to_term, silenced errors, Process.exit.

  ## Opt-out markers

  Three escape hatches, in increasing scope:

  1. **Line-scoped marker** — annotate a single intentional violation.
     Place `# ZERO:<CHECK>_OK` (e.g. `# ZERO:BARE_RESCUE_OK`) on the
     violation line itself or within 3 lines on either side. Use this
     for documented defensive boundaries.

         rescue
           # ZERO:BARE_RESCUE_OK - defensive ETS write, best-effort
           _ -> :ok

     Doctrine-language aliases are honored too:
     `# ZERO:RESCUE_OK` ≡ `# ZERO:BARE_RESCUE_OK`,
     `# ZERO:STRING_TO_ATOM_OK` ≡ `# ZERO:TO_ATOM_OK`,
     `# ZERO:SILENCED_ERROR_OK` ≡ `# ZERO:SILENCE_OK`,
     `# ZERO:BINARY_TO_TERM_OK` ≡ `# ZERO:BINARY_TERM_OK`,
     `# ZERO:RAISE_OK` ≡ `# ZERO:BARE_RAISE_OK`.

  2. **File pillar exemption** — `# ZERO:EXEMPT` anywhere in the file
     skips the entire ZERO pillar for that file. Reserve for enforcement
     infrastructure or test fixtures with intentional anti-patterns.

  3. **Path exclusion** — see `Helpers.@excluded_path_segments`.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  # Marker aliases — translate documented short-form tags to the canonical
  # marker tied to each check. Why: developers naturally write `# ZERO:RESCUE_OK`
  # (the doctrine-language form) but the @checks table uses the violation-type
  # form (e.g. `ZERO:BARE_RESCUE_OK`). Without this map the short forms —
  # already present in 20+ lib files — are silently ignored.
  @marker_aliases %{
    "ZERO:BARE_RESCUE_OK" => ["ZERO:RESCUE_OK"],
    "ZERO:TO_ATOM_OK" => ["ZERO:STRING_TO_ATOM_OK"],
    "ZERO:SILENCE_OK" => ["ZERO:SILENCED_ERROR_OK", "ZERO:SILENCED_OK"],
    "ZERO:BINARY_TERM_OK" => ["ZERO:BINARY_TO_TERM_OK"],
    "ZERO:BARE_RAISE_OK" => ["ZERO:RAISE_OK"],
    "ZERO:PORT_ENV_OK" => ["ZERO:PORT_OPEN_ENV_OK"]
  }

  @checks [
    {:bare_rescue, ~r/rescue\s*$|rescue\s+_\s*->/, "BARE_RESCUE",
     "Bare rescue without specific exception. Use 'rescue e in [SpecificError] ->'",
     "ZERO:BARE_RESCUE_OK"},
    {:catch_exit, ~r/catch\s+:exit/, "CATCH_EXIT",
     "catch :exit detected. Handle exit reasons explicitly or use supervision trees.",
     "ZERO:CATCH_EXIT_OK"},
    {:silenced_error, ~r/rescue.*->.*(:ok|nil|:error)\s*$/, "SILENCED_ERROR",
     "Error silenced in rescue. Log or propagate errors explicitly.", "ZERO:SILENCE_OK"},
    {:process_exit, ~r/Process\.exit\(/, "PROCESS_EXIT",
     "Process.exit/2 detected. Prefer GenServer.stop/1 or supervision.", "ZERO:PROCESS_EXIT_OK"},
    {:string_to_atom, ~r/String\.to_atom\(/, "STRING_TO_ATOM",
     "String.to_atom/1 (atom table exhaustion). Use String.to_existing_atom/1.",
     "ZERO:TO_ATOM_OK"},
    {:bare_raise, ~r/raise\s+"[^"]*"\s*$/, "BARE_RAISE",
     "raise with bare string. Define structured exceptions (defexception).",
     "ZERO:BARE_RAISE_OK"},
    {:unsafe_binary, ~r/:erlang\.binary_to_term\(/, "UNSAFE_DESERIALIZE",
     ":erlang.binary_to_term without [:safe]. Use :erlang.binary_to_term(data, [:safe]).",
     "ZERO:BINARY_TERM_OK"},
    {:port_env_binary, ~r/env:\s*\[?\s*\{\s*"[^"]+"\s*,/, "PORT_ENV_BINARY",
     "Port.open env tuples must be charlists, not binaries. " <>
       "Use {to_charlist(k), to_charlist(v)} per Erlang spec — passing binaries " <>
       "triggers 'invalid option in list' from erts_internal:open_port (see commit c6ce663665).",
     "ZERO:PORT_ENV_OK"}
  ]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, opts) do
    full_content = Helpers.read_file(file)

    if Helpers.exempt?(full_content, file, :zero) do
      []
    else
      if Helpers.comment_only_changes?(file, opts) do
        []
      else
        # In --changed mode only newly-added lines are scanned, so pre-existing
        # violations in untouched code are not reported. The line numbers stay
        # absolute, which is what lets the checks below look at the real
        # neighbouring line and lets markers resolve against the real file.
        scan_lines = Helpers.scannable_lines(file, opts)

        # Same source as the scanned lines: in --changed mode the positions come
        # from the index, so the clause lookahead and marker scoping must read the
        # index too or they land on the wrong lines under partial staging.
        file_lines =
          if opts[:changed] do
            file |> Helpers.staged_content() |> String.split("\n")
          else
            String.split(full_content, "\n")
          end

        Enum.flat_map(@checks, fn {_id, pattern, check_name, message, marker} ->
          check_pattern(file, file_lines, scan_lines, pattern, check_name, message, marker)
        end)
      end
    end
  end

  defp check_pattern(file, file_lines, scan_lines, pattern, check_name, message, marker) do
    matches = Enum.filter(scan_lines, fn {_line, text} -> Regex.match?(pattern, text) end)

    # Special case: unsafe_binary - skip if [:safe] is present on same line
    matches =
      if check_name == "UNSAFE_DESERIALIZE" do
        Enum.reject(matches, fn {_line, text} ->
          String.contains?(text, "[:safe]")
        end)
      else
        matches
      end

    # Filter BARE_RESCUE false positives. Three typed-rescue patterns are
    # legitimate Elixir but produce a `rescue` token followed by a clause
    # head on the next line — the AST checker recognises them, the regex
    # path needs an explicit allowlist:
    #
    #   1. `_e in [Foo, Bar]` — typed var with bracketed exception list
    #   2. `Foo ->`           — bare module name (no var, single exception)
    #   3. `_e in Foo.Bar`    — typed var with single qualified module
    #                            (e.g. `_e in Plug.Parsers.ParseError`)
    #
    # Pattern 3 was missing for >55 sites platform-wide before this filter
    # was extended; canonical example is sparkline's safe_parsers.ex:21.
    #
    # The clause is looked up in the FILE, not in the scanned subset. In
    # --changed mode the subset holds only added lines, so "the next line" there
    # is whatever the next hunk happens to add — a correctly typed rescue whose
    # clause line was not itself modified got reported as bare. Blank lines and
    # comments between `rescue` and its clause are skipped for the same reason:
    # documenting why a rescue is typed must not make it look untyped.
    lines_list = file_lines

    matches =
      if check_name == "BARE_RESCUE" do
        Enum.reject(matches, fn {line_num, _text} ->
          typed_rescue_clause?(lines_list, line_num)
        end)
      else
        matches
      end

    # Line-scoped marker opt-out: any canonical or aliased marker on the
    # violation line or up to 3 lines above suppresses the violation.
    primary_marker = "# #{marker}"

    aliased_markers =
      @marker_aliases
      |> Map.get(marker, [])
      |> Enum.map(&"# #{&1}")

    all_markers = [primary_marker | aliased_markers]

    matches =
      Enum.reject(matches, fn {line_num, _text} ->
        Enum.any?(all_markers, fn m ->
          Helpers.line_scoped_skip?(lines_list, line_num, m)
        end)
      end)

    Enum.map(matches, fn {line, _text} ->
      Helpers.violation(file, check_name, message, :zero, line)
    end)
  end

  # Does the rescue at `line_num` (1-based) have a typed clause?
  #
  # `rescue` on its own line is ordinary Elixir — the clause sits on the next
  # meaningful line. Blank lines and comments are skipped so that explaining a
  # rescue does not turn it into a violation.
  @spec typed_rescue_clause?([String.t()], pos_integer()) :: boolean()
  defp typed_rescue_clause?(lines, line_num) do
    lines
    # `line_num` is 1-based, so this drops everything up to and including it.
    |> Enum.drop(line_num)
    |> Enum.drop_while(&skippable_line?/1)
    |> case do
      [] -> false
      [clause | _] -> typed_clause?(clause)
    end
  end

  @spec skippable_line?(String.t()) :: boolean()
  defp skippable_line?(line) do
    trimmed = String.trim(line)
    trimmed == "" or String.starts_with?(trimmed, "#")
  end

  @spec typed_clause?(String.t()) :: boolean()
  defp typed_clause?(clause) do
    # `e in [Foo, Bar]` — typed var with a bracketed exception list
    # `Foo ->` — a bare module name, one exception, no binding
    # `e in Foo.Bar` — typed var with a single qualified module
    Regex.match?(~r/^\s*\w+\s+in\s+\[/, clause) or
      Regex.match?(~r/^\s*[A-Z]\w*(\.\w+)*\s*->/, clause) or
      Regex.match?(~r/^\s*\w+\s+in\s+[A-Z]\w*(\.\w+)*/, clause)
  end
end
