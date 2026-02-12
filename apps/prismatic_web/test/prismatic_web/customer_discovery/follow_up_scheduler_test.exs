defmodule PrismaticWeb.CustomerDiscovery.FollowUpSchedulerTest do
  @moduledoc """
  Tests for automated follow-up scheduling system.

  PLAT-3032: Automated follow-up scheduling implementation.
  """

  use PrismaticWeb.DataCase, async: false

  import Ecto.Query

  alias PrismaticWeb.CustomerDiscovery.FollowUpScheduler
  alias PrismaticWeb.CustomerDiscovery.Prospect
  alias PrismaticWeb.CustomerDiscovery.ScheduledFollowUp
  alias PrismaticWeb.Repo

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest FollowUpScheduler

  setup do
    # Start the scheduler if not already running
    case Process.whereis(FollowUpScheduler) do
      nil -> {:ok, _pid} = start_supervised(FollowUpScheduler)
      _pid -> :ok
    end

    # Create test prospect
    prospect =
      %Prospect{}
      |> Prospect.create_changeset(%{
        name: "Test Prospect",
        company: "Test Company",
        email: "test@example.com",
        segment: "law_enforcement"
      })
      |> Repo.insert!()

    {:ok, prospect: prospect}
  end

  describe "schedule_sequence/2" do
    test "schedules initial outreach follow-ups for law enforcement segment", %{prospect: prospect} do
      assert {:ok, count} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)
      assert count == 3

      follow_ups =
        Repo.all(from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id, order_by: [asc: f.step_number]))

      assert length(follow_ups) == 3

      # Verify step 1 - Day 3 email
      assert Enum.at(follow_ups, 0).step_number == 1
      assert Enum.at(follow_ups, 0).follow_up_type == "email"
      assert Enum.at(follow_ups, 0).sequence_type == "initial_outreach"
      assert Enum.at(follow_ups, 0).status == "pending"

      # Verify step 2 - Day 7 LinkedIn
      assert Enum.at(follow_ups, 1).step_number == 2
      assert Enum.at(follow_ups, 1).follow_up_type == "linkedin"

      # Verify step 3 - Day 14 email
      assert Enum.at(follow_ups, 2).step_number == 3
      assert Enum.at(follow_ups, 2).follow_up_type == "email"
    end

    test "schedules interview reminder sequence", %{prospect: prospect} do
      assert {:ok, count} = FollowUpScheduler.schedule_sequence(prospect, :interview_reminder)
      assert count == 2

      follow_ups =
        Repo.all(
          from(f in ScheduledFollowUp,
            where: f.prospect_id == ^prospect.id and f.sequence_type == "interview_reminder",
            order_by: [asc: f.step_number]
          )
        )

      assert length(follow_ups) == 2
      assert Enum.all?(follow_ups, fn f -> f.follow_up_type == "email" end)
    end

    test "schedules positive response follow-ups", %{prospect: prospect} do
      assert {:ok, count} = FollowUpScheduler.schedule_sequence(prospect, :positive_response)
      assert count == 2

      follow_ups =
        Repo.all(
          from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id and f.sequence_type == "positive_response")
        )

      assert length(follow_ups) == 2
      assert Enum.all?(follow_ups, fn f -> f.status == "pending" end)
    end

    test "returns error for unknown sequence type", %{prospect: prospect} do
      assert {:error, {:unknown_sequence_type, :invalid}} =
               FollowUpScheduler.schedule_sequence(prospect, :invalid)
    end
  end

  describe "cancel_sequence/3" do
    test "cancels pending follow-ups for a sequence", %{prospect: prospect} do
      # Schedule follow-ups
      {:ok, _count} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      # Verify they exist
      pending_count =
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id and f.status == "pending"),
          :count,
          :id
        )

      assert pending_count == 3

      # Cancel sequence
      assert {:ok, cancelled_count} =
               FollowUpScheduler.cancel_sequence(
                 prospect.id,
                 "initial_outreach",
                 "test_cancellation"
               )

      assert cancelled_count == 3

      # Verify they're cancelled
      cancelled_follow_ups =
        Repo.all(from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id and f.status == "cancelled"))

      assert length(cancelled_follow_ups) == 3
      assert Enum.all?(cancelled_follow_ups, fn f -> f.cancelled_reason == "test_cancellation" end)
    end

    test "does not cancel follow-ups from other sequences", %{prospect: prospect} do
      # Schedule multiple sequences
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :positive_response)

      # Cancel only initial outreach
      {:ok, cancelled_count} =
        FollowUpScheduler.cancel_sequence(prospect.id, "initial_outreach", "test")

      assert cancelled_count == 3

      # Verify positive response sequence still pending
      positive_pending =
        Repo.aggregate(
          from(f in ScheduledFollowUp,
            where: f.prospect_id == ^prospect.id and f.sequence_type == "positive_response" and f.status == "pending"
          ),
          :count,
          :id
        )

      assert positive_pending == 2
    end
  end

  describe "cancel_all_follow_ups/2" do
    test "cancels all pending follow-ups for a prospect", %{prospect: prospect} do
      # Schedule multiple sequences
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :positive_response)

      total_pending =
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id and f.status == "pending"),
          :count,
          :id
        )

      assert total_pending == 5

      # Cancel all
      assert {:ok, cancelled_count} =
               FollowUpScheduler.cancel_all_follow_ups(prospect.id, "prospect_converted")

      assert cancelled_count == 5

      # Verify all cancelled
      remaining_pending =
        Repo.aggregate(
          from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id and f.status == "pending"),
          :count,
          :id
        )

      assert remaining_pending == 0
    end
  end

  describe "get_pending_count/0" do
    test "returns count of all pending follow-ups", %{prospect: prospect} do
      initial_count = FollowUpScheduler.get_pending_count()

      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      new_count = FollowUpScheduler.get_pending_count()
      assert new_count == initial_count + 3
    end
  end

  describe "get_statistics/0" do
    test "returns comprehensive follow-up statistics", %{prospect: prospect} do
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      stats = FollowUpScheduler.get_statistics()

      assert is_map(stats)
      assert stats.pending_count >= 3
      assert is_integer(stats.due_count)
      assert is_integer(stats.executed_today)
      assert is_integer(stats.failed_today)
    end
  end

  describe "scheduled time calculation" do
    test "schedules follow-ups with proper delays", %{prospect: prospect} do
      before_schedule = DateTime.utc_now()
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      follow_ups =
        Repo.all(from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id, order_by: [asc: f.step_number]))

      # Verify scheduling times
      step1 = Enum.at(follow_ups, 0)
      step2 = Enum.at(follow_ups, 1)
      step3 = Enum.at(follow_ups, 2)

      # Step 1 should be ~3 days from now
      diff_days_1 = DateTime.diff(step1.scheduled_at, before_schedule, :day)
      assert diff_days_1 >= 2 and diff_days_1 <= 4

      # Step 2 should be ~7 days from now
      diff_days_2 = DateTime.diff(step2.scheduled_at, before_schedule, :day)
      assert diff_days_2 >= 6 and diff_days_2 <= 8

      # Step 3 should be ~14 days from now
      diff_days_3 = DateTime.diff(step3.scheduled_at, before_schedule, :day)
      assert diff_days_3 >= 13 and diff_days_3 <= 15
    end

    test "adjusts scheduled times to business hours", %{prospect: prospect} do
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      follow_ups = Repo.all(from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id))

      # Verify all follow-ups scheduled during business hours (approximate check)
      Enum.each(follow_ups, fn follow_up ->
        # Convert to Eastern Time for law enforcement segment
        eastern_time = DateTime.shift_zone!(follow_up.scheduled_at, "America/New_York")
        hour = eastern_time.hour

        # Should be between 9 AM and 5 PM
        assert hour >= 9 and hour < 17, "Expected business hours, got hour: #{hour}"
      end)
    end
  end

  describe "retry logic" do
    test "scheduled follow-up has proper retry configuration", %{prospect: prospect} do
      {:ok, _} = FollowUpScheduler.schedule_sequence(prospect, :initial_outreach)

      follow_up =
        from(f in ScheduledFollowUp, where: f.prospect_id == ^prospect.id)
        |> first()
        |> Repo.one!()

      assert follow_up.retry_count == 0
      assert follow_up.max_retries == 3
      assert follow_up.status == "pending"
    end
  end
end
