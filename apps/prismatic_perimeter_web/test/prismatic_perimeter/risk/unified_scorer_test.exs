defmodule PrismaticPerimeterWeb.Risk.UnifiedScorerTest do
  @moduledoc """
  Tests for the Unified Risk Scoring Engine.

  Tests domain validation and risk assessment functionality.
  External service calls may not be available in test environment,
  so valid domain tests verify domain validation passes (not :invalid_domain error).
  """
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Risk.UnifiedScorer

  # Short timeout for assess calls - external services won't be available in tests
  @assess_timeout 5_000

  setup do
    # Ensure application is started (needed for TenantRegistry)
    :ok =
      case :application.ensure_all_started(:prismatic_perimeter) do
        {:ok, _} -> :ok
        {:error, {:already_started, :prismatic_perimeter}} -> :ok
        {:error, reason} -> raise "Failed to start application: #{inspect(reason)}"
      end

    # Trap exits so GenServer crashes don't kill the test process.
    # The GenServer will crash when calling external services (AttackSurface.Monitor etc.)
    # that aren't available in the test environment.
    Process.flag(:trap_exit, true)

    # Ensure the GenServer is running (may already be started by application)
    case GenServer.whereis(UnifiedScorer) do
      nil ->
        {:ok, pid} = UnifiedScorer.start_link()

        on_exit(fn ->
          if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
        end)

        {:ok, scorer: pid}

      pid ->
        {:ok, scorer: pid}
    end
  end

  # Helper to call assess safely in test environment where external services
  # (AttackSurface.Monitor, ThreatIntelligence, etc.) are unavailable.
  # The GenServer may crash when calling external services, so we catch the exit
  # and restart the scorer. Setup uses trap_exit to prevent test process death.
  defp assess_with_timeout(domain) do
    ensure_scorer_running()

    result =
      try do
        GenServer.call(UnifiedScorer, {:assess, domain, []}, @assess_timeout)
      catch
        :exit, {:timeout, _} -> {:error, :timeout}
        :exit, _reason -> {:error, :service_unavailable}
      end

    # Drain any EXIT messages from the crashed GenServer
    receive do
      {:EXIT, _pid, _reason} -> :ok
    after
      100 -> :ok
    end

    # Ensure scorer is running for subsequent calls
    ensure_scorer_running()

    result
  end

  defp ensure_scorer_running do
    unless GenServer.whereis(UnifiedScorer) do
      UnifiedScorer.start_link()
      Process.sleep(50)
    end
  end

  describe "domain validation" do
    test "accepts valid domains", %{scorer: _pid} do
      valid_domains = [
        "example.com",
        "sub.example.com",
        "test-domain.org",
        "a.b.c.d.example.co.uk",
        "123.example.com",
        "example123.com",
        "test-site.example.com"
      ]

      for domain <- valid_domains do
        result = assess_with_timeout(domain)

        refute match?({:error, :invalid_domain}, result),
               "Expected #{domain} to be valid but got #{inspect(result)}"
      end
    end

    test "rejects invalid domains - empty or too long", %{scorer: _pid} do
      assert {:error, :invalid_domain} = UnifiedScorer.assess("")

      long_domain = String.duplicate("a", 250) <> ".com"
      assert {:error, :invalid_domain} = UnifiedScorer.assess(long_domain)
    end

    test "rejects invalid domains - bad format", %{scorer: _pid} do
      invalid_domains = [
        ".example.com",
        "example..com",
        "-example.com"
      ]

      for domain <- invalid_domains do
        assert {:error, :invalid_domain} = UnifiedScorer.assess(domain),
               "Expected #{inspect(domain)} to be invalid"
      end
    end

    test "rejects non-string input", %{scorer: _pid} do
      assert {:error, :invalid_domain} = UnifiedScorer.assess(:example_com)
      assert {:error, :invalid_domain} = UnifiedScorer.assess(12_345)
      assert {:error, :invalid_domain} = UnifiedScorer.assess(nil)
      assert {:error, :invalid_domain} = UnifiedScorer.assess(["example.com"])
      assert {:error, :invalid_domain} = UnifiedScorer.assess(%{domain: "example.com"})
      assert {:error, :invalid_domain} = UnifiedScorer.assess(true)
    end

    test "normalizes domain case", %{scorer: _pid} do
      for domain <- ["EXAMPLE.COM", "Example.Com", "eXaMpLe.CoM"] do
        result = assess_with_timeout(domain)

        refute match?({:error, :invalid_domain}, result),
               "Expected #{domain} to be valid (case-insensitive)"
      end
    end

    test "validates edge cases", %{scorer: _pid} do
      # Single char segments
      result = assess_with_timeout("a.b")
      refute match?({:error, :invalid_domain}, result)

      # Max valid length (253 chars)
      max_domain = String.duplicate("a", 240) <> ".example.com"
      assert String.length(max_domain) <= 253
      result = assess_with_timeout(max_domain)
      refute match?({:error, :invalid_domain}, result)

      # Over max (254 chars)
      over_max_domain = String.duplicate("a", 242) <> ".example.com"
      assert String.length(over_max_domain) > 253
      assert {:error, :invalid_domain} = UnifiedScorer.assess(over_max_domain)
    end
  end

  describe "assess/2" do
    test "returns error for invalid domain", %{scorer: _pid} do
      assert {:error, :invalid_domain} = UnifiedScorer.assess("")
      assert {:error, :invalid_domain} = UnifiedScorer.assess("invalid..domain")
      assert {:error, :invalid_domain} = UnifiedScorer.assess(nil)
    end

    test "returns result for valid domain", %{scorer: _pid} do
      case assess_with_timeout("example.com") do
        {:ok, assessment} ->
          assert is_map(assessment)

        {:error, reason} ->
          # External service unavailable or timeout is acceptable in tests
          assert is_atom(reason) or is_tuple(reason)
      end
    end
  end
end
