defmodule PrismaticWeb.Schemas.ErrorTrackerErrorTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Schemas.ErrorTrackerError
  alias Prismatic.Repo

  @valid_attrs %{
    message: "Test error message",
    stacktrace: "stacktrace here",
    source: "test_source",
    context: %{"foo" => "bar"},
    occurred_at: DateTime.utc_now()
  }

  describe "schema and migration alignment" do
    test "schema fields match migration" do
      fields = ErrorTrackerError.__schema__(:fields)
      assert :id in fields
      assert :message in fields
      assert :stacktrace in fields
      assert :source in fields
      assert :context in fields
      assert :occurred_at in fields
      assert :inserted_at in fields
      assert :updated_at in fields
    end
  end

  describe "primary key autogeneration" do
    test "inserts without specifying id generates a valid id" do
      changeset = ErrorTrackerError.changeset(%ErrorTrackerError{}, Map.delete(@valid_attrs, :id))
      {:ok, record} = Repo.insert(changeset)
      assert record.id
      assert is_binary(record.id)
    end
  end

  describe "required fields and NOT NULL constraints" do
    test "missing required fields triggers validation errors" do
      changeset = ErrorTrackerError.changeset(%ErrorTrackerError{}, %{})
      refute changeset.valid?
      assert %{message: ["can't be blank"], occurred_at: ["can't be blank"]} = errors_on(changeset)
    end

    test "inserting with all required fields succeeds" do
      changeset = ErrorTrackerError.changeset(%ErrorTrackerError{}, @valid_attrs)
      assert changeset.valid?
      {:ok, record} = Repo.insert(changeset)
      assert record.message == @valid_attrs.message
      assert record.occurred_at
    end
  end

  describe "error reporting logic" do
    test "logs errors and does not trigger NOT NULL violations" do
      attrs = Map.put(@valid_attrs, :context, %{"module" => "TestModule"})
      changeset = ErrorTrackerError.changeset(%ErrorTrackerError{}, attrs)
      {:ok, record} = Repo.insert(changeset)
      assert record.context["module"] == "TestModule"
      assert record.message == "Test error message"
    end
  end
end
