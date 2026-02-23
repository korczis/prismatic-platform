defmodule AiDrift.PolicyTest do
  use ExUnit.Case, async: true

  alias AiDrift.Policy

  @valid_attrs %{
    version: "1.0.0",
    cost_fp: 10.0,
    cost_fn: 100.0,
    profile: :balanced,
    tests: [:ks, :psi],
    calibration_method: :platt
  }

  describe "new/1" do
    test "creates policy with derived threshold" do
      assert {:ok, policy} = Policy.new(@valid_attrs)
      assert policy.version == "1.0.0"
      assert policy.derived_threshold > 0.0
      assert policy.derived_threshold < 1.0
      assert policy.profile == :balanced
      assert policy.tests == [:ks, :psi]
      assert policy.calibration_method == :platt
      assert %DateTime{} = policy.created_at
    end

    test "balanced profile with equal costs gives 0.5 threshold" do
      attrs = %{@valid_attrs | cost_fp: 50.0, cost_fn: 50.0}
      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.derived_threshold, 0.5, 0.001
    end

    test "conservative profile floors at 0.8" do
      attrs = %{@valid_attrs | profile: :conservative, cost_fp: 1.0, cost_fn: 100.0}
      {:ok, policy} = Policy.new(attrs)
      assert policy.derived_threshold >= 0.8
    end

    test "aggressive profile floors at 0.3" do
      attrs = %{@valid_attrs | profile: :aggressive, cost_fp: 50.0, cost_fn: 50.0}
      {:ok, policy} = Policy.new(attrs)
      assert policy.derived_threshold >= 0.3
    end

    test "conservative profile with high FP cost uses cost-derived threshold" do
      attrs = %{@valid_attrs | profile: :conservative, cost_fp: 100.0, cost_fn: 10.0}
      {:ok, policy} = Policy.new(attrs)
      # cost-derived = 100/(100+10) = 0.909, which is > 0.8 floor
      assert_in_delta policy.derived_threshold, 100.0 / 110.0, 0.001
    end

    test "rejects missing version" do
      assert {:error, _} = Policy.new(Map.delete(@valid_attrs, :version))
    end

    test "rejects invalid profile" do
      assert {:error, _} = Policy.new(%{@valid_attrs | profile: :invalid})
    end

    test "rejects empty tests" do
      assert {:error, _} = Policy.new(%{@valid_attrs | tests: []})
    end

    test "rejects invalid test id" do
      assert {:error, _} = Policy.new(%{@valid_attrs | tests: [:invalid]})
    end

    test "rejects invalid calibration method" do
      assert {:error, _} = Policy.new(%{@valid_attrs | calibration_method: :invalid})
    end

    test "rejects zero costs" do
      assert {:error, _} = Policy.new(%{@valid_attrs | cost_fp: 0.0})
    end
  end

  describe "profile_floor/1" do
    test "conservative" do
      assert Policy.profile_floor(:conservative) == 0.8
    end

    test "balanced" do
      assert Policy.profile_floor(:balanced) == 0.5
    end

    test "aggressive" do
      assert Policy.profile_floor(:aggressive) == 0.3
    end
  end
end
