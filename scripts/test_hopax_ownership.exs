#!/usr/bin/env elixir

# Test script for HOPAX ownership calculation
# ICO: 60779713 should show 100% ownership

IO.puts("=== HOPAX Ownership Test ===")
IO.puts("Testing ICO: 60779713")

# Test the vetting function directly
ico = "60779713"

try do
  result = PrismaticCer.vet_supplier(ico, depth: :comprehensive)

  IO.puts("\n=== VETTING RESULT ===")
  IO.inspect(result, label: "Full result", limit: :infinity)

  case result do
    {:ok, %{beneficial_owners: owners}} ->
      IO.puts("\n=== BENEFICIAL OWNERS ===")
      Enum.each(owners, fn owner ->
        IO.puts("Owner: #{owner.name} - #{owner.ownership_pct}%")
      end)

      total_ownership = Enum.reduce(owners, 0.0, fn owner, acc ->
        acc + (owner.ownership_pct || 0.0)
      end)

      IO.puts("\nTotal ownership: #{total_ownership}%")

      if total_ownership == 100.0 do
        IO.puts("✅ CORRECT: 100% ownership")
      else
        IO.puts("❌ INCORRECT: Expected 100%, got #{total_ownership}%")
      end

    {:error, error} ->
      IO.puts("❌ ERROR: #{inspect(error)}")

    other ->
      IO.puts("❌ UNEXPECTED RESULT: #{inspect(other)}")
  end

rescue
  error ->
    IO.puts("❌ EXCEPTION: #{inspect(error)}")
end