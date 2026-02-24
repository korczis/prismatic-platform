defmodule AiDrift.Enterprise.PolicyVersionTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.PolicyVersion

  @valid_attrs %{
    policy_id: Ecto.UUID.generate(),
    version: "1.0.0",
    cost_fp: 10.0,
    cost_fn: 100.0,
    profile: :balanced,
    tests: [:ks, :psi],
    calibration_method: :platt,
    metadata: %{}
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = PolicyVersion.changeset(%PolicyVersion{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires policy_id" do
      attrs = Map.delete(@valid_attrs, :policy_id)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires version" do
      attrs = Map.delete(@valid_attrs, :version)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires cost_fp" do
      attrs = Map.delete(@valid_attrs, :cost_fp)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires cost_fn" do
      attrs = Map.delete(@valid_attrs, :cost_fn)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires profile" do
      attrs = Map.delete(@valid_attrs, :profile)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires tests" do
      attrs = Map.delete(@valid_attrs, :tests)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "requires calibration_method" do
      attrs = Map.delete(@valid_attrs, :calibration_method)
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "validates semver format" do
      attrs = %{@valid_attrs | version: "not-semver"}
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "accepts semver with pre-release suffix" do
      attrs = %{@valid_attrs | version: "1.0.0-beta"}
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      assert changeset.valid?
    end

    test "validates positive cost_fp" do
      attrs = %{@valid_attrs | cost_fp: -1.0}
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "validates positive cost_fn" do
      attrs = %{@valid_attrs | cost_fn: 0}
      changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid profiles" do
      for profile <- [:conservative, :balanced, :aggressive] do
        attrs = %{@valid_attrs | profile: profile}
        changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
        assert changeset.valid?, "profile #{profile} should be valid"
      end
    end

    test "accepts all valid calibration methods" do
      for method <- [:platt, :isotonic, :bayesian] do
        attrs = %{@valid_attrs | calibration_method: method}
        changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
        assert changeset.valid?, "calibration method #{method} should be valid"
      end
    end

    test "accepts valid test types" do
      for tests <- [[:ks], [:psi], [:drift], [:custom], [:ks, :psi]] do
        attrs = %{@valid_attrs | tests: tests}
        changeset = PolicyVersion.changeset(%PolicyVersion{}, attrs)
        assert changeset.valid?, "tests #{inspect(tests)} should be valid"
      end
    end

    test "defaults active to false" do
      changeset = PolicyVersion.changeset(%PolicyVersion{}, @valid_attrs)
      assert Ecto.Changeset.get_field(changeset, :active) == false
    end
  end

  describe "activate/1" do
    test "returns changeset with active set to true" do
      version = %PolicyVersion{
        policy_id: Ecto.UUID.generate(),
        version: "1.0.0",
        cost_fp: 10.0,
        cost_fn: 100.0,
        profile: :balanced,
        tests: [:ks],
        calibration_method: :platt,
        active: false
      }

      changeset = PolicyVersion.activate(version)
      assert Ecto.Changeset.get_change(changeset, :active) == true
    end
  end
end
