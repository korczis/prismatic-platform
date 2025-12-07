#!/usr/bin/env elixir

# Run with: mix run scripts/test_vet_modal_issue.exs

defmodule VetModalDebug do
  require Logger

  def investigate do
    vetting_id = "VET-20251207-019781"

    IO.puts """
    ====================================================
    VET-20251207-019781 Production Bug Investigation
    ====================================================

    Checking for case: #{vetting_id}
    """

    # Test 1: Check if the VET exists
    IO.puts("\n1. Checking if VET exists in system...")
    case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
      {:ok, result} ->
        IO.puts("   ✅ FOUND - VET exists!")
        IO.puts("   - Company: #{result.company_name}")
        IO.puts("   - ICO: #{result.ico}")
        IO.puts("   - Risk Level: #{result.risk_level}")
        IO.puts("   - Data size: #{:erlang.byte_size(:erlang.term_to_binary(result))} bytes")

      {:error, :not_found} ->
        IO.puts("   ❌ NOT FOUND - VET does not exist in database")
        check_recent_vettings()

      {:error, :timeout} ->
        IO.puts("   ⏱️  TIMEOUT - Data retrieval took too long (>15s)")
        IO.puts("   This is likely the issue the user is seeing!")

      {:error, reason} ->
        IO.puts("   ❌ ERROR: #{inspect(reason)}")
    end

    # Test 2: Measure timing with progressively longer timeouts
    IO.puts("\n2. Testing retrieval timing...")
    test_with_timeout(vetting_id, 5_000, "5 seconds")
    test_with_timeout(vetting_id, 15_000, "15 seconds (current)")
    test_with_timeout(vetting_id, 30_000, "30 seconds")
  end

  defp test_with_timeout(vetting_id, timeout, label) do
    start = System.monotonic_time()

    task = Task.async(fn ->
      PrismaticCer.Schema.VettingResult.get(vetting_id)
    end)

    try do
      result = Task.await(task, timeout)
      elapsed = System.convert_time_unit(System.monotonic_time() - start, :native, :millisecond)

      if result do
        IO.puts("   ✅ #{label}: Retrieved in #{elapsed}ms")
      else
        IO.puts("   ❌ #{label}: Not found")
      end
    catch
      :exit, {:timeout, _} ->
        IO.puts("   ⏱️  #{label}: TIMEOUT")
    end
  end

  defp check_recent_vettings do
    IO.puts("\n3. Checking for recent VET cases (might be typo in ID)...")

    recent = PrismaticCer.Schema.VettingResult.list_recent(limit: 100)

    # Check today's vettings
    today_vets = Enum.filter(recent, fn v ->
      String.starts_with?(v.id, "VET-20251207-")
    end)

    if length(today_vets) > 0 do
      IO.puts("   Found #{length(today_vets)} VET cases from 2025-12-07:")
      Enum.take(today_vets, 5) |> Enum.each(fn v ->
        IO.puts("   - #{v.id} (#{v.ico} - #{v.company_name || "N/A"})")
      end)

      # Check for similar ID pattern
      similar = Enum.find(today_vets, fn v ->
        String.contains?(v.id, "019781") or
        String.contains?(v.id, "01978") or
        String.contains?(v.id, "19781")
      end)

      if similar do
        IO.puts("\n   🔍 POSSIBLE MATCH FOUND:")
        IO.puts("   - #{similar.id} (might be the correct ID?)")
      end
    else
      IO.puts("   No VET cases found from today (2025-12-07)")
    end

    # Check yesterday's vettings
    yesterday_vets = Enum.filter(recent, fn v ->
      String.starts_with?(v.id, "VET-20251206-")
    end)

    if length(yesterday_vets) > 0 do
      IO.puts("\n   Yesterday (2025-12-06) had #{length(yesterday_vets)} VET cases")
      IO.puts("   Including known working case: VET-20251206-892601")
    end
  end
end

VetModalDebug.investigate()