defmodule Sparkline.BusinessMetricsTest do
  @moduledoc """
  Comprehensive tests for Phase 1 Business Dashboard metrics.

  Tests validate exact counts for all Phase 1 metrics including edge cases.
  """

  use Sparkline.DataCase, async: true
  alias Sparkline.Analysis.Analysis
  alias Sparkline.Auth.User
  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.BusinessMetrics
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace
  import Sparkline.Factory
  import Ecto.Query

  describe "registration metrics" do
    test "counts today's registrations correctly" do
      # Create users at different times
      now = DateTime.utc_now()
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      yesterday = DateTime.add(today_start, -1, :day)

      # Yesterday's user (should not be counted)
      insert_user_at(yesterday)

      # Today's users (should be counted)
      insert_user_at(DateTime.add(today_start, 1, :hour))
      insert_user_at(DateTime.add(today_start, 12, :hour))
      insert_user_at(now)

      metrics = BusinessMetrics.get_registration_metrics()

      assert metrics.todays_registrations == 3
    end

    test "counts yesterday's registrations correctly" do
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      yesterday_start = DateTime.add(today_start, -1, :day)
      two_days_ago = DateTime.add(today_start, -2, :day)

      # Two days ago (should not be counted)
      insert_user_at(two_days_ago)

      # Yesterday's users (should be counted)
      insert_user_at(DateTime.add(yesterday_start, 2, :hour))
      insert_user_at(DateTime.add(yesterday_start, 18, :hour))

      # Today's user (should not be counted)
      insert_user_at(DateTime.add(today_start, 1, :hour))

      metrics = BusinessMetrics.get_registration_metrics()

      assert metrics.yesterdays_registrations == 2
    end

    test "counts 7-day registrations correctly" do
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      seven_days_ago = DateTime.add(today_start, -7, :day)
      eight_days_ago = DateTime.add(today_start, -8, :day)

      # Eight days ago (should not be counted)
      insert_user_at(eight_days_ago)

      # Within 7 days (should be counted)
      insert_user_at(DateTime.add(seven_days_ago, 1, :hour))
      insert_user_at(DateTime.add(today_start, -3, :day))
      insert_user_at(DateTime.add(today_start, -1, :day))
      insert_user_at(DateTime.utc_now())

      metrics = BusinessMetrics.get_registration_metrics()

      assert metrics.seven_day_registration_count == 4
    end

    test "returns zero when no registrations" do
      metrics = BusinessMetrics.get_registration_metrics()

      assert metrics.todays_registrations == 0
      assert metrics.yesterdays_registrations == 0
      assert metrics.seven_day_registration_count == 0
    end
  end

  describe "package metrics" do
    test "calculates package distribution correctly" do
      # Create workspaces with different subscription plans
      insert_workspace(%{subscription_plan: "free"})
      insert_workspace(%{subscription_plan: "free"})
      insert_workspace(%{subscription_plan: "basic"})
      insert_workspace(%{subscription_plan: "pro"})
      insert_workspace(%{subscription_plan: "pro"})
      insert_workspace(%{subscription_plan: "pro"})
      insert_workspace(%{subscription_plan: "enterprise"})

      # Archived workspace (should not be counted)
      insert_workspace(%{subscription_plan: "pro", archived_at: DateTime.utc_now()})

      distribution = BusinessMetrics.get_package_distribution()

      # Convert to map for easier assertion
      dist_map = Map.new(distribution, &{&1.subscription_plan, &1.count})

      assert dist_map["free"] == 2
      assert dist_map["basic"] == 1
      assert dist_map["pro"] == 3
      assert dist_map["enterprise"] == 1
      assert Map.get(dist_map, "standard") == nil
    end

    test "counts workspaces with first paid purchase today" do
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      yesterday = DateTime.add(today_start, -1, :day)

      workspace1 = insert_workspace()
      workspace2 = insert_workspace()
      workspace3 = insert_workspace()
      workspace4 = insert_workspace()

      # Workspace1: first purchase today (should be counted)
      insert_payment_intent(%{
        workspace_id: workspace1.id,
        status: "credited",
        inserted_at: DateTime.add(today_start, 2, :hour)
      })

      # Workspace2: first purchase yesterday (should NOT be counted)
      insert_payment_intent(%{
        workspace_id: workspace2.id,
        status: "credited",
        inserted_at: yesterday
      })

      # Workspace3: first purchase yesterday, second today (should NOT be counted - first was yesterday)
      insert_payment_intent(%{
        workspace_id: workspace3.id,
        status: "credited",
        inserted_at: yesterday
      })

      insert_payment_intent(%{
        workspace_id: workspace3.id,
        status: "credited",
        inserted_at: DateTime.add(today_start, 3, :hour)
      })

      # Workspace4: pending purchase today (should NOT be counted - not credited)
      insert_payment_intent(%{
        workspace_id: workspace4.id,
        status: "pending",
        inserted_at: DateTime.add(today_start, 1, :hour)
      })

      count = BusinessMetrics.count_first_paid_purchase_today()

      assert count == 1
    end

    test "returns zero for first paid purchase when none exist" do
      insert_workspace()

      count = BusinessMetrics.count_first_paid_purchase_today()

      assert count == 0
    end
  end

  describe "usage metrics" do
    test "counts daily active workspaces" do
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      yesterday = DateTime.add(today_start, -1, :day)

      workspace1 = insert_workspace()
      workspace2 = insert_workspace()
      workspace3 = insert_workspace()
      workspace4 = insert_workspace()

      # Workspace1: active today (multiple analyses)
      insert_analysis(%{
        workspace_id: workspace1.id,
        inserted_at: DateTime.add(today_start, 2, :hour)
      })

      insert_analysis(%{
        workspace_id: workspace1.id,
        inserted_at: DateTime.add(today_start, 3, :hour)
      })

      # Workspace2: active today
      insert_analysis(%{
        workspace_id: workspace2.id,
        inserted_at: DateTime.add(today_start, 1, :hour)
      })

      # Workspace3: active yesterday only (should NOT be counted)
      insert_analysis(%{
        workspace_id: workspace3.id,
        inserted_at: yesterday
      })

      # Workspace4: no activity

      count = BusinessMetrics.count_daily_active_workspaces()

      assert count == 2
    end

    test "counts weekly active workspaces" do
      six_days_ago = DateTime.add(DateTime.utc_now(), -6, :day)
      eight_days_ago = DateTime.add(DateTime.utc_now(), -8, :day)

      workspace1 = insert_workspace()
      workspace2 = insert_workspace()
      workspace3 = insert_workspace()
      workspace4 = insert_workspace()

      # Workspace1: active 6 days ago (within range)
      insert_analysis(%{
        workspace_id: workspace1.id,
        inserted_at: six_days_ago
      })

      # Workspace2: active today
      insert_analysis(%{
        workspace_id: workspace2.id,
        inserted_at: DateTime.utc_now()
      })

      # Workspace3: active 8 days ago (outside range)
      insert_analysis(%{
        workspace_id: workspace3.id,
        inserted_at: eight_days_ago
      })

      # Workspace4: no activity

      count = BusinessMetrics.count_weekly_active_workspaces()

      assert count == 2
    end

    test "counts zero-usage workspaces in 7 days" do
      six_days_ago = DateTime.add(DateTime.utc_now(), -6, :day)
      eight_days_ago = DateTime.add(DateTime.utc_now(), -8, :day)

      workspace1 = insert_workspace()
      workspace2 = insert_workspace()
      workspace3 = insert_workspace()
      workspace4 = insert_workspace()
      workspace5 = insert_workspace(%{archived_at: DateTime.utc_now()})

      # Workspace1: active 6 days ago (has usage)
      insert_analysis(%{
        workspace_id: workspace1.id,
        inserted_at: six_days_ago
      })

      # Workspace2: active 8 days ago only (zero usage in 7d)
      insert_analysis(%{
        workspace_id: workspace2.id,
        inserted_at: eight_days_ago
      })

      # Workspace3: no activity ever (zero usage)
      # Workspace4: no activity ever (zero usage)
      # Workspace5: archived (should not be counted)

      count = BusinessMetrics.count_zero_usage_workspaces()

      # workspace2, workspace3, workspace4
      assert count == 3
    end
  end

  describe "risk metrics" do
    test "identifies paid workspaces with balance > 5 and no recent usage" do
      six_days_ago = DateTime.add(DateTime.utc_now(), -6, :day)
      eight_days_ago = DateTime.add(DateTime.utc_now(), -8, :day)

      # Risky workspace 1: balance = 10, no recent usage
      workspace1 = insert_workspace()

      insert_payment_intent(%{
        workspace_id: workspace1.id,
        status: "credited",
        credits: 10
      })

      insert_analysis(%{
        workspace_id: workspace1.id,
        # Outside 7d window
        inserted_at: eight_days_ago
      })

      # Risky workspace 2: balance = 7, no usage at all
      workspace2 = insert_workspace()

      insert_payment_intent(%{
        workspace_id: workspace2.id,
        status: "credited",
        credits: 7
      })

      # Safe workspace 3: balance = 10 but has recent usage
      workspace3 = insert_workspace()

      insert_payment_intent(%{
        workspace_id: workspace3.id,
        status: "credited",
        credits: 10
      })

      insert_analysis(%{
        workspace_id: workspace3.id,
        # Within 7d window
        inserted_at: six_days_ago
      })

      # Safe workspace 4: balance = 3 (< 5), no usage
      workspace4 = insert_workspace()

      insert_payment_intent(%{
        workspace_id: workspace4.id,
        status: "credited",
        credits: 3
      })

      # Safe workspace 5: no payments at all
      workspace5 = insert_workspace()

      count = BusinessMetrics.count_risky_paid_workspaces()

      # workspace1 and workspace2
      assert count == 2
    end

    test "correctly sums credits across multiple payments" do
      eight_days_ago = DateTime.add(DateTime.utc_now(), -8, :day)

      workspace = insert_workspace()

      # Multiple small payments that sum to > 5
      insert_payment_intent(%{
        workspace_id: workspace.id,
        status: "credited",
        credits: 2
      })

      insert_payment_intent(%{
        workspace_id: workspace.id,
        status: "credited",
        credits: 2
      })

      insert_payment_intent(%{
        workspace_id: workspace.id,
        status: "credited",
        credits: 2
      })

      # No recent usage
      insert_analysis(%{
        workspace_id: workspace.id,
        inserted_at: eight_days_ago
      })

      count = BusinessMetrics.count_risky_paid_workspaces()

      # Total credits = 6
      assert count == 1
    end

    test "excludes pending payments from balance calculation" do
      workspace = insert_workspace()

      insert_payment_intent(%{
        workspace_id: workspace.id,
        status: "credited",
        credits: 3
      })

      insert_payment_intent(%{
        workspace_id: workspace.id,
        status: "pending",
        credits: 10
      })

      count = BusinessMetrics.count_risky_paid_workspaces()

      # Only credited amount is 3 (< 5)
      assert count == 0
    end
  end

  describe "full dashboard metrics" do
    test "returns complete metrics structure" do
      metrics = BusinessMetrics.get_dashboard_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :registration_metrics)
      assert Map.has_key?(metrics, :package_metrics)
      assert Map.has_key?(metrics, :usage_metrics)
      assert Map.has_key?(metrics, :risk_metrics)

      # Verify structure of each section
      reg_metrics = metrics.registration_metrics
      assert Map.has_key?(reg_metrics, :todays_registrations)
      assert Map.has_key?(reg_metrics, :yesterdays_registrations)
      assert Map.has_key?(reg_metrics, :seven_day_registration_count)

      pkg_metrics = metrics.package_metrics
      assert Map.has_key?(pkg_metrics, :package_distribution)
      assert Map.has_key?(pkg_metrics, :workspaces_with_first_paid_purchase_today)

      usage_metrics = metrics.usage_metrics
      assert Map.has_key?(usage_metrics, :daily_active_workspaces)
      assert Map.has_key?(usage_metrics, :weekly_active_workspaces)
      assert Map.has_key?(usage_metrics, :zero_usage_workspaces_7d)

      risk_metrics = metrics.risk_metrics
      assert Map.has_key?(risk_metrics, :paid_workspaces_with_balance_and_no_usage)
    end
  end

  # Helper functions

  defp insert_user_at(datetime) do
    # First create a user using the factory
    user = insert(:user)

    # Then update the timestamps directly in the database
    from(u in User, where: u.id == ^user.id)
    |> Repo.update_all(set: [inserted_at: datetime, updated_at: datetime])

    # Return the user with updated timestamps
    Repo.get!(User, user.id)
  end

  defp insert_workspace(attrs \\ %{}) do
    # First ensure we have a valid owner user
    owner = insert(:user)

    base_attrs = %{
      name: "Workspace #{System.unique_integer([:positive])}",
      slug: "workspace-#{System.unique_integer([:positive])}",
      owner_id: owner.id,
      subscription_plan: "free",
      subscription_status: "trial"
    }

    workspace = struct(Workspace, Map.merge(base_attrs, attrs))
    Repo.insert!(workspace)
  end

  defp insert_payment_intent(attrs) do
    base_attrs = %{
      provider: "stripe",
      environment: "test",
      product_id: "prod_#{System.unique_integer([:positive])}",
      credits: 5,
      status: "pending"
    }

    final_attrs = Map.merge(base_attrs, attrs)

    # Convert DateTime to NaiveDateTime and truncate to seconds if needed for inserted_at
    # PaymentIntent uses regular timestamps() which expects :second precision
    final_attrs =
      if Map.has_key?(final_attrs, :inserted_at) && match?(%DateTime{}, final_attrs[:inserted_at]) do
        naive = DateTime.to_naive(final_attrs[:inserted_at])
        truncated = NaiveDateTime.truncate(naive, :second)
        Map.put(final_attrs, :inserted_at, truncated)
      else
        final_attrs
      end

    intent = struct(PaymentIntent, final_attrs)
    Repo.insert!(intent)
  end

  defp insert_analysis(attrs) do
    base_attrs = %{
      input_type: "text",
      input_content: "Test content",
      analysis_type: "auto",
      status: "completed"
    }

    final_attrs = Map.merge(base_attrs, attrs)

    # The Analysis schema uses utc_datetime_usec, so keep DateTime intact
    # No conversion needed - DateTime works with utc_datetime_usec type

    analysis = struct(Analysis, final_attrs)
    Repo.insert!(analysis)
  end
end
