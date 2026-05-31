# ResourceRegistry incremental-cache benchmark.
#
# Run from the umbrella root:
#
#     mix run apps/prismatic_claude/test/benchmarks/resource_registry_incremental_benchmark.exs
#
# Compares the steady-state incremental warm reconcile (no changes — the warm-boot path)
# against a full legacy directory scan, and reports one-shot timings for the cold build
# and a single-file-change reconcile. Uses an isolated temp corpus so it never touches the
# real .aiad/.claude resources or the production snapshot.

alias PrismaticClaude.ResourceRegistry.{Loader, Reconciler, Store, Tables}

file_count = String.to_integer(System.get_env("RR_BENCH_FILES", "500"))
root = Path.join(System.tmp_dir!(), "rr_bench_root_#{System.unique_integer([:positive])}")
store_dir = Path.join(System.tmp_dir!(), "rr_bench_store_#{System.unique_integer([:positive])}")
agents_dir = Path.join(root, "agents")
File.mkdir_p!(agents_dir)

# Build a synthetic corpus of agent files.
for i <- 1..file_count do
  body = """
  ---
  name: Agent #{i}
  domain: benchmark
  version: "1.0.0"
  ---
  # Agent #{i}

  #{String.duplicate("lorem ipsum dolor sit amet ", 20)}
  """

  File.write!(Path.join(agents_dir, "agent_#{i}.md"), body)
end

# Ensure ETS lookup tables exist (independent of application boot).
Enum.each(Tables.tables(), fn table ->
  if :ets.whereis(table) == :undefined do
    :ets.new(table, [:set, :named_table, :public, read_concurrency: true])
  end
end)

{:ok, _} = Store.init(snapshot_dir: store_dir, force_rebuild: true)
roots = [{root, :aiad}]

IO.puts("\n=== ResourceRegistry incremental benchmark — #{file_count} files ===\n")

# --- One-shot timings (cold build, single-file change) -----------------------------------

Store.clear!()
{cold_us, {:ok, cold}} = :timer.tc(fn -> Reconciler.reconcile(roots: roots) end)

IO.puts(
  "cold build (empty cache): #{Float.round(cold_us / 1000, 2)} ms — " <>
    "new=#{cold.files_new} read=#{cold.files_read}"
)

# Warm corpus is now built. Change exactly one file.
changed_path = Path.join(agents_dir, "agent_1.md")
File.write!(changed_path, "# Agent 1 CHANGED\n#{String.duplicate("z", 100)}")
File.touch!(changed_path, System.os_time(:second) + 10)

{changed_us, {:ok, changed}} = :timer.tc(fn -> Reconciler.reconcile(roots: roots) end)

IO.puts(
  "warm reconcile (1 changed): #{Float.round(changed_us / 1000, 2)} ms — " <>
    "changed=#{changed.files_changed} read=#{changed.files_read} unchanged=#{changed.files_unchanged}\n"
)

# --- Benchee comparison: steady-state repeatable operations -------------------------------
# Both jobs are idempotent/repeatable, so Benchee can sample them many times.

Benchee.run(
  %{
    "incremental warm reconcile (no changes)" => fn ->
      {:ok, _} = Reconciler.reconcile(roots: roots)
    end,
    "full legacy scan (read+parse all)" => fn ->
      {:ok, _} = Loader.scan_directory(root, :aiad)
    end
  },
  time: 3,
  warmup: 1,
  memory_time: 1,
  print: [fast_warning: false]
)

Store.close()
File.rm_rf(root)
File.rm_rf(store_dir)
