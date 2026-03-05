defmodule Credo.Check.Warning.RandInProduction do
  @moduledoc """
  Detects usage of :rand module functions which introduce non-determinism.

  ## Rationale

  Based on NMND (No Mercy, No Doubts) doctrine enforcement, :rand module functions
  introduce non-deterministic behavior that can make debugging difficult,
  testing inconsistent, and behavior unpredictable in production systems.

  ## Historical Context

  - NMND optimized scanner: Various lines warn on :rand usage patterns
  - Production issues: Non-reproducible bugs due to random number generation
  - Testing failures: Flaky tests due to non-deterministic behavior
  - Security concerns: Weak randomness for cryptographic operations

  ## Safe Alternatives

  - Use :crypto.strong_rand_bytes/1 for cryptographic randomness
  - Hash-based pseudo-random generation using deterministic input
  - Seeded random generators with explicit seed management
  - Deterministic algorithms for non-security-critical use cases
  - ExUnit.Case with async: false for consistent test ordering

  ## Example

      # Bad
      def generate_id() do
        :rand.uniform(1000000)  # ❌ Non-deterministic
      end

      def pick_random_item(items) do
        index = :rand.uniform(length(items)) - 1
        Enum.at(items, index)  # ❌ Non-deterministic selection
      end

      # Good - Hash-based deterministic generation
      def generate_id(user_id, timestamp) do
        hash = :crypto.hash(:sha256, "\#{user_id}:\#{timestamp}")
        :binary.decode_unsigned(binary_part(hash, 0, 8))  # ✅ Deterministic
      end

      # Good - Seeded for controllable randomness
      def pick_random_item(items, seed \\ nil) do
        if seed do
          :rand.seed(:exsss, {seed, seed, seed})
        end
        index = :rand.uniform(length(items)) - 1
        Enum.at(items, index)  # ✅ Controllable randomness
      end

      # Good - Cryptographically secure
      def generate_secure_token() do
        :crypto.strong_rand_bytes(32)
        |> Base.encode64()  # ✅ Cryptographically secure
      end

      # Good - Deterministic for business logic
      def select_worker(workers, task_id) do
        hash = :erlang.phash2(task_id)
        index = rem(hash, length(workers))
        Enum.at(workers, index)  # ✅ Deterministic distribution
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_test_files: true,
    exclude_seed_files: true,
    exclude_config_files: true
  ]

  use Credo.Check,
    category: :warning,
    base_priority: :high,
    exit_status: 2

  alias Credo.Check.Params
  alias Credo.IssueMeta

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    exclude_seed_files = Params.get(params, :exclude_seed_files, @default_params)
    exclude_config_files = Params.get(params, :exclude_config_files, @default_params)

    if should_check?(
         source_file.filename,
         exclude_test_files,
         exclude_seed_files,
         exclude_config_files
       ) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_test_files, exclude_seed_files, exclude_config_files) do
    # Skip test files if configured
    is_test_file =
      String.ends_with?(filename, "_test.exs") or
        String.contains?(filename, "/test/")

    # Skip seed files that may legitimately use random data
    is_seed_file =
      String.contains?(filename, "seed") or
        String.contains?(filename, "factory") or
        String.contains?(filename, "fixture")

    # Skip config files that might have randomness for development
    is_config_file =
      String.contains?(filename, "/config/") or
        (String.ends_with?(filename, ".exs") and String.contains?(filename, "config"))

    cond do
      exclude_test_files and is_test_file -> false
      exclude_seed_files and is_seed_file -> false
      exclude_config_files and is_config_file -> false
      true -> true
    end
  end

  # Match :rand.uniform()
  defp traverse({{:., meta, [:rand, :uniform]}, _, []} = ast, issues, issue_meta) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, ":rand.uniform") | issues]}
  end

  # Match :rand.uniform(n)
  defp traverse({{:., meta, [:rand, :uniform]}, _, [_n]} = ast, issues, issue_meta) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, ":rand.uniform") | issues]}
  end

  # Match :rand.normal()
  defp traverse({{:., meta, [:rand, :normal]}, _, []} = ast, issues, issue_meta) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, ":rand.normal") | issues]}
  end

  # Match :rand.normal(mean, variance)
  defp traverse({{:., meta, [:rand, :normal]}, _, [_mean, _variance]} = ast, issues, issue_meta) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, ":rand.normal") | issues]}
  end

  # Match other :rand functions
  defp traverse({{:., meta, [:rand, function]}, _, _args} = ast, issues, issue_meta)
       when is_atom(function) do
    line_no = extract_line_number(meta)
    {ast, [issue_for(issue_meta, line_no, ":rand.#{function}") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp extract_line_number(meta) do
    case meta do
      %{line: line} -> line
      meta when is_list(meta) -> Keyword.get(meta, :line)
      _ -> 1
    end
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} introduces non-determinism. Use :crypto for security or seeded generators for testing.",
      trigger: trigger,
      line_no: line_no,
      severity: :high
    )
  end
end
