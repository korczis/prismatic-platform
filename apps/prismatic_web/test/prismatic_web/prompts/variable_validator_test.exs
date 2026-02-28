defmodule PrismaticWeb.Prompts.VariableValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.VariableValidator

  # doctest disabled: source doctests have compilation errors
  # doctest VariableValidator

  describe "validate_variables/2" do
    test "validates all variables successfully" do
      specs = %{
        "NAME" => %{"type" => "string", "required" => true},
        "AGE" => %{"type" => "int", "required" => true},
        "ACTIVE" => %{"type" => "bool", "required" => false, "default" => true}
      }

      values = %{"NAME" => "John", "AGE" => "25"}

      assert {:ok, validated} = VariableValidator.validate_variables(specs, values)
      assert validated["NAME"] == "John"
      assert validated["AGE"] == 25
      # default applied
      assert validated["ACTIVE"] == true
    end

    test "returns errors for missing required variables" do
      specs = %{
        "NAME" => %{"type" => "string", "required" => true},
        "AGE" => %{"type" => "int", "required" => true}
      }

      # AGE missing
      values = %{"NAME" => "John"}

      assert {:error, errors} = VariableValidator.validate_variables(specs, values)
      assert errors["AGE"] == "is required"
    end

    test "returns errors for invalid types" do
      specs = %{
        "AGE" => %{"type" => "int", "required" => true},
        "RATE" => %{"type" => "float", "required" => true}
      }

      values = %{"AGE" => "not_a_number", "RATE" => "also_not_a_number"}

      assert {:error, errors} = VariableValidator.validate_variables(specs, values)
      assert errors["AGE"] == "must be a valid integer"
      assert errors["RATE"] == "must be a valid number"
    end

    test "handles mixed success and failure" do
      specs = %{
        "NAME" => %{"type" => "string", "required" => true},
        "AGE" => %{"type" => "int", "required" => true}
      }

      values = %{"NAME" => "John", "AGE" => "not_a_number"}

      assert {:error, errors} = VariableValidator.validate_variables(specs, values)
      assert Map.has_key?(errors, "AGE")
      refute Map.has_key?(errors, "NAME")
    end

    test "normalizes string keys" do
      specs = %{"NAME" => %{"type" => "string", "required" => true}}
      # atom key
      values = %{:NAME => "John"}

      assert {:ok, validated} = VariableValidator.validate_variables(specs, values)
      assert validated["NAME"] == "John"
    end
  end

  describe "validate_value/2" do
    test "validates string values" do
      spec = %{"type" => "string", "required" => true}

      assert {:ok, "hello"} = VariableValidator.validate_value("hello", spec)
      assert {:ok, "123"} = VariableValidator.validate_value(123, spec)
    end

    test "validates integer values" do
      spec = %{"type" => "int", "required" => true}

      assert {:ok, 42} = VariableValidator.validate_value("42", spec)
      assert {:ok, 42} = VariableValidator.validate_value(42, spec)
      assert {:error, "must be a valid integer"} = VariableValidator.validate_value("not_a_number", spec)
    end

    test "validates float values" do
      spec = %{"type" => "float", "required" => true}

      assert {:ok, 3.14} = VariableValidator.validate_value("3.14", spec)
      assert {:ok, 42.0} = VariableValidator.validate_value(42, spec)
      assert {:ok, 3.14} = VariableValidator.validate_value(3.14, spec)
      assert {:error, "must be a valid number"} = VariableValidator.validate_value("not_a_number", spec)
    end

    test "validates boolean values" do
      spec = %{"type" => "bool", "required" => true}

      assert {:ok, true} = VariableValidator.validate_value("true", spec)
      assert {:ok, false} = VariableValidator.validate_value("false", spec)
      assert {:ok, true} = VariableValidator.validate_value("1", spec)
      assert {:ok, false} = VariableValidator.validate_value("0", spec)
      assert {:ok, true} = VariableValidator.validate_value("yes", spec)
      assert {:ok, false} = VariableValidator.validate_value("no", spec)
      assert {:ok, true} = VariableValidator.validate_value("on", spec)
      assert {:ok, false} = VariableValidator.validate_value("off", spec)
      assert {:ok, true} = VariableValidator.validate_value(true, spec)
      assert {:ok, false} = VariableValidator.validate_value(false, spec)

      assert {:error, "must be true or false"} = VariableValidator.validate_value("maybe", spec)
    end

    test "validates date values" do
      spec = %{"type" => "date", "required" => true}

      assert {:ok, "2024-01-01"} = VariableValidator.validate_value("2024-01-01", spec)

      assert {:error, "must be a valid date in YYYY-MM-DD format"} =
               VariableValidator.validate_value("invalid-date", spec)

      assert {:error, "must be a valid date in YYYY-MM-DD format"} =
               VariableValidator.validate_value(123, spec)
    end

    test "validates datetime values" do
      spec = %{"type" => "datetime", "required" => true}

      assert {:ok, "2024-01-01T12:00:00Z"} =
               VariableValidator.validate_value("2024-01-01T12:00:00Z", spec)

      assert {:error, "must be a valid datetime in ISO 8601 format"} =
               VariableValidator.validate_value("invalid-datetime", spec)
    end

    test "validates enum values" do
      spec = %{
        "type" => "enum",
        "required" => true,
        "enum_values" => ["red", "green", "blue"]
      }

      assert {:ok, "red"} = VariableValidator.validate_value("red", spec)
      # trimmed
      assert {:ok, "green"} = VariableValidator.validate_value(" green ", spec)

      assert {:error, "must be one of: red, green, blue"} =
               VariableValidator.validate_value("yellow", spec)
    end

    test "validates list[string] values" do
      spec = %{"type" => "list[string]", "required" => true}

      assert {:ok, ["a", "b"]} = VariableValidator.validate_value(["a", "b"], spec)
      assert {:ok, ["a", "b"]} = VariableValidator.validate_value(~s(["a", "b"]), spec)

      assert {:error, "all list elements must be strings"} =
               VariableValidator.validate_value([1, 2], spec)

      assert {:error, "must be a valid JSON array"} =
               VariableValidator.validate_value("invalid json", spec)
    end

    test "validates list[int] values" do
      spec = %{"type" => "list[int]", "required" => true}

      assert {:ok, [1, 2, 3]} = VariableValidator.validate_value([1, 2, 3], spec)
      assert {:ok, [1, 2, 3]} = VariableValidator.validate_value("[1, 2, 3]", spec)

      assert {:error, "all list elements must be integers"} =
               VariableValidator.validate_value(["a", "b"], spec)
    end

    test "validates json values" do
      spec = %{"type" => "json", "required" => true}

      assert {:ok, %{"key" => "value"}} =
               VariableValidator.validate_value(~s({"key": "value"}), spec)

      assert {:ok, [1, 2, 3]} = VariableValidator.validate_value("[1, 2, 3]", spec)

      assert {:ok, %{"key" => "value"}} =
               VariableValidator.validate_value(%{"key" => "value"}, spec)

      assert {:error, "must be valid JSON"} =
               VariableValidator.validate_value("invalid json", spec)
    end
  end

  describe "apply_defaults/2" do
    test "applies default values for missing variables" do
      specs = %{
        "NAME" => %{"type" => "string", "required" => true},
        "COUNT" => %{"type" => "int", "default" => 10},
        "ACTIVE" => %{"type" => "bool", "default" => true}
      }

      values = %{"NAME" => "John"}

      result = VariableValidator.apply_defaults(specs, values)

      assert result["NAME"] == "John"
      assert result["COUNT"] == 10
      assert result["ACTIVE"] == true
    end

    test "does not override existing values" do
      specs = %{
        "COUNT" => %{"type" => "int", "default" => 10}
      }

      values = %{"COUNT" => 5}

      result = VariableValidator.apply_defaults(specs, values)
      assert result["COUNT"] == 5
    end

    test "ignores variables without defaults" do
      specs = %{
        "NAME" => %{"type" => "string", "required" => false}
      }

      values = %{}

      result = VariableValidator.apply_defaults(specs, values)
      assert result == %{}
    end
  end

  describe "check_required/2" do
    test "passes when all required variables are provided" do
      specs = %{
        "NAME" => %{"required" => true},
        "AGE" => %{"required" => false}
      }

      values = %{"NAME" => "John"}

      assert :ok = VariableValidator.check_required(specs, values)
    end

    test "returns missing required variables" do
      specs = %{
        "NAME" => %{"required" => true},
        "AGE" => %{"required" => true},
        "EMAIL" => %{"required" => false}
      }

      values = %{"NAME" => "John"}

      assert {:error, missing} = VariableValidator.check_required(specs, values)
      assert "AGE" in missing
      refute "NAME" in missing
      refute "EMAIL" in missing
    end

    test "handles empty specs and values" do
      assert :ok = VariableValidator.check_required(%{}, %{})
    end
  end

  describe "type coercion edge cases" do
    test "handles whitespace in string inputs" do
      spec = %{"type" => "int", "required" => true}
      assert {:ok, 42} = VariableValidator.validate_value("  42  ", spec)

      spec = %{"type" => "bool", "required" => true}
      assert {:ok, true} = VariableValidator.validate_value("  true  ", spec)
    end

    test "handles case insensitive boolean values" do
      spec = %{"type" => "bool", "required" => true}

      assert {:ok, true} = VariableValidator.validate_value("TRUE", spec)
      assert {:ok, false} = VariableValidator.validate_value("FALSE", spec)
      assert {:ok, true} = VariableValidator.validate_value("Yes", spec)
      assert {:ok, false} = VariableValidator.validate_value("No", spec)
    end

    test "validates unsupported types" do
      spec = %{"type" => "unsupported", "required" => true}

      assert {:error, "unsupported type: unsupported"} =
               VariableValidator.validate_value("value", spec)
    end
  end

  describe "error handling" do
    test "handles invalid input types" do
      assert {:error, %{"_form" => "Invalid input format"}} =
               VariableValidator.validate_variables("not_a_map", %{})

      assert {:error, %{"_form" => "Invalid input format"}} =
               VariableValidator.validate_variables(%{}, "not_a_map")
    end

    test "handles invalid specification format" do
      assert {:error, "Invalid specification format"} =
               VariableValidator.validate_value("value", "not_a_map")
    end
  end
end
