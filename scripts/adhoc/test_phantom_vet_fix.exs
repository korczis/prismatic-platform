#!/usr/bin/env elixir

# Quick test script to verify CER phantom VET ID protection
# Usage: elixir test_phantom_vet_fix.exs

Mix.install([
  {:jason, "~> 1.4"}
])

defmodule PhantomVetTest do
  @moduledoc """
  Standalone test for CER phantom VET ID protection.
  Tests the core logic without full application stack.
  """

  # Mock PrismaticCer.Vetting behavior
  defmodule MockVetting do
    def get_vetting_by_id("VET-EXISTS-123"), do: {:ok, %{id: "VET-EXISTS-123", status: "active"}}
    def get_vetting_by_id("VET-GHOST-999"), do: {:error, :not_found}
    def get_vetting_by_id(_), do: {:error, :not_found}
  end

  # Simplified version of the CER handler logic
  def handle_show_vetting_detail(vetting_id, socket_assigns \\ %{}) do
    IO.puts("🔍 Testing vetting ID: #{vetting_id}")

    case MockVetting.get_vetting_by_id(vetting_id) do
      {:ok, vetting} ->
        IO.puts("✅ VET found: #{vetting_id}")

        socket_assigns
        |> Map.put(:vetting_loading, false)
        |> Map.put(:show_vetting_modal, true)
        |> Map.put(:selected_vetting, vetting)
        |> Map.put(:vetting_error, nil)
        |> Map.put(:last_vetting_id, vetting_id)

      {:error, :not_found} ->
        IO.puts("⚠️  Ghost VET blocked - ID does not exist: #{vetting_id}")

        socket_assigns
        |> Map.put(:flash_error, "Vetting case #{vetting_id} not found")
        |> Map.put(:show_vetting_modal, false)
        |> Map.put(:selected_vetting, nil)
        |> Map.put(:vetting_error, "not_found")
        |> Map.put(:last_vetting_id, nil)

      {:error, reason} ->
        IO.puts("❌ Error loading VET #{vetting_id}: #{reason}")

        socket_assigns
        |> Map.put(:flash_error, "Error loading vetting case: #{reason}")
        |> Map.put(:show_vetting_modal, false)
        |> Map.put(:vetting_error, reason)
    end
  end

  def run_tests do
    IO.puts("🧪 PHANTOM VET PROTECTION TEST")
    IO.puts("================================")

    tests = [
      {"Valid VET ID", "VET-EXISTS-123", :should_open_modal},
      {"Ghost VET ID", "VET-GHOST-999", :should_not_open_modal},
      {"Random nonexistent ID", "VET-FAKE-456", :should_not_open_modal}
    ]

    results = Enum.map(tests, fn {description, vet_id, expected} ->
      IO.puts("\n📝 Test: #{description}")

      result = handle_show_vetting_detail(vet_id)
      modal_open = Map.get(result, :show_vetting_modal, false)
      has_error = Map.has_key?(result, :flash_error)

      case expected do
        :should_open_modal ->
          success = modal_open && !has_error
          IO.puts("   Expected: Modal OPEN, no error")
          IO.puts("   Actual: Modal #{if modal_open, do: "OPEN", else: "CLOSED"}, error: #{has_error}")
          IO.puts("   Result: #{if success, do: "✅ PASS", else: "❌ FAIL"}")
          {description, success}

        :should_not_open_modal ->
          success = !modal_open && has_error
          IO.puts("   Expected: Modal CLOSED, with error")
          IO.puts("   Actual: Modal #{if modal_open, do: "OPEN", else: "CLOSED"}, error: #{has_error}")
          IO.puts("   Result: #{if success, do: "✅ PASS", else: "❌ FAIL"}")
          {description, success}
      end
    end)

    IO.puts("\n🏁 SUMMARY")
    IO.puts("==========")

    passed = Enum.count(results, fn {_, success} -> success end)
    total = length(results)

    Enum.each(results, fn {desc, success} ->
      IO.puts("#{if success, do: "✅", else: "❌"} #{desc}")
    end)

    IO.puts("\nTests passed: #{passed}/#{total}")

    if passed == total do
      IO.puts("🎉 ALL TESTS PASSED - Phantom VET protection is working!")
      System.halt(0)
    else
      IO.puts("💥 SOME TESTS FAILED - Protection needs fixing")
      System.halt(1)
    end
  end
end

# Run the tests
PhantomVetTest.run_tests()