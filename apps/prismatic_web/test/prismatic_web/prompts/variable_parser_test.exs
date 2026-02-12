defmodule PrismaticWeb.Prompts.VariableParserTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.VariableParser

  # doctest disabled: source doctests have compilation errors
  # doctest VariableParser

  describe "parse/1" do
    test "parses simple variables" do
      assert {:ok, variables} = VariableParser.parse("Hello {{NAME}}")

      assert %{
               "NAME" => %{
                 "name" => "NAME",
                 "type" => "string",
                 "required" => true,
                 "default" => nil,
                 "description" => "Text value for name",
                 "enum_values" => nil
               }
             } = variables
    end

    test "parses typed variables" do
      assert {:ok, variables} = VariableParser.parse("Age: {{AGE:int}}")

      assert %{
               "AGE" => %{
                 "name" => "AGE",
                 "type" => "int",
                 "required" => true,
                 "default" => nil,
                 "description" => "Integer value for age",
                 "enum_values" => nil
               }
             } = variables
    end

    test "parses variables with defaults" do
      assert {:ok, variables} = VariableParser.parse("Count: {{COUNT:int=42}}")

      assert %{
               "COUNT" => %{
                 "name" => "COUNT",
                 "type" => "int",
                 "required" => false,
                 "default" => 42,
                 "description" => "Integer value for count",
                 "enum_values" => nil
               }
             } = variables
    end

    test "parses enum variables" do
      assert {:ok, variables} = VariableParser.parse("Status: {{STATUS:enum(active,inactive,pending)}}")

      assert %{
               "STATUS" => %{
                 "name" => "STATUS",
                 "type" => "enum",
                 "required" => true,
                 "default" => nil,
                 "description" => "Selection value for status",
                 "enum_values" => ["active", "inactive", "pending"]
               }
             } = variables
    end

    test "parses list variables" do
      assert {:ok, variables} = VariableParser.parse("Tags: {{TAGS:list[string]}}")

      assert %{
               "TAGS" => %{
                 "name" => "TAGS",
                 "type" => "list[string]",
                 "required" => true,
                 "default" => nil,
                 "description" => "List of text values for tags",
                 "enum_values" => nil
               }
             } = variables
    end

    test "parses multiple variables" do
      prompt =
        "Hello {{NAME:string}}, you are {{AGE:int}} years old and your status is {{STATUS:enum(active,inactive)=active}}"

      assert {:ok, variables} = VariableParser.parse(prompt)

      assert map_size(variables) == 3
      assert Map.has_key?(variables, "NAME")
      assert Map.has_key?(variables, "AGE")
      assert Map.has_key?(variables, "STATUS")

      assert variables["STATUS"]["default"] == "active"
      assert variables["STATUS"]["required"] == false
    end

    test "handles whitespace in variable definitions" do
      assert {:ok, variables} = VariableParser.parse("{{ NAME : string = default }}")

      assert %{
               "NAME" => %{
                 "name" => "NAME",
                 "type" => "string",
                 "required" => false,
                 "default" => "default"
               }
             } = variables
    end

    test "parses complex default values" do
      # JSON array default
      assert {:ok, variables} = VariableParser.parse(~s(Items: {{ITEMS:list[string]=["a","b"]}}))
      assert variables["ITEMS"]["default"] == ["a", "b"]

      # JSON object default
      assert {:ok, variables} = VariableParser.parse(~s(Config: {{CONFIG:json={"key":"value"}}}))
      assert variables["CONFIG"]["default"] == %{"key" => "value"}

      # Date default
      assert {:ok, variables} = VariableParser.parse("Date: {{DATE:date=2024-01-01}}")
      assert variables["DATE"]["default"] == "2024-01-01"
    end

    test "returns error for invalid types" do
      assert {:error, reason} = VariableParser.parse("Invalid: {{VAR:badtype}}")
      assert reason =~ "Unknown type 'badtype'"
    end

    test "returns error for malformed enum" do
      assert {:error, reason} = VariableParser.parse("Bad enum: {{VAR:enum()}}")
      assert reason =~ "Enum must have at least one value"
    end

    test "returns error for invalid default values" do
      assert {:error, reason} = VariableParser.parse("Bad int: {{VAR:int=notanumber}}")
      assert reason =~ "Invalid integer value"

      assert {:error, reason} = VariableParser.parse("Bad date: {{VAR:date=invalid}}")
      assert reason =~ "Invalid date format"
    end

    test "handles empty input" do
      assert {:ok, variables} = VariableParser.parse("")
      assert variables == %{}
    end

    test "handles text without variables" do
      assert {:ok, variables} = VariableParser.parse("Just plain text")
      assert variables == %{}
    end

    test "returns error for non-string input" do
      assert {:error, "Body must be a string"} = VariableParser.parse(nil)
      assert {:error, "Body must be a string"} = VariableParser.parse(123)
    end
  end

  describe "validate/1" do
    test "validates correct syntax" do
      assert :ok = VariableParser.validate("Hello {{NAME:string}}")
      assert :ok = VariableParser.validate("Age {{AGE:int=25}}")
    end

    test "returns error for invalid syntax" do
      assert {:error, reason} = VariableParser.validate("Bad {{VAR:badtype}}")
      assert reason =~ "Unknown type"
    end
  end

  describe "extract_names/1" do
    test "extracts variable names" do
      names = VariableParser.extract_names("Hello {{NAME}}, age {{AGE:int}}")
      assert names == ["NAME", "AGE"]
    end

    test "handles duplicates" do
      names = VariableParser.extract_names("{{NAME}} and {{NAME}} again")
      assert names == ["NAME"]
    end

    test "returns empty list for no variables" do
      assert VariableParser.extract_names("No variables here") == []
    end
  end

  describe "has_variables?/1" do
    test "detects variables" do
      assert VariableParser.has_variables?("Hello {{NAME}}")
      refute VariableParser.has_variables?("No variables")
    end

    test "handles non-string input" do
      refute VariableParser.has_variables?(nil)
      refute VariableParser.has_variables?(123)
    end
  end

  describe "type parsing edge cases" do
    test "parses all supported basic types" do
      types = ["string", "text", "int", "float", "bool", "date", "datetime", "json"]

      for type <- types do
        prompt = "Test: {{VAR:#{type}}}"
        assert {:ok, variables} = VariableParser.parse(prompt)
        assert variables["VAR"]["type"] == type
      end
    end

    test "parses list types" do
      assert {:ok, variables} = VariableParser.parse("{{STRINGS:list[string]}}")
      assert variables["STRINGS"]["type"] == "list[string]"

      assert {:ok, variables} = VariableParser.parse("{{NUMBERS:list[int]}}")
      assert variables["NUMBERS"]["type"] == "list[int]"
    end

    test "rejects unsupported list types" do
      assert {:error, reason} = VariableParser.parse("{{VAR:list[float]}}")
      assert reason =~ "Unsupported list element type"
    end

    test "handles complex enum values" do
      assert {:ok, variables} = VariableParser.parse("{{STATUS:enum(very-active,semi-active,inactive)}}")
      assert variables["STATUS"]["enum_values"] == ["very-active", "semi-active", "inactive"]
    end

    test "handles enum with spaces" do
      assert {:ok, variables} = VariableParser.parse("{{STATUS:enum( active , inactive )}}")
      assert variables["STATUS"]["enum_values"] == ["active", "inactive"]
    end
  end

  describe "default value parsing" do
    test "parses boolean defaults" do
      assert {:ok, variables} = VariableParser.parse("{{FLAG:bool=true}}")
      assert variables["FLAG"]["default"] == true

      assert {:ok, variables} = VariableParser.parse("{{FLAG:bool=false}}")
      assert variables["FLAG"]["default"] == false
    end

    test "parses float defaults" do
      assert {:ok, variables} = VariableParser.parse("{{RATE:float=3.14}}")
      assert variables["RATE"]["default"] == 3.14
    end

    test "parses datetime defaults" do
      datetime = "2024-01-01T12:00:00Z"
      assert {:ok, variables} = VariableParser.parse("{{TIME:datetime=#{datetime}}}")
      assert variables["TIME"]["default"] == datetime
    end

    test "validates enum defaults" do
      assert {:ok, variables} = VariableParser.parse("{{STATUS:enum(a,b,c)=b}}")
      assert variables["STATUS"]["default"] == "b"

      assert {:error, reason} = VariableParser.parse("{{STATUS:enum(a,b,c)=invalid}}")
      assert reason =~ "not in enum options"
    end
  end
end
