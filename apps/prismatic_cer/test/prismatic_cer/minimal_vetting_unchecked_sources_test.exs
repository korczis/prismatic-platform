defmodule PrismaticCer.MinimalVettingUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: minimal supplier vetting mapped a court-cases adapter
  error to zero cases, so `legal_issues` was `:none`, rendered `[✓] Legal Issues: NONE`, and
  the supplier was compliant although no court record had been read.

  Owner decision on #2105 (2026-10-18): an unreadable court source makes the verdict
  `:review_required` / `compliant: false`.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.MinimalVetting

  describe "legal_issues_from_court_result/1" do
    test "an adapter error is :error, never :none" do
      assert MinimalVetting.legal_issues_from_court_result({:error, :not_implemented}) == :error
    end

    test "positive control: answered searches are classified by count" do
      assert MinimalVetting.legal_issues_from_court_result({:ok, []}) == :none
      assert MinimalVetting.legal_issues_from_court_result({:ok, [%{}]}) == :minor
      assert MinimalVetting.legal_issues_from_court_result({:ok, List.duplicate(%{}, 6)}) == :major
    end
  end

  describe "build_employee_issues/1" do
    test "unread criminal records are named as an issue" do
      checks = %{criminal: :error, insolvency: :clean, identity: :verified}

      assert MinimalVetting.build_employee_issues(checks) == [
               "Criminal court records not checked: source unavailable"
             ]
    end

    test "positive control: clean checks raise no issue" do
      checks = %{criminal: :clean, insolvency: :clean, identity: :verified}

      assert MinimalVetting.build_employee_issues(checks) == []
    end
  end

  describe "criminal_background_from_result/1" do
    test "an adapter error is :error, never :clean" do
      assert MinimalVetting.criminal_background_from_result({:error, :not_implemented}) == :error
    end

    test "positive control: answered searches are classified by case type" do
      criminal = %{data: %{case_type: "trestní"}}
      civil = %{data: %{case_type: "civil"}}

      assert MinimalVetting.criminal_background_from_result({:ok, []}) == :clean
      assert MinimalVetting.criminal_background_from_result({:ok, [civil]}) == :clean
      assert MinimalVetting.criminal_background_from_result({:ok, [civil, criminal]}) == :found
    end
  end

  # The issue list and the verdict are built from the same checks; both must say the
  # criminal records were not read.
  describe "determine_employee_status/1" do
    test "unread criminal records make the verdict review required, as the issue says" do
      checks = %{criminal: :error, insolvency: :clean, identity: :verified}

      assert MinimalVetting.determine_employee_status(checks) == :review_required

      assert MinimalVetting.build_employee_issues(checks) == [
               "Criminal court records not checked: source unavailable"
             ]
    end

    test "positive control: clean checks are compliant; found records are non-compliant" do
      clean = %{criminal: :clean, insolvency: :clean, identity: :verified}

      assert MinimalVetting.determine_employee_status(clean) == :compliant

      assert MinimalVetting.determine_employee_status(%{clean | criminal: :found}) ==
               :non_compliant
    end
  end

  describe "determine_supplier_status/1" do
    test "an unread court source on an otherwise clean supplier is review required" do
      checks = %{registration: :active, insolvency: :clean, legal_issues: :error}

      assert MinimalVetting.determine_supplier_status(checks) == :review_required
    end

    test "positive control: a clean supplier is compliant" do
      checks = %{registration: :active, insolvency: :clean, legal_issues: :none}

      assert MinimalVetting.determine_supplier_status(checks) == :compliant
    end
  end

  # #2120: an active insolvency rendered as "[✓] Insolvency: ACTIVE" (the icon was chosen by
  # value, and `:active` is a clean registration), and generate_report/1 matched a
  # `:_compliant` key no result has, so it raised FunctionClauseError on every real result.
  defp supplier_result(checks, status) do
    %{
      ico: "12345678",
      company_name: "Test s.r.o.",
      compliant: status == :compliant,
      status: status,
      checks: checks,
      issues: MinimalVetting.build_supplier_issues(checks),
      checked_at: ~U[2026-10-20 00:00:00Z]
    }
  end

  describe "generate_report/1 (#2120)" do
    test "active insolvency proceedings are a finding, never [✓]" do
      checks = %{registration: :active, insolvency: :active, legal_issues: :none}
      report = MinimalVetting.generate_report(supplier_result(checks, :non_compliant))

      assert report =~ "[✗] Insolvency: ACTIVE"
      refute report =~ "[✓] Insolvency"
      assert report =~ "Active insolvency proceedings"
    end

    test "an unread source is rendered NOT CHECKED and named as an issue" do
      checks = %{registration: :error, insolvency: :error, legal_issues: :none}
      report = MinimalVetting.generate_report(supplier_result(checks, :review_required))

      assert report =~ "[E] Insolvency: NOT CHECKED"
      assert report =~ "[E] Registration: NOT CHECKED"
      assert report =~ "Insolvency register (ISIR) not checked: source unavailable"
      assert report =~ "Company registration (ARES) not checked: source unavailable"
      refute report =~ ~r/ISSUES FOUND:\s*None/
    end

    test "positive control: an active registration and a clean register read [✓]" do
      checks = %{registration: :active, insolvency: :clean, legal_issues: :none}
      report = MinimalVetting.generate_report(supplier_result(checks, :compliant))

      assert report =~ "[✓] Registration: ACTIVE"
      assert report =~ "[✓] Insolvency: CLEAN"
      assert report =~ "Compliant: YES"
    end
  end

  describe "build_employee_issues/1 and build_supplier_issues/1: unread ISIR (#2120)" do
    test "an unread ISIR is named as an issue for an employee" do
      checks = %{criminal: :clean, insolvency: :error, identity: :verified}

      assert MinimalVetting.build_employee_issues(checks) == [
               "Insolvency register (ISIR) not checked: source unavailable"
             ]

      assert MinimalVetting.determine_employee_status(checks) == :review_required
    end

    test "an unread ISIR is named as an issue for a supplier" do
      checks = %{registration: :active, insolvency: :error, legal_issues: :none}

      assert MinimalVetting.build_supplier_issues(checks) == [
               "Insolvency register (ISIR) not checked: source unavailable"
             ]

      assert MinimalVetting.determine_supplier_status(checks) == :review_required
    end

    test "an unread ARES identity is named as an issue for an employee, never silence" do
      checks = %{criminal: :clean, insolvency: :clean, identity: :error}

      assert MinimalVetting.build_employee_issues(checks) == [
               "Employer identity (ARES) not checked: source unavailable"
             ]
    end

    test "positive control: a clean supplier raises no issue" do
      checks = %{registration: :active, insolvency: :clean, legal_issues: :none}

      assert MinimalVetting.build_supplier_issues(checks) == []
    end
  end

  describe "cache_ttl_seconds/2 (#2120)" do
    test "a result with an unread source is cached for a minute, not for hours" do
      assert MinimalVetting.cache_ttl_seconds(%{checks: %{registration: :active, insolvency: :error}}, 21_600) == 60
      assert MinimalVetting.cache_ttl_seconds(%{checks: %{identity: :error, criminal: :clean}}, 3_600) == 60
    end

    test "positive control: a result that read every source keeps the full TTL, in seconds" do
      assert MinimalVetting.cache_ttl_seconds(%{checks: %{registration: :active, insolvency: :clean}}, 21_600) ==
               21_600
    end
  end
end
