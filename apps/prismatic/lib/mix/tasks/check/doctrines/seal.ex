# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Seal do
  @moduledoc """
  SEAL (Security Enforcement Absolute Lock) doctrine enforcement.

  Version 3.0.0 — 17 security checks covering OWASP Top 10 for Elixir/Phoenix.

  ## Check Categories

  ### Injection (OWASP A03)
  - `SQL_INJECTION` — String interpolation in SQL queries or Ecto fragments
  - `CODE_INJECTION` — Dynamic code evaluation via Code.eval_*/compile_string
  - `COMMAND_INJECTION` — OS command execution with interpolated user input

  ### Broken Access Control (OWASP A01)
  - `OPEN_REDIRECT` — Redirect using user-supplied URL without validation
  - `PATH_TRAVERSAL` — File operations with unsanitized user-controlled paths
  - `MASS_ASSIGNMENT` — Passing raw conn.params directly to Ecto changeset

  ### Sensitive Data Exposure (OWASP A02)
  - `HARDCODED_SECRET` — Credentials, API keys, tokens hardcoded in source
  - `LOG_SENSITIVE` — Passwords, tokens, secrets written to log output
  - `IO_INSPECT_PROD` — Debug output (IO.inspect/dbg) left in production code

  ### Cryptographic Failures (OWASP A02)
  - `TIMING_ATTACK` — Secret/token compared with `==` instead of constant-time compare
  - `WEAK_CRYPTO` — MD5/SHA-1 used for password hashing or token generation
  - `INSECURE_RANDOM` — `:rand.uniform` for security-sensitive values

  ### Insecure Deserialization (OWASP A08)
  - `UNSAFE_DESERIALIZATION` — `:erlang.binary_to_term` without `:safe` option
  - `UNSAFE_INPUT` — User params piped directly to File/System/Code/:os
  - `JSON_ATOM_KEYS` — `Jason.decode` with `keys: :atoms` on untrusted input

  ### Security Misconfiguration (OWASP A05)
  - `SSRF` — HTTP requests using user-controlled URLs without allowlist validation
  - `PERMISSIVE_CORS` — Wildcard `*` in Access-Control-Allow-Origin header

  ## Bypass Markers

  Three escape hatches, in increasing scope:

  1. **Line-scoped marker** — `# SEAL:<MARKER>` within ±3 lines of a violation
     suppresses just that violation. Granular per-occurrence opt-out.
  2. **File-scoped per-check marker** — `# SEAL:<MARKER>` anywhere in the file
     suppresses every match of that check inside the file. Use for SDK templates
     or fixtures that legitimately contain the pattern in many places.
  3. **File pillar exemption** — `# SEAL:EXEMPT` skips the whole SEAL pillar
     for the file. Reserve for test fixtures with intentional anti-patterns.

  Marker aliases let the doctrine-language short forms developers tend to write
  (`SEAL:HARDCODED_OK`, `SEAL:CODE_EVAL_OK`) work alongside the canonical
  check name (`HARDCODED_SECRET`, `CODE_INJECTION`).
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  # Marker aliases — translate documented short-form tags to the canonical
  # marker tied to each check. Why: developers naturally write `# SEAL:HARDCODED_OK`
  # (the doctrine-language form) but several @checks markers use a different shape
  # (e.g. `SEAL:RAW_SQL_OK` for SQL_INJECTION). Without this map the natural forms
  # are silently ignored.
  @marker_aliases %{
    "SEAL:RAW_SQL_OK" => ["SEAL:SQL_INJECTION_OK"],
    "SEAL:CODE_EVAL_OK" => ["SEAL:CODE_INJECTION_OK"],
    "SEAL:SYSTEM_CMD_OK" => ["SEAL:COMMAND_INJECTION_OK"],
    "SEAL:DESERIALIZE_OK" => ["SEAL:UNSAFE_DESERIALIZATION_OK", "SEAL:BINARY_TO_TERM_OK"],
    "SEAL:MASS_ASSIGN_OK" => ["SEAL:MASS_ASSIGNMENT_OK"],
    "SEAL:TIMING_OK" => ["SEAL:TIMING_ATTACK_OK"],
    "SEAL:CORS_OK" => ["SEAL:PERMISSIVE_CORS_OK"],
    "SEAL:HARDCODED_OK" => ["SEAL:HARDCODED_SECRET_OK"]
  }

  # --- Core injection checks (OWASP A03) ---
  @checks [
    {:sql_injection, ~r/Repo\.query.*".*#\{|fragment\(".*#\{|Ecto\.Adapters\.SQL\.query.*".*#\{/,
     "SQL_INJECTION",
     "String interpolation in SQL query. Use parameterized: fragment(\"?\", ^value).",
     "SEAL:RAW_SQL_OK"},
    # ADR-0111 decision 3 names the primitives that load code into the running VM.
    # This pattern used to match only the four Code.eval*/compile_string forms, so a
    # new `:code.load_binary/3` call site - the exact capability the ADR gates - passed
    # this check clean. Verified by negative control: a file containing all five of the
    # loader forms below produced zero violations before this line was widened.
    # Function captures (`&Code.eval_string/1`) hand the same primitive to other code,
    # so the explicit `&` capture form is matched too; a bare `Code.eval_string/1` in
    # prose is not, which keeps doc and comment mentions out of the report.
    {:code_eval,
     ~r/Code\.(eval_string|eval_quoted|eval_quoted_with_env|eval_file|compile_string|compile_quoted|compile_file|require_file)\(|:code\.(load_binary|load_file|load_abs)\(|(?<![\w.])Module\.create\(|&(Code\.(eval_string|eval_quoted|eval_quoted_with_env|eval_file|compile_string|compile_quoted|compile_file|require_file)|:code\.(load_binary|load_file|load_abs)|Module\.create)\/\d/,
     "CODE_INJECTION",
     "Runtime code loading detected (code injection risk). Gate it behind a refusable " <>
       "authority check, or keep it unreachable from a supervised process (ADR-0111).",
     "SEAL:CODE_EVAL_OK"},
    {:command_injection, ~r/(System\.cmd|:os\.cmd)\(.*#\{/, "COMMAND_INJECTION",
     "System.cmd with interpolated input. Use explicit arg list.", "SEAL:SYSTEM_CMD_OK"},
    {:open_redirect, ~r/redirect\(.*conn\.params\[|redirect\(.*params\["/, "OPEN_REDIRECT",
     "Redirect using user-supplied URL. Validate against allowed paths.", "SEAL:REDIRECT_OK"},
    # --- v2.0 checks (Broken Access Control) ---
    {:path_traversal,
     ~r/File\.(read|write|read!|write!|stream!|rm|rm!|cp|cp!|mkdir|mkdir_p)\(.*#\{.*params|File\.(read|write|read!|write!|stream!|rm|rm!|cp|cp!|mkdir|mkdir_p)\(.*conn\./,
     "PATH_TRAVERSAL",
     "File operation with user-controlled path. Validate and sandbox path first.",
     "SEAL:PATH_TRAVERSAL_OK"},
    # The negative lookahead must inspect the ARGUMENTS, not the text after the
    # closing paren: the old form `\([^)]*\)\s*(?!.*\[:safe\])` consumed
    # `[:safe]` inside the parens and then looked for it beyond them, flagging
    # every correctly-safe call. Assert the option is absent from the argument
    # list itself before consuming it.
    {:unsafe_deserialization, ~r/:erlang\.binary_to_term\((?![^)]*\[:safe\])[^)]*\)/,
     "UNSAFE_DESERIALIZATION",
     ":erlang.binary_to_term without :safe option. Use :erlang.binary_to_term(data, [:safe]).",
     "SEAL:DESERIALIZE_OK"},
    {:mass_assignment, ~r/changeset\(.*conn\.params|changeset\(.*params\[|cast\(.*conn\.params/,
     "MASS_ASSIGNMENT",
     "Raw conn.params passed to changeset. Filter with Map.take/2 or dedicated params module.",
     "SEAL:MASS_ASSIGN_OK"},
    {:insecure_random, ~r/:rand\.(uniform|bytes)\(|:crypto\.rand_bytes\(/, "INSECURE_RANDOM",
     "Insecure PRNG for security context. Use :crypto.strong_rand_bytes/1 or Enum.random/1.",
     "SEAL:INSECURE_RANDOM_OK"},
    {:ssrf,
     ~r/(HTTPoison|Finch|Req|Tesla)\.(get|post|put|patch|delete|request|build)\(.*#\{.*params|HTTPoison\.(get|post)\(.*conn\./,
     "SSRF", "HTTP request with user-controlled URL (SSRF risk). Validate against URL allowlist.",
     "SEAL:SSRF_OK"},
    # --- v3.0 checks (STEROIDS) ---
    {:timing_attack,
     ~r/(token|secret|password|api_key|webhook_secret|admin_token)\s*==\s*[^=]|==\s*(token|secret|password|api_key|webhook_secret|admin_token)/,
     "TIMING_ATTACK",
     "Secret compared with == (timing attack). Use Plug.Crypto.secure_compare/2.",
     "SEAL:TIMING_OK"},
    {:io_inspect_prod, ~r/IO\.inspect\(|dbg\(/, "IO_INSPECT_PROD",
     "IO.inspect/dbg in production code. Remove debug output before committing.",
     "SEAL:IO_INSPECT_OK"},
    {:json_atom_keys, ~r/Jason\.decode.*keys:\s*:atoms/, "JSON_ATOM_KEYS",
     "Jason.decode with keys: :atoms on potentially untrusted input. Atoms are not GC'd. Use keys: :strings.",
     "SEAL:ATOM_KEYS_OK"},
    {:permissive_cors,
     ~r/access-control-allow-origin.*"\*"|put_resp_header.*"access-control-allow-origin".*"\*"/,
     "PERMISSIVE_CORS", "CORS wildcard (*) allows any origin. Use explicit origin allowlist.",
     "SEAL:CORS_OK"},
    {:weak_crypto_password,
     ~r/:crypto\.hash\(:md5.*password|:crypto\.hash\(:sha[^2].*password|:crypto\.hash\(:md5.*token|Comeonin\.Bcrypt.*rounds:\s*[1-9][^0-9]/,
     "WEAK_CRYPTO",
     "Weak hash for security-sensitive value. Use Bcrypt/Argon2 for passwords, SHA-256+ for tokens.",
     "SEAL:WEAK_CRYPTO_OK"}
  ]

  # --- Sensitive data patterns ---
  @secret_pattern ~r/(password|secret|api_key|token|credential|private_key|signing_key)\s*[:=]\s*"[^"]{8,}/i
  @log_sensitive ~r/Logger\.(info|debug|warn|warning|error)\(.*(?:password|secret|token|api_key|private_key|credential)/i

  @doc """
  Run all SEAL checks against the given files.

  Returns `:ok` if no violations found, or `{:violations, list}` with details.

  ## Options

  - `:changed` — Only scan newly-added lines (git diff), avoids false positives
    from pre-existing code. Default: `false`.
  """
  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  @spec check_file(String.t(), keyword()) :: [Helpers.violation()]
  defp check_file(file, opts) do
    full_content = Helpers.read_file(file)

    if Helpers.exempt?(full_content, file, :seal) or Helpers.comment_only_changes?(file, opts) do
      []
    else
      # Scan the whole source, then report only the lines this commit touches
      # (see the tail of this function). Narrowing the *input* instead would
      # renumber every line to its position in the added-line stream, which both
      # misreports locations and makes `reject_marked/3` resolve `# SEAL:*_OK`
      # markers against unrelated lines.
      scan_content = Helpers.scan_source(file, opts)
      lines_list = String.split(scan_content, "\n")

      pattern_violations =
        Enum.flat_map(@checks, fn {_id, pattern, check_name, message, marker} ->
          if file_marker_present?(full_content, marker) do
            []
          else
            scan_content
            |> Helpers.scan_lines(pattern)
            |> reject_marked(lines_list, marker)
            |> Enum.map(fn {line, _} ->
              Helpers.violation(file, check_name, message, :seal, line)
            end)
          end
        end)

      secret_violations =
        if file_marker_present?(full_content, "SEAL:HARDCODED_OK") do
          []
        else
          scan_content
          |> Helpers.scan_lines(@secret_pattern)
          |> reject_marked(lines_list, "SEAL:HARDCODED_OK")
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
        if file_marker_present?(full_content, "SEAL:LOG_SENSITIVE_OK") do
          []
        else
          scan_content
          |> Helpers.scan_lines(@log_sensitive)
          |> reject_marked(lines_list, "SEAL:LOG_SENSITIVE_OK")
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

      (pattern_violations ++ secret_violations ++ log_violations)
      |> Helpers.only_changed_lines(file, opts)
    end
  end

  # File-scope marker presence — canonical name only, by design.
  # Aliases are deliberately line-scope only: a developer who writes the
  # violation-type form (e.g. `# SEAL:SQL_INJECTION_OK`) on a single line
  # gets per-occurrence opt-out, not whole-file exemption. The canonical
  # form (`# SEAL:RAW_SQL_OK`) remains the broad escape hatch — preserves
  # legacy behaviour for files that already place it at file head.
  @spec file_marker_present?(String.t(), String.t()) :: boolean()
  defp file_marker_present?(full_content, marker) do
    Helpers.has_marker?(full_content, "# #{marker}")
  end

  # Filters scan-line matches against the canonical marker plus any short-form
  # aliases. A marker comment within ±3 lines of the violation suppresses it.
  @spec reject_marked([{non_neg_integer(), String.t()}], [String.t()], String.t()) ::
          [{non_neg_integer(), String.t()}]
  defp reject_marked(matches, lines_list, marker) do
    aliases = Map.get(@marker_aliases, marker, [])
    all_markers = Enum.map([marker | aliases], &"# #{&1}")

    Enum.reject(matches, fn {line_num, _text} ->
      Enum.any?(all_markers, &Helpers.line_scoped_skip?(lines_list, line_num, &1))
    end)
  end
end
