defmodule PrismaticPlatform.E2E.FixtureLoaderExampleTest do
  @moduledoc """
  Example E2E test demonstrating fixture management system usage.

  This test shows best practices for:
  - Loading YAML fixtures
  - Accessing fixture data
  - Using fixture relationships
  - Authenticating with fixture users
  - Combining fixtures with factories
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.FixtureLoader
  alias PrismaticStorage.Test.StorageFactory

  # ===========================================================================
  # Basic Fixture Loading
  # ===========================================================================

  @tag :fixtures, [:users]
  test "load and access user fixtures" do
    # Access individual fixtures by key
    admin = FixtureLoader.get_fixture(:users, :admin)
    analyst = FixtureLoader.get_fixture(:users, :analyst)
    viewer = FixtureLoader.get_fixture(:users, :viewer)

    # Verify fixture data
    assert admin.email == "admin@prismatic.test"
    assert admin.role == :administrator

    assert analyst.email == "analyst@prismatic.test"
    assert analyst.role == :analyst

    assert viewer.email == "viewer@prismatic.test"
    assert viewer.role == :viewer

    # List all fixtures of a type
    all_users = FixtureLoader.list_fixtures(:users)
    assert length(all_users) == 5  # admin, analyst, viewer, unconfirmed, disabled
  end

  @tag :fixtures, [:users, :investigations]
  test "load multiple fixture types" do
    # Users loaded
    users = FixtureLoader.list_fixtures(:users)
    assert length(users) == 5

    # Investigations loaded
    investigations = FixtureLoader.list_fixtures(:investigations)
    assert length(investigations) == 6

    # Access specific investigation
    email_investigation = FixtureLoader.get_fixture(:investigations, :email_pending)
    assert email_investigation.identifier == "test.target@example.com"
    assert email_investigation.identifier_type == :email
    assert email_investigation.status == :pending
  end

  @tag :fixtures, [:all]
  test "load all fixtures with relationships" do
    # All fixtures loaded (23 total entities)
    assert length(FixtureLoader.list_fixtures(:users)) == 5
    assert length(FixtureLoader.list_fixtures(:investigations)) == 6
    assert length(FixtureLoader.list_fixtures(:epistemic_runs)) == 4
    assert length(FixtureLoader.list_fixtures(:ir_results)) == 6
    assert length(FixtureLoader.list_fixtures(:epistemic_reports)) == 2

    # Verify relationships work
    run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)
    assert run.status == :completed

    # Preload and verify case relationship
    run_with_case = Prismatic.Repo.preload(run, :case)
    assert run_with_case.case.identifier == "completed@example.com"

    # Verify IR results relationship
    run_with_results = Prismatic.Repo.preload(run, :ir_results)
    assert length(run_with_results.ir_results) == 3  # 3 results for email_completed_run

    # Verify report relationship
    run_with_report = Prismatic.Repo.preload(run, :report)
    assert run_with_report.report != nil
    assert run_with_report.report.confidence_score == 0.92
  end

  # ===========================================================================
  # Authentication with Fixture Users
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "authenticate as fixture user", %{session: session, user: user} do
    # User is authenticated as analyst fixture
    assert user.email == "analyst@prismatic.test"
    assert user.role == :analyst

    # Browser session has authentication
    session
    |> visit("/dashboard")
    |> assert_has(css("nav", text: user.email))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "admin user has full access", %{session: session, user: user} do
    assert user.role == :administrator

    session
    |> visit("/admin")
    |> assert_has(css("h1", text: "Administration"))
  end

  # ===========================================================================
  # Investigation Workflow Testing
  # ===========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "view pending investigation", %{session: session} do
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/#{investigation.id}")
    |> assert_has(css(".investigation-detail"))
    |> assert_has(css(".identifier", text: investigation.identifier))
    |> assert_has(css(".status", text: "Pending"))
    |> assert_has(css(".priority", text: "Normal"))
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs]
  @tag :authenticated, fixture_user: :analyst
  test "view active epistemic run", %{session: session} do
    run = FixtureLoader.get_fixture(:epistemic_runs, :business_active_run)

    session
    |> visit("/investigations/runs/#{run.id}")
    |> assert_has(css(".run-status", text: "IR Analysis"))
    |> assert_has(css(".progress-bar[data-progress='65']"))
    |> assert_has(css(".agents-active", text: "2 agents active"))
  end

  @tag :fixtures, [:all]
  @tag :authenticated, fixture_user: :analyst
  test "view completed report", %{session: session} do
    report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)

    session
    |> visit("/investigations/reports/#{report.id}")
    |> assert_has(css(".report-summary"))
    |> assert_has(css(".confidence-score", text: "92%"))
    |> assert_has(css(".risk-level", text: "Medium"))
    |> assert_has(css(".recommendation", count: 3))
  end

  # ===========================================================================
  # Combining Fixtures with Factories
  # ===========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "create new investigation similar to fixture", %{session: session} do
    # Use fixture as template
    template = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Create variation using factory
    new_case_attrs = StorageFactory.build(:investigation_case,
      identifier_type: template.identifier_type,
      priority: :high,  # Different from template
      tags: template.tags ++ ["urgent"]  # Extended tags
    )

    # Create via context
    {:ok, new_investigation} = Prismatic.Investigations.create_case(new_case_attrs)

    # Verify in UI
    session
    |> visit("/investigations/#{new_investigation.id}")
    |> assert_has(css(".priority", text: "High"))
    |> assert_has(css(".tag", text: "urgent"))
  end

  @tag :fixtures, [:all]
  test "generate synthetic data for load testing" do
    # Use fixtures as baseline state
    baseline_investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Generate 100 similar cases using factory
    synthetic_cases =
      Enum.map(1..100, fn _i ->
        StorageFactory.build(:investigation_case,
          identifier_type: baseline_investigation.identifier_type,
          priority: baseline_investigation.priority,
          tags: baseline_investigation.tags
        )
      end)

    # Insert batch
    {inserted_count, _} = Prismatic.Repo.insert_all(
      Prismatic.Investigations.Case,
      synthetic_cases,
      returning: [:id]
    )

    assert inserted_count == 100
  end

  # ===========================================================================
  # Data Integrity Testing
  # ===========================================================================

  @tag :fixtures, [:all]
  test "verify fixture data integrity" do
    # All investigations have valid relationships
    investigations = FixtureLoader.list_fixtures(:investigations)

    Enum.each(investigations, fn investigation ->
      assert investigation.identifier != nil
      assert investigation.identifier_type in [:email, :ico, :phone, :domain, :ip, :person]
      assert investigation.status in [:pending, :active, :completed, :archived]
      assert investigation.priority in [:low, :normal, :high, :urgent]
      assert is_list(investigation.tags)
      assert is_map(investigation.metadata)
    end)

    # All runs have valid case references
    runs = FixtureLoader.list_fixtures(:epistemic_runs)

    Enum.each(runs, fn run ->
      assert run.case_id != nil

      # Verify case exists
      case_record = Prismatic.Repo.get(Prismatic.Investigations.Case, run.case_id)
      assert case_record != nil

      # Verify progress structure
      assert is_map(run.progress)
      assert Map.has_key?(run.progress, "current_phase")
      assert Map.has_key?(run.progress, "completion_pct")
    end)

    # All IR results have valid run references
    results = FixtureLoader.list_fixtures(:ir_results)

    Enum.each(results, fn result ->
      assert result.run_id != nil

      # Verify run exists
      run = Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, result.run_id)
      assert run != nil

      # Verify result type structure
      assert result.result_type in [:osint_data, :analysis, :evidence, :metadata]
      assert result.confidence_score >= 0.0 and result.confidence_score <= 1.0
    end)

    # All reports have valid run references
    reports = FixtureLoader.list_fixtures(:epistemic_reports)

    Enum.each(reports, fn report ->
      assert report.run_id != nil

      # Verify run exists
      run = Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, report.run_id)
      assert run != nil

      # Verify report structure
      assert report.summary != nil
      assert is_list(report.sources)
      assert is_map(report.risk_assessment)
      assert is_list(report.recommendations)
    end)
  end

  # ===========================================================================
  # Performance Testing
  # ===========================================================================

  @tag :fixtures, [:all]
  test "fixture loading performance" do
    # Clean and reload to measure performance
    FixtureLoader.clean_all_fixtures()

    {load_time_us, {:ok, count}} = :timer.tc(fn ->
      FixtureLoader.load_all_fixtures()
    end)

    load_time_ms = div(load_time_us, 1000)

    # Should load all 23 fixtures in under 2 seconds
    assert load_time_ms < 2000, "Fixture loading took #{load_time_ms}ms (expected <2000ms)"
    assert count == 23, "Expected 23 fixtures, loaded #{count}"
  end

  @tag :fixtures, [:all]
  test "fixture access performance" do
    # ETS lookups should be very fast (<1ms)
    {access_time_us, investigation} = :timer.tc(fn ->
      FixtureLoader.get_fixture(:investigations, :email_pending)
    end)

    access_time_ms = div(access_time_us, 1000)

    assert investigation != nil
    assert access_time_ms < 1, "Fixture access took #{access_time_ms}ms (expected <1ms)"
  end

  @tag :fixtures, [:all]
  test "fixture cleanup performance" do
    # Cleanup should be fast (<500ms) using DELETE CASCADE
    {cleanup_time_us, :ok} = :timer.tc(fn ->
      FixtureLoader.clean_all_fixtures()
    end)

    cleanup_time_ms = div(cleanup_time_us, 1000)

    assert cleanup_time_ms < 500, "Fixture cleanup took #{cleanup_time_ms}ms (expected <500ms)"
  end
end
