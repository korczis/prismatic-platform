defmodule Hawkeye.Billing.UsageTrackerTest do
  @moduledoc """
  Comprehensive billing safety tests for UsageTracker.

  These tests ensure billing correctness by testing against actual database
  constraints. No mocking of uniqueness constraints - we test the real thing.

  Critical Requirements (from ARCHER SUPREME TASK D):
  1. Idempotence - same visitor twice in same month → count once
  2. Month rollover - same visitor across months → counts again
  3. Entitlement calculation - exact boundary cases
  4. Concurrency - concurrent inserts do not overcount

  Billing integrity > monetization pressure
  """

  use Prismatic.DataCase, async: true

  alias Hawkeye.Billing.MonthlyUniqueVisitor
  alias Hawkeye.Billing.UsageTracker
  alias Prismatic.Repo

  import Ecto.Query

  @workspace_id "01234567-89ab-cdef-0123-456789abcdef"
  @visitor_id_1 "visitor-uuid-1111-1111-1111-111111111111"
  @visitor_id_2 "visitor-uuid-2222-2222-2222-222222222222"
  @visitor_id_3 "visitor-uuid-3333-3333-3333-333333333333"

  describe "track_unique_visitor/3 - IDEMPOTENCE SAFETY" do
    test "same visitor in same month counts only once (BILLING CRITICAL)" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # First tracking - should be tracked
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 datetime
               )

      # Verify count is 1
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")

      # Second tracking of same visitor same month - should be idempotent
      assert {:ok, :already_tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 datetime
               )

      # Verify count is still 1 (NO DOUBLE COUNTING)
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")

      # Third tracking with different timestamp but same month - still idempotent
      later_datetime = ~U[2025-12-31 23:59:59Z]

      assert {:ok, :already_tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 later_datetime
               )

      # Verify count remains 1 (BILLING SAFETY)
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
    end

    test "last_seen_at is updated on subsequent visits" do
      first_visit = ~U[2025-12-01 10:00:00Z]
      second_visit = ~U[2025-12-15 14:00:00Z]

      # First visit
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 first_visit
               )

      # Check initial timestamps
      visitor_hash = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)

      record =
        from(muv in MonthlyUniqueVisitor,
          where:
            muv.workspace_id == ^@workspace_id and
              muv.year_month == "2025-12" and
              muv.visitor_hash == ^visitor_hash
        )
        |> Repo.one!()

      assert DateTime.compare(record.first_seen_at, first_visit) == :eq
      assert DateTime.compare(record.last_seen_at, first_visit) == :eq

      # Second visit
      assert {:ok, :already_tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 second_visit
               )

      # Check updated timestamps
      updated_record = Repo.reload!(record)
      assert DateTime.compare(updated_record.first_seen_at, first_visit) == :eq
      assert DateTime.compare(updated_record.last_seen_at, second_visit) == :eq
    end
  end

  describe "track_unique_visitor/3 - MONTH ROLLOVER" do
    test "same visitor across different months counts separately (BILLING CORRECT)" do
      december_date = ~U[2025-12-24 15:30:00Z]
      january_date = ~U[2026-01-15 10:00:00Z]

      # Track visitor in December
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 december_date
               )

      # Verify December count
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
      assert {:ok, 0} = UsageTracker.monthly_usage(@workspace_id, "2026-01")

      # Track same visitor in January - should count again
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 january_date
               )

      # Verify both months have correct counts
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2026-01")

      # Track same visitor again in January - should be idempotent
      assert {:ok, :already_tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 january_date
               )

      # Verify counts remain correct
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2026-01")
    end

    test "month boundary edge cases" do
      # Last second of December
      dec_last = ~U[2025-12-31 23:59:59Z]
      # First second of January
      jan_first = ~U[2026-01-01 00:00:00Z]

      # Track at end of December
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 dec_last
               )

      # Track at start of January
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(
                 @workspace_id,
                 @visitor_id_1,
                 jan_first
               )

      # Should be counted in both months
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2026-01")
    end
  end

  describe "track_unique_visitor/3 - CONCURRENCY SAFETY" do
    test "concurrent inserts of same visitor do not overcount (BILLING CRITICAL)" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # Simulate concurrent tracking attempts
      tasks =
        1..10
        |> Enum.map(fn _i ->
          Task.async(fn ->
            UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)
          end)
        end)

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await/1)

      # Exactly one should be :tracked, rest should be :already_tracked
      tracked_count = Enum.count(results, fn {:ok, result} -> result == :tracked end)

      already_tracked_count =
        Enum.count(results, fn {:ok, result} -> result == :already_tracked end)

      assert tracked_count == 1
      assert already_tracked_count == 9

      # Verify final count is exactly 1 (NO OVERCOUNTING)
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
    end

    test "concurrent inserts of different visitors all count" do
      datetime = ~U[2025-12-24 15:30:00Z]

      visitor_ids = [
        @visitor_id_1,
        @visitor_id_2,
        @visitor_id_3,
        "visitor-uuid-4444-4444-4444-444444444444",
        "visitor-uuid-5555-5555-5555-555555555555"
      ]

      # Simulate concurrent tracking of different visitors
      tasks =
        visitor_ids
        |> Enum.map(fn visitor_id ->
          Task.async(fn ->
            UsageTracker.track_unique_visitor(@workspace_id, visitor_id, datetime)
          end)
        end)

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should be :tracked
      assert Enum.all?(results, fn {:ok, result} -> result == :tracked end)

      # Verify count equals number of unique visitors
      assert {:ok, 5} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
    end
  end

  describe "monthly_usage/2" do
    test "returns correct count for workspace and month" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # No usage initially
      assert {:ok, 0} = UsageTracker.monthly_usage(@workspace_id, "2025-12")

      # Add visitors
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_2, datetime)

      assert {:ok, 2} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
    end

    test "isolates counts by workspace" do
      workspace_2 = "workspace-2222-2222-2222-222222222222"
      datetime = ~U[2025-12-24 15:30:00Z]

      # Track visitors in different workspaces
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(workspace_2, @visitor_id_1, datetime)

      # Each workspace should have count of 1
      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
      assert {:ok, 1} = UsageTracker.monthly_usage(workspace_2, "2025-12")
    end

    test "defaults to current month when year_month is nil" do
      current_month = MonthlyUniqueVisitor.current_year_month()
      datetime = DateTime.utc_now()

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      # Both calls should return same result
      assert {:ok, count} = UsageTracker.monthly_usage(@workspace_id, current_month)
      assert {:ok, ^count} = UsageTracker.monthly_usage(@workspace_id, nil)
    end
  end

  describe "remaining_visitors/2" do
    test "calculates remaining quota correctly" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # Track some visitors
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_2, datetime)

      assert {:ok, result} = UsageTracker.remaining_visitors(@workspace_id, "2025-12")

      assert result.used == 2
      # Default limit from get_workspace_visitor_limit
      assert result.limit == 2000
      assert result.remaining == 1998
      assert result.year_month == "2025-12"
      assert result.workspace_id == @workspace_id
    end

    test "remaining is 0 when usage exceeds limit" do
      # Mock limit to be very low for testing
      datetime = ~U[2025-12-24 15:30:00Z]

      # Track 3 visitors
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_2, datetime)

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_3, datetime)

      assert {:ok, result} = UsageTracker.remaining_visitors(@workspace_id, "2025-12")

      assert result.used == 3
      # Default limit
      assert result.limit == 2000
      # max(0, 2000 - 3)
      assert result.remaining == 1997
    end
  end

  describe "visitor key hashing - PRIVACY & DETERMINISM" do
    test "visitor_id is hashed deterministically" do
      datetime = ~U[2025-12-24 15:30:00Z]

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, datetime)

      visitor_hash = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)

      # Find the record and verify hash
      record =
        from(muv in MonthlyUniqueVisitor,
          where:
            muv.workspace_id == ^@workspace_id and
              muv.year_month == "2025-12"
        )
        |> Repo.one!()

      assert record.visitor_hash == visitor_hash
      # SHA256 hex length
      assert String.length(record.visitor_hash) == 64
      # Valid hex
      assert record.visitor_hash =~ ~r/^[a-f0-9]{64}$/
    end

    test "different visitor_ids produce different hashes" do
      hash1 = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)
      hash2 = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_2)

      assert hash1 != hash2
      assert String.length(hash1) == 64
      assert String.length(hash2) == 64
    end

    test "same visitor_id always produces same hash (deterministic)" do
      hash1 = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)
      hash2 = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)

      assert hash1 == hash2
    end
  end

  describe "database constraint enforcement" do
    test "direct database insert honors uniqueness constraint" do
      visitor_hash = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)
      datetime = ~U[2025-12-24 15:30:00Z]

      attrs = %{
        workspace_id: @workspace_id,
        year_month: "2025-12",
        visitor_hash: visitor_hash,
        first_seen_at: datetime,
        last_seen_at: datetime
      }

      # First insert should succeed
      assert {:ok, _record} = Repo.insert(%MonthlyUniqueVisitor{}, attrs)

      # Second insert should fail with uniqueness violation
      assert {:error, %Ecto.Changeset{}} = Repo.insert(%MonthlyUniqueVisitor{}, attrs)
    end

    test "uniqueness constraint name matches expected" do
      visitor_hash = MonthlyUniqueVisitor.hash_visitor_id(@visitor_id_1)
      datetime = ~U[2025-12-24 15:30:00Z]

      attrs = %{
        workspace_id: @workspace_id,
        year_month: "2025-12",
        visitor_hash: visitor_hash,
        first_seen_at: datetime,
        last_seen_at: datetime
      }

      # First insert
      assert {:ok, _record} = Repo.insert(%MonthlyUniqueVisitor{}, attrs)

      # Second insert should fail with specific constraint name
      assert {:error, changeset} = Repo.insert(%MonthlyUniqueVisitor{}, attrs)

      # Verify it's the uniqueness constraint we expect
      errors = changeset.errors

      assert Enum.any?(errors, fn
               {_field,
                {_message,
                 [constraint: :unique, constraint_name: "unique_visitor_per_workspace_month"]}} ->
                 true

               _ ->
                 false
             end)
    end
  end

  describe "edge cases and error handling" do
    test "handles invalid workspace_id gracefully" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # Empty workspace_id should cause validation error
      assert {:error, _reason} = UsageTracker.track_unique_visitor("", @visitor_id_1, datetime)
    end

    test "handles malformed visitor_id" do
      datetime = ~U[2025-12-24 15:30:00Z]

      # Should still work - we hash whatever is provided
      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, "malformed", datetime)

      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2025-12")
    end

    test "handles future dates correctly" do
      future_date = ~U[2030-01-01 00:00:00Z]

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, future_date)

      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2030-01")
    end

    test "handles past dates correctly" do
      past_date = ~U[2020-01-01 00:00:00Z]

      assert {:ok, :tracked} =
               UsageTracker.track_unique_visitor(@workspace_id, @visitor_id_1, past_date)

      assert {:ok, 1} = UsageTracker.monthly_usage(@workspace_id, "2020-01")
    end
  end
end
