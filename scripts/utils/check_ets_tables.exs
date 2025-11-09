# Script to check ETS tables for investigation history
IO.puts("=== ETS Tables Investigation ===")

# Check if investigation_history table exists
case :ets.whereis(:investigation_history) do
  :undefined ->
    IO.puts("❌ :investigation_history table does not exist")
  table_id ->
    IO.puts("✅ :investigation_history table exists with ID: #{inspect(table_id)}")

    # Get all entries
    entries = :ets.tab2list(:investigation_history)
    IO.puts("📊 Number of entries: #{length(entries)}")

    if length(entries) > 0 do
      IO.puts("\n📋 Entries:")
      Enum.each(entries, fn {id, investigation} ->
        IO.puts("  - ID: #{id}")
        IO.puts("    Subject: #{investigation.subject}")
        IO.puts("    Completed: #{investigation.completed_at}")
        IO.puts("    Recommendation: #{investigation.summary["recommendation"]}")
        IO.puts("")
      end)
    else
      IO.puts("📭 No entries found in investigation_history table")
    end
end

# Check if investigation_results table exists
case :ets.whereis(:investigation_results) do
  :undefined ->
    IO.puts("❌ :investigation_results table does not exist")
  table_id ->
    IO.puts("✅ :investigation_results table exists with ID: #{inspect(table_id)}")

    # Get all entries
    entries = :ets.tab2list(:investigation_results)
    IO.puts("📊 Number of entries: #{length(entries)}")

    if length(entries) > 0 do
      IO.puts("\n📋 Results Entries:")
      Enum.each(entries, fn {id, results} ->
        IO.puts("  - ID: #{id}")
        IO.puts("    Subject: #{Map.get(results, :subject, "Unknown")}")
        IO.puts("    Recommendation: #{Map.get(results, :recommendation, "Unknown")}")
        IO.puts("")
      end)
    else
      IO.puts("📭 No entries found in investigation_results table")
    end
end

# List all ETS tables to see what's available
IO.puts("\n🔍 All ETS tables:")
:ets.all()
|> Enum.each(fn table ->
  info = :ets.info(table)
  name = Keyword.get(info, :name, table)
  size = Keyword.get(info, :size, 0)
  IO.puts("  - #{inspect(name)} (#{size} entries)")
end)
