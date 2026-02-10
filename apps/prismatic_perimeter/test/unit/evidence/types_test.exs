defmodule PrismaticPerimeter.Evidence.TypesTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Evidence.Types module.

  Tests cover:
  - Type guard validations (valid_category?, valid_status?, etc.)
  - Default values (default_algorithm, default_retention_policy)
  - Enumeration functions (all_categories, all_custody_actions)
  - Module contract verification
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Evidence.Types

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Types)
    end

    test "exports valid_category?/1" do
      assert function_exported?(Types, :valid_category?, 1)
    end

    test "exports valid_status?/1" do
      assert function_exported?(Types, :valid_status?, 1)
    end

    test "exports valid_custody_action?/1" do
      assert function_exported?(Types, :valid_custody_action?, 1)
    end

    test "exports valid_severity?/1" do
      assert function_exported?(Types, :valid_severity?, 1)
    end

    test "exports valid_algorithm?/1" do
      assert function_exported?(Types, :valid_algorithm?, 1)
    end

    test "exports default_algorithm/0" do
      assert function_exported?(Types, :default_algorithm, 0)
    end

    test "exports default_retention_policy/1" do
      assert function_exported?(Types, :default_retention_policy, 1)
    end

    test "exports all_categories/0" do
      assert function_exported?(Types, :all_categories, 0)
    end

    test "exports all_custody_actions/0" do
      assert function_exported?(Types, :all_custody_actions, 0)
    end
  end

  # ==========================================================================
  # valid_category?/1
  # ==========================================================================

  describe "valid_category?/1" do
    test "returns true for all valid evidence categories" do
      valid_categories = [
        :dns_discovery,
        :certificate_discovery,
        :network_scan,
        :service_fingerprint,
        :vulnerability_finding,
        :risk_assessment,
        :compliance_evaluation,
        :attack_surface_snapshot,
        :change_detection,
        :threat_intelligence,
        :historical_record
      ]

      for category <- valid_categories do
        assert Types.valid_category?(category),
               "Expected #{inspect(category)} to be a valid category"
      end
    end

    test "returns false for invalid categories" do
      refute Types.valid_category?(:invalid)
      refute Types.valid_category?(:random)
      refute Types.valid_category?("dns_discovery")
      refute Types.valid_category?(nil)
      refute Types.valid_category?(42)
      refute Types.valid_category?([])
    end
  end

  # ==========================================================================
  # valid_status?/1
  # ==========================================================================

  describe "valid_status?/1" do
    test "returns true for all valid evidence statuses" do
      valid_statuses = [:collected, :verified, :sealed, :archived, :invalidated]

      for status <- valid_statuses do
        assert Types.valid_status?(status),
               "Expected #{inspect(status)} to be a valid status"
      end
    end

    test "returns false for invalid statuses" do
      refute Types.valid_status?(:pending)
      refute Types.valid_status?(:active)
      refute Types.valid_status?("collected")
      refute Types.valid_status?(nil)
    end
  end

  # ==========================================================================
  # valid_custody_action?/1
  # ==========================================================================

  describe "valid_custody_action?/1" do
    test "returns true for all valid custody actions" do
      valid_actions = [
        :created,
        :collected,
        :verified,
        :sealed,
        :accessed,
        :transferred,
        :exported,
        :archived,
        :invalidated
      ]

      for action <- valid_actions do
        assert Types.valid_custody_action?(action),
               "Expected #{inspect(action)} to be a valid custody action"
      end
    end

    test "returns false for invalid custody actions" do
      refute Types.valid_custody_action?(:deleted)
      refute Types.valid_custody_action?(:modified)
      refute Types.valid_custody_action?("created")
      refute Types.valid_custody_action?(nil)
    end
  end

  # ==========================================================================
  # valid_severity?/1
  # ==========================================================================

  describe "valid_severity?/1" do
    test "returns true for all valid severity levels" do
      valid_levels = [:critical, :high, :medium, :low, :informational]

      for level <- valid_levels do
        assert Types.valid_severity?(level),
               "Expected #{inspect(level)} to be a valid severity level"
      end
    end

    test "returns false for invalid severity levels" do
      refute Types.valid_severity?(:extreme)
      refute Types.valid_severity?(:none)
      refute Types.valid_severity?("critical")
      refute Types.valid_severity?(nil)
      refute Types.valid_severity?(1)
    end
  end

  # ==========================================================================
  # valid_algorithm?/1
  # ==========================================================================

  describe "valid_algorithm?/1" do
    test "returns true for all valid integrity algorithms" do
      assert Types.valid_algorithm?(:sha256)
      assert Types.valid_algorithm?(:sha3_256)
      assert Types.valid_algorithm?(:sha512)
    end

    test "returns false for invalid algorithms" do
      refute Types.valid_algorithm?(:md5)
      refute Types.valid_algorithm?(:sha1)
      refute Types.valid_algorithm?("sha256")
      refute Types.valid_algorithm?(nil)
    end
  end

  # ==========================================================================
  # default_algorithm/0
  # ==========================================================================

  describe "default_algorithm/0" do
    test "returns :sha256" do
      assert Types.default_algorithm() == :sha256
    end

    test "returns a valid algorithm" do
      assert Types.valid_algorithm?(Types.default_algorithm())
    end
  end

  # ==========================================================================
  # default_retention_policy/1
  # ==========================================================================

  describe "default_retention_policy/1" do
    test "returns policy with required keys" do
      policy = Types.default_retention_policy(:dns_discovery)

      assert Map.has_key?(policy, :category)
      assert Map.has_key?(policy, :retention_days)
      assert Map.has_key?(policy, :archive_after_days)
      assert Map.has_key?(policy, :delete_after_days)
      assert Map.has_key?(policy, :legal_hold)
    end

    test "returns the correct category" do
      policy = Types.default_retention_policy(:risk_assessment)
      assert policy.category == :risk_assessment
    end

    test "risk_assessment has 7 year retention" do
      policy = Types.default_retention_policy(:risk_assessment)
      assert policy.retention_days == 365 * 7
    end

    test "compliance_evaluation has 7 year retention" do
      policy = Types.default_retention_policy(:compliance_evaluation)
      assert policy.retention_days == 365 * 7
    end

    test "vulnerability_finding has 3 year retention" do
      policy = Types.default_retention_policy(:vulnerability_finding)
      assert policy.retention_days == 365 * 3
    end

    test "attack_surface_snapshot has 2 year retention" do
      policy = Types.default_retention_policy(:attack_surface_snapshot)
      assert policy.retention_days == 365 * 2
    end

    test "threat_intelligence has 1 year retention" do
      policy = Types.default_retention_policy(:threat_intelligence)
      assert policy.retention_days == 365
    end

    test "other categories default to 5 year retention" do
      policy = Types.default_retention_policy(:dns_discovery)
      assert policy.retention_days == 365 * 5
    end

    test "archive_after_days is half of retention_days" do
      policy = Types.default_retention_policy(:dns_discovery)
      assert policy.archive_after_days == div(policy.retention_days, 2)
    end

    test "delete_after_days is retention_days plus 90" do
      policy = Types.default_retention_policy(:dns_discovery)
      assert policy.delete_after_days == policy.retention_days + 90
    end

    test "legal_hold is true for risk_assessment" do
      policy = Types.default_retention_policy(:risk_assessment)
      assert policy.legal_hold == true
    end

    test "legal_hold is true for compliance_evaluation" do
      policy = Types.default_retention_policy(:compliance_evaluation)
      assert policy.legal_hold == true
    end

    test "legal_hold is false for non-critical categories" do
      policy = Types.default_retention_policy(:dns_discovery)
      assert policy.legal_hold == false
    end
  end

  # ==========================================================================
  # all_categories/0
  # ==========================================================================

  describe "all_categories/0" do
    test "returns 11 categories" do
      assert length(Types.all_categories()) == 11
    end

    test "includes all known categories" do
      categories = Types.all_categories()

      assert :dns_discovery in categories
      assert :certificate_discovery in categories
      assert :network_scan in categories
      assert :service_fingerprint in categories
      assert :vulnerability_finding in categories
      assert :risk_assessment in categories
      assert :compliance_evaluation in categories
      assert :attack_surface_snapshot in categories
      assert :change_detection in categories
      assert :threat_intelligence in categories
      assert :historical_record in categories
    end

    test "all returned categories are valid" do
      for category <- Types.all_categories() do
        assert Types.valid_category?(category)
      end
    end
  end

  # ==========================================================================
  # all_custody_actions/0
  # ==========================================================================

  describe "all_custody_actions/0" do
    test "returns 9 actions" do
      assert length(Types.all_custody_actions()) == 9
    end

    test "includes all known custody actions" do
      actions = Types.all_custody_actions()

      assert :created in actions
      assert :collected in actions
      assert :verified in actions
      assert :sealed in actions
      assert :accessed in actions
      assert :transferred in actions
      assert :exported in actions
      assert :archived in actions
      assert :invalidated in actions
    end

    test "all returned actions are valid" do
      for action <- Types.all_custody_actions() do
        assert Types.valid_custody_action?(action)
      end
    end
  end
end
