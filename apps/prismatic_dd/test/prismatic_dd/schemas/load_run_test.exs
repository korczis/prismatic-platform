defmodule PrismaticDd.Schemas.LoadRunTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.LoadRun

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{source_group: "forbes"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        source_group: "parliament",
        phase: "load",
        status: "running",
        fetch_version: 5,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        stats: %{"total" => 100, "new" => 15},
        error: nil
      }

      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert changeset.valid?
    end

    test "invalid without source_group" do
      attrs = %{phase: "fetch", status: "running"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_group
    end

    test "all valid phases accepted" do
      Enum.each(~w(fetch load full), fn phase ->
        attrs = %{source_group: "forbes", phase: phase}
        changeset = LoadRun.changeset(%LoadRun{}, attrs)
        assert changeset.valid?, "Phase #{phase} should be valid"
      end)
    end

    test "invalid phase rejected" do
      attrs = %{source_group: "forbes", phase: "invalid"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).phase
    end

    test "all valid statuses accepted" do
      Enum.each(~w(pending running completed failed cancelled), fn status ->
        attrs = %{source_group: "forbes", status: status}
        changeset = LoadRun.changeset(%LoadRun{}, attrs)
        assert changeset.valid?, "Status #{status} should be valid"
      end)
    end

    test "invalid status rejected" do
      attrs = %{source_group: "forbes", status: "invalid_status"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end

    test "invalid source_group rejected" do
      attrs = %{source_group: "invalid_group"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).source_group
    end

    test "default phase is full" do
      attrs = %{source_group: "forbes"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :phase) == "full"
    end

    test "default status is pending" do
      attrs = %{source_group: "forbes"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :status) == "pending"
    end

    test "default fetch_version is 1" do
      attrs = %{source_group: "forbes"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :fetch_version) == 1
    end

    test "stats can store complex map" do
      stats = %{
        "total" => 100,
        "new" => 15,
        "updated" => 3,
        "unchanged" => 80,
        "failed" => 2,
        "relationships_created" => 45
      }

      attrs = %{source_group: "forbes", stats: stats}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :stats) == stats
    end

    test "error field can store error message" do
      attrs = %{source_group: "forbes", status: "failed", error: "Connection timeout"}
      changeset = LoadRun.changeset(%LoadRun{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :error) == "Connection timeout"
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
