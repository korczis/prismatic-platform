defmodule PrismaticDd.Capital.OverrideStoreTest do
  use ExUnit.Case

  alias PrismaticDd.Capital.Override
  alias PrismaticDd.Capital.OverrideStore

  setup do
    # Use a unique temp directory per test
    tmp_dir = Path.join(System.tmp_dir!(), "prismatic_dd_override_test_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(tmp_dir)

    # Override the data_dir for testing
    original_data_dir = Application.get_env(:prismatic_dd, :data_dir)
    Application.put_env(:prismatic_dd, :data_dir, tmp_dir)

    on_exit(fn ->
      if original_data_dir do
        Application.put_env(:prismatic_dd, :data_dir, original_data_dir)
      else
        Application.delete_env(:prismatic_dd, :data_dir)
      end

      File.rm_rf!(tmp_dir)
    end)

    %{tmp_dir: tmp_dir}
  end

  defp build_override(case_id \\ "test-case-001", field \\ :recommendation) do
    {:ok, override} =
      Override.new(%{
        case_id: case_id,
        inputs_hash: "hash123",
        author: "analyst@example.com",
        field: field,
        original_value: :halt,
        override_value: :proceed,
        justification: "Risk assessment shows acceptable risk levels after detailed review."
      })

    override
  end

  describe "save/1" do
    test "saves an override to disk" do
      override = build_override()

      assert :ok = OverrideStore.save(override)
    end

    test "creates overrides directory if it doesn't exist" do
      override = build_override("new-case-dir")

      assert :ok = OverrideStore.save(override)
    end
  end

  describe "load/2" do
    test "loads a saved override" do
      override = build_override()
      :ok = OverrideStore.save(override)

      {:ok, loaded} = OverrideStore.load(override.case_id, override.id)

      assert loaded.id == override.id
      assert loaded.case_id == override.case_id
      assert loaded.author == override.author
      assert loaded.field == override.field
      assert loaded.justification == override.justification
    end

    test "returns not_found for non-existent override" do
      assert {:error, :not_found} = OverrideStore.load("no-case", "no-override")
    end

    test "preserves recommendation deserialization" do
      override = build_override()
      :ok = OverrideStore.save(override)

      {:ok, loaded} = OverrideStore.load(override.case_id, override.id)
      assert loaded.override_value == :proceed
    end
  end

  describe "list/1" do
    test "returns empty list when no overrides exist" do
      assert OverrideStore.list("empty-case") == []
    end

    test "lists all overrides for a case" do
      override1 = build_override("list-case", :recommendation)
      Process.sleep(10)
      override2 = build_override("list-case", :structural_fragility_score)

      :ok = OverrideStore.save(override1)
      :ok = OverrideStore.save(override2)

      overrides = OverrideStore.list("list-case")
      assert length(overrides) == 2
    end

    test "returns overrides sorted by creation time" do
      case_id = "sorted-case"
      override1 = build_override(case_id, :recommendation)
      Process.sleep(1100)
      override2 = build_override(case_id, :structural_fragility_score)

      :ok = OverrideStore.save(override1)
      :ok = OverrideStore.save(override2)

      overrides = OverrideStore.list(case_id)
      assert length(overrides) == 2

      [first, second] = overrides
      assert DateTime.compare(first.created_at, second.created_at) in [:lt, :eq]
    end

    test "does not include overrides from other cases" do
      override_a = build_override("case-A")
      override_b = build_override("case-B")

      :ok = OverrideStore.save(override_a)
      :ok = OverrideStore.save(override_b)

      overrides_a = OverrideStore.list("case-A")
      assert length(overrides_a) == 1
      assert hd(overrides_a).case_id == "case-A"
    end
  end

  describe "latest_for_field/2" do
    test "returns nil when no overrides exist" do
      assert OverrideStore.latest_for_field("empty-case", :recommendation) == nil
    end

    test "returns latest override for a specific field" do
      case_id = "latest-case"

      override1 = build_override(case_id, :recommendation)
      Process.sleep(1100)
      override2 = build_override(case_id, :recommendation)

      :ok = OverrideStore.save(override1)
      :ok = OverrideStore.save(override2)

      latest = OverrideStore.latest_for_field(case_id, :recommendation)
      assert latest != nil
      assert latest.id == override2.id
    end

    test "filters by field" do
      case_id = "filter-case"

      rec_override = build_override(case_id, :recommendation)

      {:ok, score_override} =
        Override.new(%{
          case_id: case_id,
          inputs_hash: "hash123",
          author: "analyst@example.com",
          field: :structural_fragility_score,
          original_value: 45,
          override_value: 30,
          justification: "Structural review completed with lower risk assessment."
        })

      :ok = OverrideStore.save(rec_override)
      :ok = OverrideStore.save(score_override)

      latest_rec = OverrideStore.latest_for_field(case_id, :recommendation)
      latest_score = OverrideStore.latest_for_field(case_id, :structural_fragility_score)

      assert latest_rec.field == :recommendation
      assert latest_score.field == :structural_fragility_score
    end
  end

  describe "count/1" do
    test "returns 0 for empty case" do
      assert OverrideStore.count("empty-case") == 0
    end

    test "returns correct count" do
      case_id = "count-case"

      override1 = build_override(case_id, :recommendation)
      override2 = build_override(case_id, :structural_fragility_score)

      :ok = OverrideStore.save(override1)
      :ok = OverrideStore.save(override2)

      assert OverrideStore.count(case_id) == 2
    end
  end
end
