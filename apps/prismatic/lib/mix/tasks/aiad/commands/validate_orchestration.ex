defmodule Mix.Tasks.Aiad.Commands.ValidateOrchestration do
  @moduledoc """
  Validates that AIAD slash commands which declare multi-agent orchestration
  intent contain an executable fanout directive in their prompt body.

  Specification: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md`.
  Snippet template: `.aiad/protocols/FANOUT_DIRECTIVE.snippet.md`.

  ## Usage

      mix aiad.commands.validate_orchestration            # validate; exit 1 on violations
      mix aiad.commands.validate_orchestration --apply    # auto-inject missing blocks
      mix aiad.commands.validate_orchestration --json     # machine-readable output
      mix aiad.commands.validate_orchestration --only auto,orchestrate
      mix aiad.commands.validate_orchestration --paths ".aiad/commands/auto.cmd.md"

  ## Exit codes

    * `0` — all eligible commands carry the fanout directive (no empty/stub files).
    * `1` — at least one violation detected.
    * `2` — internal error (filesystem unreadable, protocol files missing).

  ## Eligibility

  A command file is eligible (and therefore subject to the fanout contract) when
  any of the following appear in its metadata:

    * `agent:` (single binding)
    * `agents:` / `primary_agents:` / `supporting_agents:` / `specialist_agents:`
    * `coordination:` or pre-existing `orchestration:` field
    * `Task` listed under `allowed-tools:` / `tools:`
    * `category:` ∈ {orchestration, automation, crisis, crisis-management,
      development, quality, testing, deploy, investigate, fix, code,
      evolution, emergency}

  Eligible files MUST embed the canonical block delimited by the markers
  `<!-- ORCHESTRATION_FANOUT:BEGIN -->` and `<!-- ORCHESTRATION_FANOUT:END -->`.
  """
  use Mix.Task

  @shortdoc "Validate AIAD command orchestration fanout contract (auto-fix with --apply)"

  @aiad_commands_dir ".aiad/commands"
  @claude_commands_dir ".claude/commands"

  @block_begin "<!-- ORCHESTRATION_FANOUT:BEGIN -->"
  @block_end "<!-- ORCHESTRATION_FANOUT:END -->"
  @stub_threshold 200

  @command_defaults %{
    "orchestrate" => {4, 8},
    "orchestrate-enhanced" => {4, 8},
    "archer-supreme" => {6, 12},
    "archer-supreme-dx" => {5, 10},
    "auto" => {4, 8},
    "auto-pro" => {4, 8},
    "auto-ultimate" => {4, 8},
    "autoevolve" => {4, 8},
    "autoheal" => {3, 6},
    "code" => {3, 6},
    "fix" => {3, 6},
    "test" => {3, 6},
    "investigate" => {4, 8},
    "deploy" => {3, 6},
    "emergency" => {5, 10},
    "evolve" => {4, 8},
    "evolve-mycelialize" => {4, 8},
    "quality-enforce" => {3, 6},
    "seadf" => {4, 8},
    "mcp" => {3, 6},
    "agents" => {2, 4}
  }

  @default_min_max {3, 6}

  @eligibility_categories ~w(orchestration automation crisis crisis-management
                             development quality testing deploy investigate
                             fix code evolution emergency infrastructure
                             autonomous evolution-management)

  @force_eligible_commands ~w(orchestrate orchestrate-enhanced
                              archer-supreme archer-supreme-dx
                              auto auto-pro auto-ultimate
                              autoevolve autoheal
                              code fix test investigate deploy emergency
                              evolve evolve-mycelialize
                              quality-enforce seadf mcp agents)

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          apply: :boolean,
          json: :boolean,
          only: :string,
          paths: :string,
          verbose: :boolean,
          quiet: :boolean
        ],
        aliases: [a: :apply, j: :json, v: :verbose, q: :quiet]
      )

    root = File.cwd!()
    summary = do_run(root, opts)

    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(summary, pretty: true))
    else
      unless Keyword.get(opts, :quiet, false), do: print_human(summary)
    end

    if summary.violation_count > 0 do
      exit({:shutdown, 1})
    else
      :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Core pipeline
  # ---------------------------------------------------------------------------

  defp do_run(root, opts) do
    apply? = Keyword.get(opts, :apply, false)
    only = parse_only(Keyword.get(opts, :only))

    files =
      root
      |> list_files(opts)
      |> filter_only(only)

    results = Enum.map(files, &analyze(&1, root))

    {patched_count, results} =
      if apply? do
        patch_eligible(results)
      else
        {0, results}
      end

    violations = compute_violations(results)
    empty = Enum.filter(results, & &1.empty_or_stub?) |> Enum.map(& &1.relpath)
    divergence = detect_divergence(results)

    %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      apply: apply?,
      total: length(results),
      eligible: Enum.count(results, & &1.eligible?),
      compliant: Enum.count(results, &(&1.eligible? and &1.has_fanout?)),
      patched: patched_count,
      violations: violations,
      empty_or_stub: empty,
      divergence: divergence,
      violation_count: length(violations) + length(empty)
    }
  end

  # ---------------------------------------------------------------------------
  # File discovery
  # ---------------------------------------------------------------------------

  defp list_files(root, opts) do
    case Keyword.get(opts, :paths) do
      nil ->
        aiad = Path.wildcard(Path.join([root, @aiad_commands_dir, "*.cmd.md"]))
        claude = Path.wildcard(Path.join([root, @claude_commands_dir, "*.md"]))

        (aiad ++ claude)
        |> Enum.reject(&symlink?/1)
        |> Enum.reject(&(Path.basename(&1) |> String.starts_with?("README")))
        |> Enum.uniq()

      paths_str ->
        paths_str
        |> String.split(",", trim: true)
        |> Enum.map(&Path.expand(&1, root))
        |> Enum.filter(&File.regular?/1)
    end
  end

  defp symlink?(path) do
    case File.lstat(path) do
      {:ok, %File.Stat{type: :symlink}} -> true
      _ -> false
    end
  end

  defp parse_only(nil), do: nil

  defp parse_only(s) do
    s
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim_leading(&1, "/"))
    |> MapSet.new()
  end

  defp filter_only(files, nil), do: files

  defp filter_only(files, only) do
    Enum.filter(files, fn path ->
      MapSet.member?(only, command_name_from_path(path))
    end)
  end

  # ---------------------------------------------------------------------------
  # Analysis
  # ---------------------------------------------------------------------------

  defp analyze(path, root) do
    relpath = Path.relative_to(path, root)

    case File.read(path) do
      {:ok, content} ->
        size = byte_size(content)
        empty? = size < @stub_threshold
        meta = parse_metadata(content)
        cmd = command_name_from_path(path)
        eligible? = eligible?(meta) or cmd in @force_eligible_commands
        has_fanout? = has_fanout_block?(content)

        %{
          path: path,
          relpath: relpath,
          command: cmd,
          size: size,
          empty_or_stub?: empty?,
          metadata: meta,
          eligible?: eligible?,
          has_fanout?: has_fanout?,
          compliant?: not empty? and (not eligible? or has_fanout?),
          content: content
        }

      {:error, reason} ->
        %{
          path: path,
          relpath: relpath,
          command: command_name_from_path(path),
          size: 0,
          empty_or_stub?: true,
          metadata: %{},
          eligible?: false,
          has_fanout?: false,
          compliant?: false,
          read_error: inspect(reason),
          content: ""
        }
    end
  end

  defp command_name_from_path(path) do
    path
    |> Path.basename()
    |> String.replace_suffix(".cmd.md", "")
    |> String.replace_suffix(".md", "")
  end

  @doc """
  Parses metadata indicators relevant to orchestration eligibility from the
  raw file content. Tolerant of both YAML frontmatter and inline command-spec
  formats.
  """
  def parse_metadata(content) do
    %{
      agent:
        extract_string_field(content, "agent") ||
          extract_string_field(content, "agent_id") ||
          extract_markdown_agent(content),
      agents: present?(content, "agents"),
      primary_agents: present?(content, "primary_agents"),
      supporting_agents: present?(content, "supporting_agents"),
      specialist_agents: present?(content, "specialist_agents"),
      coordination: Regex.match?(~r/(?:^|\n|\s)coordination\s*:/i, content),
      orchestration_field: Regex.match?(~r/(?:^|\n|\s)orchestration\s*:/i, content),
      task_in_tools: task_in_tools?(content),
      category: extract_string_field(content, "category")
    }
  end

  defp extract_markdown_agent(content) do
    case Regex.run(~r/\*\*Agent\*\*\s*:\s*`([A-Za-z0-9_\-\.]+)`/, content,
           capture: :all_but_first
         ) do
      [val] -> String.trim(val)
      _ -> nil
    end
  end

  defp extract_string_field(content, key) do
    pattern =
      ~r/(?:^|\n)\s*"?#{Regex.escape(key)}"?\s*:\s*"?([A-Za-z0-9_\-\.]+)"?/

    case Regex.run(pattern, content, capture: :all_but_first) do
      [val] -> String.trim(val)
      _ -> nil
    end
  end

  defp present?(content, key) do
    Regex.match?(~r/(?:^|\n)\s*"?#{Regex.escape(key)}"?\s*:/, content)
  end

  defp task_in_tools?(content) do
    Regex.match?(
      ~r/(?:"?allowed-tools"?|"?allowed_tools"?|"?tools"?)\s*[:=]\s*[\[\"\'][^\n\]\}]*\bTask\b/i,
      content
    )
  end

  @eligibility_keys [
    :agents,
    :primary_agents,
    :supporting_agents,
    :specialist_agents,
    :coordination,
    :orchestration_field,
    :task_in_tools
  ]

  @doc "Determines if a command file is eligible for the fanout contract."
  def eligible?(meta) do
    has_agent_binding?(meta) or
      Enum.any?(@eligibility_keys, &(meta[&1] == true)) or
      eligible_category?(meta[:category])
  end

  defp has_agent_binding?(meta), do: meta[:agent] not in [nil, ""]
  defp eligible_category?(nil), do: false
  defp eligible_category?(category), do: category in @eligibility_categories

  @doc "Returns true when both fanout markers are present in the content."
  def has_fanout_block?(content) do
    String.contains?(content, @block_begin) and String.contains?(content, @block_end)
  end

  defp compute_violations(results) do
    results
    |> Enum.filter(fn r ->
      r.eligible? and not r.has_fanout? and not r.empty_or_stub?
    end)
    |> Enum.map(fn r ->
      %{
        relpath: r.relpath,
        command: r.command,
        reason: "MISSING_FANOUT_BLOCK",
        metadata_keys: indicators_present(r.metadata)
      }
    end)
  end

  @indicator_labels [
    {:agent, "agent"},
    {:agents, "agents"},
    {:primary_agents, "primary_agents"},
    {:supporting_agents, "supporting_agents"},
    {:specialist_agents, "specialist_agents"},
    {:coordination, "coordination"},
    {:orchestration_field, "orchestration"},
    {:task_in_tools, "Task-in-tools"}
  ]

  defp indicators_present(meta) do
    base =
      Enum.flat_map(@indicator_labels, fn {key, label} ->
        if meta[key], do: [label], else: []
      end)

    if eligible_category?(meta[:category]),
      do: base ++ ["category=#{meta[:category]}"],
      else: base
  end

  defp detect_divergence(results) do
    results
    |> Enum.group_by(& &1.command)
    |> Enum.flat_map(fn {cmd, items} ->
      if length(items) > 1 and Enum.all?(items, &(&1.size > 0)) and content_differs?(items) do
        [%{command: cmd, paths: Enum.map(items, & &1.relpath), reason: "DIVERGENCE_INFO"}]
      else
        []
      end
    end)
  end

  defp content_differs?(items) do
    [first | rest] = items
    a = normalize_for_diff(first.content)
    Enum.any?(rest, &(normalize_for_diff(&1.content) != a))
  end

  defp normalize_for_diff(content) do
    content
    |> String.replace(
      ~r/<!-- ORCHESTRATION_FANOUT:BEGIN -->.*?<!-- ORCHESTRATION_FANOUT:END -->/s,
      ""
    )
    |> String.replace(~r/^---\n.*?\n---\n/s, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  # ---------------------------------------------------------------------------
  # Auto-patcher
  # ---------------------------------------------------------------------------

  defp patch_eligible(results) do
    Enum.reduce(results, {0, []}, fn r, {count, acc} ->
      cond do
        r.empty_or_stub? ->
          {count, [r | acc]}

        r.eligible? and not r.has_fanout? ->
          case patch_file(r) do
            {:ok, new_content} ->
              updated = %{r | content: new_content, has_fanout?: true, compliant?: true}
              {count + 1, [updated | acc]}

            {:error, _} ->
              {count, [r | acc]}
          end

        true ->
          {count, [r | acc]}
      end
    end)
    |> then(fn {count, acc} -> {count, Enum.reverse(acc)} end)
  end

  defp patch_file(r) do
    {min, max} = Map.get(@command_defaults, r.command, @default_min_max)
    block = render_block(r.command, min, max)
    new_content = inject_block(r.content, block)

    case File.write(r.path, new_content) do
      :ok -> {:ok, new_content}
      err -> err
    end
  end

  @doc """
  Renders the canonical fanout block for a command with given min/max agents.
  Public for use by tests.
  """
  def render_block(command, min, max) do
    """

    #{@block_begin}
    ## 🤖 Orchestration Runtime Contract

    ```yaml
    orchestration:
      enabled: true
      selection: automatic
      execution: parallel
      min_agents: #{min}
      max_agents: #{max}
      require_task_fanout: true
      fallback: explicit_serial_reason_required
      protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
    ```

    **MANDATORY FIRST ACTION** (binding for `/#{command}`):

    Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (#{min}) are launched when `Task`/`Agent` is available.

    **Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
    1. Classify the mission (domain, complexity, risk).
    2. Score agents from `.aiad/agents/registry.jsonl` by:
       explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
    3. Select between #{min} and #{max} top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
    4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
    5. Synthesize the parallel results.
    6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

    **Anti-patterns (FORBIDDEN under this contract)**:
    - Sequential agent launches when tracks are independent.
    - Describing the orchestration plan in prose instead of executing it.
    - Falling back to single-agent serial work without `--serial` plus a stated reason.
    - Skipping the post-fanout quality gate run.

    #{@block_end}

    """
  end

  @doc """
  Injects the fanout block at the canonical insertion point. Idempotent:
  re-running on content that already contains the block returns the input
  unchanged.
  """
  def inject_block(content, block) do
    if has_fanout_block?(content) do
      content
    else
      cond do
        # YAML frontmatter present: insert immediately after closing ---
        match = Regex.run(~r/\A---\r?\n.*?\r?\n---\r?\n/s, content) ->
          [head] = match
          rest = String.slice(content, byte_size(head)..-1//1) || ""
          head <> "\n" <> block <> rest

        # First-heading insertion: place block before the first "# " heading
        Regex.match?(~r/^# /m, content) ->
          [before, after_] = Regex.split(~r/^# /m, content, parts: 2)
          before <> block <> "\n# " <> after_

        # No frontmatter, no heading: prepend block
        true ->
          block <> content
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Output
  # ---------------------------------------------------------------------------

  defp print_human(summary) do
    Mix.shell().info("AIAD Command Orchestration Validator")
    Mix.shell().info("=====================================")
    Mix.shell().info("Total command files scanned : #{summary.total}")
    Mix.shell().info("Eligible for fanout contract: #{summary.eligible}")
    Mix.shell().info("Compliant                   : #{summary.compliant}")
    Mix.shell().info("Patched (this run)          : #{summary.patched}")
    Mix.shell().info("Violations                  : #{length(summary.violations)}")
    Mix.shell().info("Empty/stub files            : #{length(summary.empty_or_stub)}")
    Mix.shell().info("Divergence pairs (info)     : #{length(summary.divergence)}")

    if summary.violations != [] do
      Mix.shell().info("\nMISSING FANOUT BLOCK:")

      Enum.each(summary.violations, fn v ->
        Mix.shell().info(
          "  - /#{v.command} (#{v.relpath}) — indicators: #{Enum.join(v.metadata_keys, ", ")}"
        )
      end)

      Mix.shell().info("\nFix with: mix aiad.commands.validate_orchestration --apply")
    end

    if summary.empty_or_stub != [] do
      Mix.shell().info("\nEMPTY/STUB FILES (< #{@stub_threshold} bytes):")
      Enum.each(summary.empty_or_stub, &Mix.shell().info("  - #{&1}"))
    end

    if summary.divergence != [] do
      Mix.shell().info("\nDIVERGENCE (real-file pairs differ — informational):")

      Enum.each(summary.divergence, fn d ->
        Mix.shell().info("  - /#{d.command}: #{Enum.join(d.paths, " ↔ ")}")
      end)
    end

    Mix.shell().info("")
  end
end
