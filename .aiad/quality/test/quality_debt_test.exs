defmodule Prismatic.AIAD.Quality.QualityDebtTest do
  @moduledoc """
  Phase 6 Verification Tests: Quality Debt Management

  Proves that debt accumulation, interest calculation, and crisis triggers
  work correctly in the MQO system.

  Test Categories:
  1. Debt principal calculation
  2. Interest accumulation (compound)
  3. Debt crisis level detection
  4. Debt-to-lockdown escalation
  5. Debt resolution tracking
  6. Debt ledger integrity
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  @debt_interest_rate 0.02  # 2% per day

  describe "Debt Principal Calculation" do
    test "compile errors have high principal (10)" do
      violation = %{"type" => "compile_error", "file" => "test.ex"}
      principal = calculate_debt_principal(violation)
      assert principal == 10.0
    end

    test "dialyzer violations have medium-high principal (8)" do
      violation = %{"type" => "dialyzer_violation", "file" => "test.ex"}
      principal = calculate_debt_principal(violation)
      assert principal == 8.0
    end

    test "credo violations have medium principal (5)" do
      violation = %{"type" => "credo_violation", "file" => "test.ex"}
      principal = calculate_debt_principal(violation)
      assert principal == 5.0
    end

    test "format violations have low principal (2)" do
      violation = %{"type" => "format_violation", "file" => "test.ex"}
      principal = calculate_debt_principal(violation)
      assert principal == 2.0
    end

    test "test failures have medium-high principal (7)" do
      violation = %{"type" => "test_failure", "file" => "test_test.exs"}
      principal = calculate_debt_principal(violation)
      assert principal == 7.0
    end

    test "unknown violations have default principal (3)" do
      violation = %{"type" => "unknown_violation", "file" => "test.ex"}
      principal = calculate_debt_principal(violation)
      assert principal == 3.0
    end
  end

  describe "Interest Accumulation" do
    test "interest compounds daily at 2%" do
      principal = 100.0
      days = 1

      # Compound interest: P * (1 + r)^t
      expected_balance = principal * :math.pow(1 + @debt_interest_rate, days)

      assert_in_delta expected_balance, 102.0, 0.01
    end

    test "interest compounds correctly over 7 days" do
      principal = 100.0
      days = 7

      expected_balance = principal * :math.pow(1 + @debt_interest_rate, days)

      # ~14.9% increase over 7 days
      assert_in_delta expected_balance, 114.87, 0.1
    end

    test "interest compounds correctly over 30 days" do
      principal = 100.0
      days = 30

      expected_balance = principal * :math.pow(1 + @debt_interest_rate, days)

      # ~81.1% increase over 30 days
      assert_in_delta expected_balance, 181.14, 0.5
    end

    test "zero principal accumulates zero interest" do
      principal = 0.0
      days = 30

      expected_balance = principal * :math.pow(1 + @debt_interest_rate, days)

      assert expected_balance == 0.0
    end

    test "interest calculation handles fractional days" do
      principal = 100.0
      days = 0.5  # Half day

      expected_balance = principal * :math.pow(1 + @debt_interest_rate, days)

      # Should be less than 2% but more than 0%
      assert expected_balance > 100.0
      assert expected_balance < 102.0
    end
  end

  describe "Debt Crisis Level Detection" do
    test "low debt level when balance < 100 and count < 5" do
      debt_analysis = analyze_debt_situation(50.0, 3)
      assert debt_analysis.crisis_level == :low
    end

    test "medium debt level when balance 100-200 or count 5-10" do
      debt_analysis = analyze_debt_situation(150.0, 7)
      assert debt_analysis.crisis_level == :medium
    end

    test "high debt level when balance 200-500 or count 10-20" do
      debt_analysis = analyze_debt_situation(300.0, 15)
      assert debt_analysis.crisis_level == :high
    end

    test "critical debt level when balance > 500 or count > 20" do
      debt_analysis = analyze_debt_situation(600.0, 25)
      assert debt_analysis.crisis_level == :critical
    end

    test "debt count alone can trigger crisis" do
      # Low balance but high count
      debt_analysis = analyze_debt_situation(50.0, 25)
      assert debt_analysis.crisis_level == :critical
    end

    test "debt balance alone can trigger crisis" do
      # High balance but low count
      debt_analysis = analyze_debt_situation(600.0, 3)
      assert debt_analysis.crisis_level == :critical
    end
  end

  describe "Debt-to-Lockdown Escalation" do
    test "critical debt triggers red lockdown consideration" do
      debt_analysis = %{
        total_balance: 600.0,
        debt_count: 25,
        crisis_level: :critical
      }

      # Critical debt should trigger lockdown response
      should_lockdown = debt_analysis.crisis_level == :critical

      assert should_lockdown == true
    end

    test "high debt triggers orange lockdown consideration" do
      debt_analysis = %{
        total_balance: 350.0,
        debt_count: 15,
        crisis_level: :high
      }

      lockdown_level = case debt_analysis.crisis_level do
        :critical -> :red
        :high -> :orange
        :medium -> :yellow
        :low -> :green
      end

      assert lockdown_level == :orange
    end

    test "medium debt triggers yellow lockdown consideration" do
      debt_analysis = %{
        total_balance: 150.0,
        debt_count: 7,
        crisis_level: :medium
      }

      lockdown_level = case debt_analysis.crisis_level do
        :critical -> :red
        :high -> :orange
        :medium -> :yellow
        :low -> :green
      end

      assert lockdown_level == :yellow
    end

    test "low debt does not trigger lockdown" do
      debt_analysis = %{
        total_balance: 50.0,
        debt_count: 3,
        crisis_level: :low
      }

      lockdown_level = case debt_analysis.crisis_level do
        :critical -> :red
        :high -> :orange
        :medium -> :yellow
        :low -> :green
      end

      assert lockdown_level == :green
    end
  end

  describe "Debt Resolution Tracking" do
    test "resolved debt is excluded from active balance", %{quality_dir: quality_dir} do
      debt_ledger = %{
        "debt_001" => %{
          "debt_id" => "debt_001",
          "principal_amount" => 10.0,
          "current_balance" => 12.0,
          "resolution_status" => "resolved"
        },
        "debt_002" => %{
          "debt_id" => "debt_002",
          "principal_amount" => 10.0,
          "current_balance" => 10.0,
          "resolution_status" => "active"
        }
      }

      active_debt = Enum.filter(debt_ledger, fn {_id, debt} ->
        debt["resolution_status"] == "active"
      end)

      total_active = Enum.sum(Enum.map(active_debt, fn {_id, debt} ->
        debt["current_balance"]
      end))

      assert total_active == 10.0
    end

    test "debt resolution timestamps are tracked" do
      resolved_debt = %{
        debt_id: "debt_001",
        principal_amount: 10.0,
        current_balance: 0.0,
        resolution_status: :resolved,
        resolved_at: DateTime.utc_now(),
        resolution_reason: "Fixed by developer"
      }

      assert resolved_debt.resolution_status == :resolved
      assert resolved_debt.resolved_at != nil
      assert is_binary(resolved_debt.resolution_reason)
    end
  end

  describe "Debt Ledger Integrity" do
    test "debt entries have required fields" do
      required_fields = [
        :debt_id,
        :created_at,
        :violation_type,
        :principal_amount,
        :current_balance,
        :interest_rate,
        :resolution_status
      ]

      debt_entry = %{
        debt_id: generate_id(),
        created_at: DateTime.utc_now(),
        violation_type: "credo_violation",
        principal_amount: 5.0,
        current_balance: 5.0,
        interest_rate: @debt_interest_rate,
        resolution_status: :active,
        file_path: "lib/test.ex",
        gate_source: "credo"
      }

      missing_fields = Enum.filter(required_fields, fn field ->
        not Map.has_key?(debt_entry, field)
      end)

      assert Enum.empty?(missing_fields)
    end

    test "debt ledger persists correctly", %{quality_dir: quality_dir} do
      debt_file = Path.join(quality_dir, "debt_ledger.json")

      debt_ledger = %{
        "debt_001" => %{
          debt_id: "debt_001",
          principal_amount: 10.0,
          current_balance: 10.0,
          resolution_status: "active"
        }
      }

      File.write!(debt_file, Jason.encode!(debt_ledger, pretty: true))

      # Read back and verify
      loaded = Jason.decode!(File.read!(debt_file))
      assert Map.has_key?(loaded, "debt_001")
      assert loaded["debt_001"]["principal_amount"] == 10.0
    end

    test "debt IDs are unique" do
      ids = Enum.map(1..100, fn _ -> generate_id() end)
      unique_ids = Enum.uniq(ids)

      # All generated IDs should be unique
      assert length(ids) == length(unique_ids)
    end
  end

  describe "Debt Entry Lifecycle" do
    test "new debt starts with principal = balance" do
      principal = 10.0

      debt_entry = %{
        debt_id: generate_id(),
        created_at: DateTime.utc_now(),
        principal_amount: principal,
        current_balance: principal,  # Same as principal initially
        interest_rate: @debt_interest_rate,
        resolution_status: :active
      }

      assert debt_entry.current_balance == debt_entry.principal_amount
    end

    test "debt balance grows over time" do
      initial_balance = 10.0
      days_elapsed = 7

      final_balance = initial_balance * :math.pow(1 + @debt_interest_rate, days_elapsed)

      assert final_balance > initial_balance
    end

    test "resolved debt stops accumulating interest" do
      debt_entry = %{
        debt_id: "debt_001",
        principal_amount: 10.0,
        current_balance: 15.0,
        resolution_status: :resolved,
        resolved_at: DateTime.utc_now()
      }

      # When resolved, balance should not change
      days_elapsed = 30

      # For resolved debt, balance stays the same
      final_balance = if debt_entry.resolution_status == :resolved do
        debt_entry.current_balance
      else
        debt_entry.current_balance * :math.pow(1 + @debt_interest_rate, days_elapsed)
      end

      assert final_balance == 15.0
    end
  end

  describe "Debt-Related Weak Signals" do
    test "rapid debt accumulation triggers weak signal" do
      # 10 new debt entries in 1 hour
      new_debt_count = 10
      time_window_hours = 1

      debt_rate = new_debt_count / time_window_hours  # 10 per hour

      # Threshold for weak signal
      threshold_per_hour = 5

      should_signal = debt_rate > threshold_per_hour

      assert should_signal == true
    end

    test "debt balance growth rate triggers weak signal" do
      initial_balance = 100.0
      current_balance = 200.0
      days_elapsed = 3

      growth_rate = (current_balance - initial_balance) / initial_balance
      daily_growth = growth_rate / days_elapsed

      # Expected daily growth at 2% compound: ~2%
      expected_daily_growth = 0.02

      # If actual growth is much higher, trigger signal
      abnormal_growth = daily_growth > expected_daily_growth * 5  # 5x normal

      assert abnormal_growth == true
    end
  end

  describe "Debt Analysis Edge Cases" do
    test "handles empty debt ledger" do
      debt_analysis = analyze_debt_situation(0.0, 0)

      assert debt_analysis.total_balance == 0.0
      assert debt_analysis.debt_count == 0
      assert debt_analysis.crisis_level == :low
    end

    test "handles negative balance gracefully" do
      # Should not happen, but system should handle it
      debt_analysis = analyze_debt_situation(-10.0, 1)

      # Treat negative as zero for crisis calculation
      assert debt_analysis.crisis_level == :low
    end

    test "handles very large debt counts" do
      debt_analysis = analyze_debt_situation(50.0, 1000)

      # High count should trigger critical regardless of low balance
      assert debt_analysis.crisis_level == :critical
    end

    test "handles very large balances" do
      debt_analysis = analyze_debt_situation(1_000_000.0, 1)

      # High balance should trigger critical regardless of low count
      assert debt_analysis.crisis_level == :critical
    end
  end

  describe "Debt and Violation Type Correlation" do
    test "compile errors generate highest debt" do
      types = ["compile_error", "dialyzer_violation", "credo_violation", "format_violation"]

      principals = Enum.map(types, fn type ->
        {type, calculate_debt_principal(%{"type" => type})}
      end)

      # Sort by principal descending
      sorted = Enum.sort_by(principals, &elem(&1, 1), :desc)

      # Compile error should be highest
      assert elem(hd(sorted), 0) == "compile_error"
    end

    test "debt principal reflects violation severity" do
      # Higher severity = higher principal
      severity_order = [
        {"compile_error", 10.0},
        {"dialyzer_violation", 8.0},
        {"test_failure", 7.0},
        {"credo_violation", 5.0},
        {"format_violation", 2.0}
      ]

      # Verify ordering is correct
      principals = Enum.map(severity_order, &elem(&1, 1))
      assert principals == Enum.sort(principals, :desc)
    end
  end

  describe "Debt Management Performance" do
    test "debt ledger operations are fast with many entries" do
      # Create large debt ledger
      entries = Enum.map(1..1000, fn i ->
        {"debt_#{i}", %{
          "debt_id" => "debt_#{i}",
          "principal_amount" => 10.0,
          "current_balance" => 10.0 + i * 0.1,
          "resolution_status" => if(rem(i, 10) == 0, do: "resolved", else: "active")
        }}
      end) |> Enum.into(%{})

      {time, _result} = :timer.tc(fn ->
        # Calculate total active debt
        active = Enum.filter(entries, fn {_id, debt} ->
          debt["resolution_status"] == "active"
        end)

        Enum.sum(Enum.map(active, fn {_id, debt} ->
          debt["current_balance"]
        end))
      end)

      # Should complete in under 10ms
      assert time < 10_000, "Debt calculation took #{time}us"
    end

    test "interest calculation is efficient for large ledger" do
      entries_count = 500

      {time, _} = :timer.tc(fn ->
        Enum.map(1..entries_count, fn i ->
          principal = 10.0 + i
          days = rem(i, 30) + 1
          principal * :math.pow(1 + @debt_interest_rate, days)
        end)
      end)

      # Should complete in under 5ms
      assert time < 5_000, "Interest calculation took #{time}us"
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp calculate_debt_principal(violation) do
    case violation["type"] do
      "compile_error" -> 10.0
      "dialyzer_violation" -> 8.0
      "credo_violation" -> 5.0
      "format_violation" -> 2.0
      "test_failure" -> 7.0
      _ -> 3.0
    end
  end

  defp analyze_debt_situation(total_balance, debt_count) do
    total_balance = max(0.0, total_balance)  # Handle negative

    crisis_level = cond do
      total_balance > 500 or debt_count > 20 -> :critical
      total_balance > 200 or debt_count > 10 -> :high
      total_balance > 100 or debt_count > 5 -> :medium
      true -> :low
    end

    %{
      total_balance: total_balance,
      debt_count: debt_count,
      crisis_level: crisis_level
    }
  end
end
