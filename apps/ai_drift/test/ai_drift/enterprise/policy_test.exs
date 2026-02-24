defmodule AiDrift.Enterprise.PolicyTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.Policy

  @valid_attrs %{
    name: "Risk Detection Policy",
    version: "1.0.0",
    cost_fp: Decimal.new("10.0"),
    cost_fn: Decimal.new("100.0"),
    profile: :balanced,
    tests: [:ks, :psi],
    calibration_method: :platt,
    metadata: %{
      "department" => "risk_management",
      "approver" => "jane@company.com",
      "business_justification" => "Required for regulatory compliance"
    }
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = Policy.changeset(%Policy{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :name)
    end

    test "requires version in semver format" do
      attrs = %{@valid_attrs | version: "not-semver"}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :version)
    end

    test "accepts valid semver versions" do
      for version <- ["1.0.0", "0.1.0", "10.20.30"] do
        attrs = %{@valid_attrs | version: version}
        changeset = Policy.changeset(%Policy{}, attrs)
        assert changeset.valid?, "version #{version} should be valid"
      end
    end

    test "requires positive cost_fp" do
      attrs = %{@valid_attrs | cost_fp: Decimal.new("-1.0")}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "requires positive cost_fn" do
      attrs = %{@valid_attrs | cost_fn: Decimal.new("-1.0")}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "rejects extreme cost ratios (>100:1)" do
      attrs = %{@valid_attrs | cost_fp: Decimal.new("101.0"), cost_fn: Decimal.new("1.0")}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "rejects extreme cost ratios (<1:100)" do
      attrs = %{@valid_attrs | cost_fp: Decimal.new("1.0"), cost_fn: Decimal.new("101.0")}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "requires at least one test" do
      attrs = %{@valid_attrs | tests: []}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "rejects more than 4 tests" do
      attrs = %{@valid_attrs | tests: [:ks, :psi, :anderson_darling, :chi_square, :ks]}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid profiles" do
      for profile <- [:conservative, :balanced, :aggressive] do
        attrs = %{@valid_attrs | profile: profile}
        changeset = Policy.changeset(%Policy{}, attrs)
        assert changeset.valid?, "profile #{profile} should be valid"
      end
    end

    test "accepts all valid calibration methods" do
      for method <- [:platt, :isotonic, :beta] do
        attrs = %{@valid_attrs | calibration_method: method}
        changeset = Policy.changeset(%Policy{}, attrs)
        assert changeset.valid?, "calibration method #{method} should be valid"
      end
    end

    test "validates metadata completeness" do
      attrs = %{@valid_attrs | metadata: %{"department" => "risk"}}
      changeset = Policy.changeset(%Policy{}, attrs)
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :metadata)
    end

    test "defaults active to true" do
      changeset = Policy.changeset(%Policy{}, @valid_attrs)
      assert Ecto.Changeset.get_field(changeset, :active) == true
    end
  end

  describe "calculate_threshold/1" do
    test "balanced profile with 10:100 cost yields 0.5 floor" do
      policy = %Policy{
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        profile: :balanced
      }

      threshold = Policy.calculate_threshold(policy)
      # base = 10 / 110 = 0.0909, floor = 0.5
      assert threshold == 0.5
    end

    test "conservative profile applies 0.8 floor" do
      policy = %Policy{
        cost_fp: Decimal.new("50.0"),
        cost_fn: Decimal.new("50.0"),
        profile: :conservative
      }

      threshold = Policy.calculate_threshold(policy)
      # base = 50 / 100 = 0.5, floor = 0.8
      assert threshold == 0.8
    end

    test "aggressive profile applies 0.3 floor" do
      policy = %Policy{
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        profile: :aggressive
      }

      threshold = Policy.calculate_threshold(policy)
      # base = 10 / 110 = 0.0909, floor = 0.3
      assert threshold == 0.3
    end

    test "high cost_fp yields higher threshold when above floor" do
      policy = %Policy{
        cost_fp: Decimal.new("90.0"),
        cost_fn: Decimal.new("10.0"),
        profile: :aggressive
      }

      threshold = Policy.calculate_threshold(policy)
      # base = 90 / 100 = 0.9, floor = 0.3
      assert threshold == 0.9
    end

    test "equal costs yield 0.5 base threshold" do
      policy = %Policy{
        cost_fp: Decimal.new("50.0"),
        cost_fn: Decimal.new("50.0"),
        profile: :aggressive
      }

      threshold = Policy.calculate_threshold(policy)
      assert threshold == 0.5
    end
  end

  describe "deployment_ready?/1" do
    test "returns true for fully configured active policy" do
      policy = %Policy{
        active: true,
        version: "1.0.0",
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        metadata: %{
          "department" => "risk",
          "approver" => "admin",
          "business_justification" => "required"
        }
      }

      assert Policy.deployment_ready?(policy)
    end

    test "returns false for inactive policy" do
      policy = %Policy{
        active: false,
        version: "1.0.0",
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        metadata: %{
          "department" => "risk",
          "approver" => "admin",
          "business_justification" => "required"
        }
      }

      refute Policy.deployment_ready?(policy)
    end

    test "returns false for non-semver version" do
      policy = %Policy{
        active: true,
        version: "latest",
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        metadata: %{
          "department" => "risk",
          "approver" => "admin",
          "business_justification" => "required"
        }
      }

      refute Policy.deployment_ready?(policy)
    end

    test "returns false for missing metadata" do
      policy = %Policy{
        active: true,
        version: "1.0.0",
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        metadata: %{}
      }

      refute Policy.deployment_ready?(policy)
    end
  end

  describe "effectiveness_metrics/1" do
    test "returns complete metrics map" do
      now = DateTime.utc_now()
      policy = %Policy{
        cost_fp: Decimal.new("10.0"),
        cost_fn: Decimal.new("100.0"),
        profile: :balanced,
        tests: [:ks, :psi],
        version: "1.0.0",
        updated_at: now
      }

      metrics = Policy.effectiveness_metrics(policy)
      assert is_float(metrics.threshold)
      assert is_float(metrics.cost_ratio)
      assert metrics.risk_profile == :balanced
      assert metrics.test_coverage == 2
      assert metrics.version == "1.0.0"
      assert metrics.active_since == now
    end
  end
end
