defmodule PrismaticTestVersioning.ValidationTest do
  use ExUnit.Case, async: false

  alias PrismaticTestVersioning.{Validation, Loader, Cache}

  setup do
    Cache.clear_all()
    {:ok, _} = Loader.load_version("v1")
    :ok
  end

  describe "validate_all/1" do
    test "validates v1 fixtures successfully" do
      result = Validation.validate_all("v1")

      assert {:ok, :valid} = result
    end
  end

  describe "validate_fixture/2" do
    test "validates valid query fixture" do
      fixture = %{
        "id" => "test-001",
        "name" => "Test Query",
        "input" => %{"key" => "value"},
        "expected_output" => %{"status" => "success"}
      }

      assert :ok = Validation.validate_fixture(fixture, :queries)
    end

    test "rejects query without id" do
      fixture = %{
        "name" => "Test Query",
        "input" => %{}
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :queries)
      assert error.error == {:missing_required_fields, ["id"]}
    end

    test "rejects query without name" do
      fixture = %{
        "id" => "test-001",
        "input" => %{}
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :queries)
      assert error.error == {:missing_required_fields, ["name"]}
    end

    test "validates valid response fixture" do
      fixture = %{
        "id" => "response-001",
        "fixture_id" => "query-001",
        "status" => "success",
        "data" => %{}
      }

      assert :ok = Validation.validate_fixture(fixture, :responses)
    end

    test "rejects response without fixture_id" do
      fixture = %{
        "id" => "response-001",
        "status" => "success"
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :responses)
      assert error.error == {:missing_required_fields, ["fixture_id"]}
    end

    test "validates valid scenario fixture" do
      fixture = %{
        "id" => "scenario-001",
        "name" => "Test Scenario",
        "steps" => [
          %{"action" => "step1", "expected" => %{}}
        ]
      }

      assert :ok = Validation.validate_fixture(fixture, :scenarios)
    end

    test "rejects scenario without steps" do
      fixture = %{
        "id" => "scenario-001",
        "name" => "Test Scenario"
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :scenarios)
      assert error.error == {:missing_required_fields, ["steps"]}
    end

    test "rejects scenario with empty steps" do
      fixture = %{
        "id" => "scenario-001",
        "name" => "Test Scenario",
        "steps" => []
      }

      # Empty steps should fail structure validation
      assert {:error, error} = Validation.validate_fixture(fixture, :scenarios)
      assert match?({:invalid_steps, _}, error.error)
    end

    test "rejects scenario step without action" do
      fixture = %{
        "id" => "scenario-001",
        "name" => "Test Scenario",
        "steps" => [
          %{"expected" => %{}}
        ]
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :scenarios)
      assert match?({:invalid_steps, _}, error.error)
    end
  end

  describe "get_schema/1" do
    test "returns query schema" do
      schema = Validation.get_schema(:queries)

      assert schema["type"] == "object"
      assert "id" in schema["required"]
      assert "name" in schema["required"]
    end

    test "returns response schema" do
      schema = Validation.get_schema(:responses)

      assert schema["type"] == "object"
      assert "id" in schema["required"]
      assert "fixture_id" in schema["required"]
    end

    test "returns scenario schema" do
      schema = Validation.get_schema(:scenarios)

      assert schema["type"] == "object"
      assert "id" in schema["required"]
      assert "name" in schema["required"]
      assert "steps" in schema["required"]
    end
  end

  describe "type validation" do
    test "validates string fields" do
      fixture = %{
        "id" => 123,  # Should be string
        "name" => "Test"
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :queries)
      assert match?({:type_errors, _}, error.error)
    end

    test "validates array fields" do
      fixture = %{
        "id" => "test-001",
        "name" => "Test",
        "tags" => "not-an-array"  # Should be array
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :queries)
      assert match?({:type_errors, _}, error.error)
    end

    test "validates object fields" do
      fixture = %{
        "id" => "test-001",
        "name" => "Test",
        "input" => "not-an-object"  # Should be object
      }

      assert {:error, error} = Validation.validate_fixture(fixture, :queries)
      assert match?({:type_errors, _}, error.error)
    end
  end
end
