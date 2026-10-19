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
end
