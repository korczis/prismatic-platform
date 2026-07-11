defmodule Prismatic.PromptLibrary.VariableValidatorTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.VariableValidator

  defp schema(spec), do: %{"x" => spec}

  describe "resource limits" do
    test "rejects a variable_schema declaring more than the max variable count" do
      huge_schema =
        Map.new(1..201, fn i -> {"v#{i}", %{"type" => "string", "required" => false}} end)

      assert {:error, %Error{code: :invalid_variable_schema}} =
               VariableValidator.validate(huge_schema, %{})
    end

    test "accepts a variable_schema at exactly the max variable count" do
      at_limit_schema =
        Map.new(1..200, fn i -> {"v#{i}", %{"type" => "string", "required" => false}} end)

      assert {:ok, _} = VariableValidator.validate(at_limit_schema, %{})
    end

    test "rejects a string value exceeding the max byte size" do
      huge_value = String.duplicate("a", 1_000_001)

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => huge_value})
    end

    test "accepts a string value at exactly the max byte size" do
      at_limit_value = String.duplicate("a", 1_000_000)

      assert {:ok, %{"x" => ^at_limit_value}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => at_limit_value})
    end
  end

  describe "string / text" do
    test "accepts a binary" do
      assert {:ok, %{"x" => "hi"}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => "hi"})
    end

    test "rejects a non-binary" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => 42})
    end

    test "enforces min_length / max_length" do
      spec = %{"type" => "string", "constraints" => %{"min_length" => 2, "max_length" => 4}}
      assert {:ok, %{"x" => "abc"}} = VariableValidator.validate(schema(spec), %{"x" => "abc"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "a"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "abcde"})
    end

    test "enforces a regex pattern" do
      spec = %{"type" => "string", "constraints" => %{"pattern" => "^[a-z]+$"}}
      assert {:ok, %{"x" => "abc"}} = VariableValidator.validate(schema(spec), %{"x" => "abc"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "ABC"})
    end

    test "text behaves like string" do
      assert {:ok, %{"x" => "multi\nline"}} =
               VariableValidator.validate(schema(%{"type" => "text"}), %{"x" => "multi\nline"})
    end
  end

  describe "integer" do
    test "accepts an integer" do
      assert {:ok, %{"x" => 7}} =
               VariableValidator.validate(schema(%{"type" => "integer"}), %{"x" => 7})
    end

    test "coerces a clean binary" do
      assert {:ok, %{"x" => 7}} =
               VariableValidator.validate(schema(%{"type" => "integer"}), %{"x" => "7"})
    end

    test "rejects a non-clean binary and a float" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "integer"}), %{"x" => "7abc"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "integer"}), %{"x" => 1.5})
    end

    test "enforces min / max" do
      spec = %{"type" => "integer", "constraints" => %{"min" => 1, "max" => 10}}
      assert {:ok, %{"x" => 5}} = VariableValidator.validate(schema(spec), %{"x" => 5})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => 0})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => 11})
    end
  end

  describe "float" do
    test "accepts float, integer and a parseable binary" do
      assert {:ok, %{"x" => 1.5}} =
               VariableValidator.validate(schema(%{"type" => "float"}), %{"x" => 1.5})

      assert {:ok, %{"x" => 2.0}} =
               VariableValidator.validate(schema(%{"type" => "float"}), %{"x" => 2})

      assert {:ok, %{"x" => 3.25}} =
               VariableValidator.validate(schema(%{"type" => "float"}), %{"x" => "3.25"})
    end

    test "rejects garbage" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "float"}), %{"x" => "abc"})
    end
  end

  describe "decimal" do
    test "coerces integer, float, binary and Decimal to Decimal" do
      assert {:ok, %{"x" => %Decimal{}}} =
               VariableValidator.validate(schema(%{"type" => "decimal"}), %{"x" => 3})

      assert {:ok, %{"x" => %Decimal{}}} =
               VariableValidator.validate(schema(%{"type" => "decimal"}), %{"x" => 3.5})

      assert {:ok, %{"x" => %Decimal{}}} =
               VariableValidator.validate(schema(%{"type" => "decimal"}), %{"x" => "3.5"})

      d = Decimal.new("9.9")

      assert {:ok, %{"x" => ^d}} =
               VariableValidator.validate(schema(%{"type" => "decimal"}), %{"x" => d})
    end

    test "rejects garbage and enforces decimal bounds" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "decimal"}), %{"x" => "nope"})

      spec = %{"type" => "decimal", "constraints" => %{"min" => 1, "max" => 10}}
      assert {:ok, _} = VariableValidator.validate(schema(spec), %{"x" => "5"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "0.5"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "10.5"})
    end
  end

  describe "boolean" do
    test "accepts true / false only, no string coercion" do
      assert {:ok, %{"x" => true}} =
               VariableValidator.validate(schema(%{"type" => "boolean"}), %{"x" => true})

      assert {:ok, %{"x" => false}} =
               VariableValidator.validate(schema(%{"type" => "boolean"}), %{"x" => false})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "boolean"}), %{"x" => "true"})
    end
  end

  describe "enum" do
    test "accepts a member and rejects a non-member" do
      spec = %{"type" => "enum", "constraints" => %{"allowed_values" => ["a", "b"]}}
      assert {:ok, %{"x" => "a"}} = VariableValidator.validate(schema(spec), %{"x" => "a"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => "z"})
    end

    test "fails safely (invalid_variable) when allowed_values is missing" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "enum"}), %{"x" => "a"})
    end
  end

  describe "list" do
    test "requires a list" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "list"}), %{"x" => "not a list"})
    end

    test "validates and coerces items against the item type" do
      spec = %{"type" => "list", "constraints" => %{"items" => "integer"}}

      assert {:ok, %{"x" => [1, 2, 3]}} =
               VariableValidator.validate(schema(spec), %{"x" => [1, "2", 3]})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => [1, "bad"]})
    end

    test "enforces element-count bounds" do
      spec = %{"type" => "list", "constraints" => %{"min_length" => 1, "max_length" => 2}}
      assert {:ok, _} = VariableValidator.validate(schema(spec), %{"x" => ["a"]})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => []})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(spec), %{"x" => ["a", "b", "c"]})
    end
  end

  describe "map / json" do
    test "map requires a map" do
      assert {:ok, %{"x" => %{"k" => 1}}} =
               VariableValidator.validate(schema(%{"type" => "map"}), %{"x" => %{"k" => 1}})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "map"}), %{"x" => "nope"})
    end

    test "json accepts a decoded map and decodes a binary" do
      assert {:ok, %{"x" => %{"k" => 1}}} =
               VariableValidator.validate(schema(%{"type" => "json"}), %{"x" => %{"k" => 1}})

      assert {:ok, %{"x" => %{"k" => 1}}} =
               VariableValidator.validate(schema(%{"type" => "json"}), %{"x" => ~s({"k":1})})
    end

    test "json rejects an unparseable binary" do
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "json"}), %{"x" => "{not json"})
    end
  end

  describe "date / datetime / uuid / url / email" do
    test "date accepts a Date struct and ISO8601 binary" do
      assert {:ok, %{"x" => ~D[2026-07-11]}} =
               VariableValidator.validate(schema(%{"type" => "date"}), %{"x" => "2026-07-11"})

      assert {:ok, %{"x" => ~D[2026-07-11]}} =
               VariableValidator.validate(schema(%{"type" => "date"}), %{"x" => ~D[2026-07-11]})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "date"}), %{"x" => "2026-13-40"})
    end

    test "datetime accepts an ISO8601 binary" do
      assert {:ok, %{"x" => %DateTime{}}} =
               VariableValidator.validate(schema(%{"type" => "datetime"}), %{
                 "x" => "2026-07-11T10:00:00Z"
               })

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "datetime"}), %{
                 "x" => "not-a-datetime"
               })
    end

    test "uuid accepts the 8-4-4-4-12 shape" do
      assert {:ok, _} =
               VariableValidator.validate(schema(%{"type" => "uuid"}), %{
                 "x" => "550e8400-e29b-41d4-a716-446655440000"
               })

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "uuid"}), %{"x" => "not-a-uuid"})
    end

    test "url requires scheme and host" do
      assert {:ok, _} =
               VariableValidator.validate(schema(%{"type" => "url"}), %{
                 "x" => "https://example.com/p"
               })

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "url"}), %{"x" => "not a url"})
    end

    test "email requires local@domain.tld" do
      assert {:ok, _} =
               VariableValidator.validate(schema(%{"type" => "email"}), %{"x" => "a@b.co"})

      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(schema(%{"type" => "email"}), %{"x" => "nope"})
    end
  end

  describe "presence / defaults" do
    test "missing required (no default) is :missing_variable" do
      assert {:error, %Error{code: :missing_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{})
    end

    test "required defaults to true when the key is absent from the spec" do
      assert {:error, %Error{code: :missing_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{})
    end

    test "missing with a default applies the default" do
      spec = %{"type" => "string", "default" => "fallback"}
      assert {:ok, %{"x" => "fallback"}} = VariableValidator.validate(schema(spec), %{})
    end

    test "optional missing with no default resolves to nil" do
      spec = %{"type" => "string", "required" => false}
      assert {:ok, %{"x" => nil}} = VariableValidator.validate(schema(spec), %{})
    end

    test "present nil for a required variable is :missing_variable" do
      assert {:error, %Error{code: :missing_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => nil})
    end

    test "present nil for an optional variable resolves to nil (does not use default)" do
      spec = %{"type" => "string", "required" => false, "default" => "d"}
      assert {:ok, %{"x" => nil}} = VariableValidator.validate(schema(spec), %{"x" => nil})
    end

    test "present false is a valid present value" do
      assert {:ok, %{"x" => false}} =
               VariableValidator.validate(schema(%{"type" => "boolean"}), %{"x" => false})
    end

    test "present empty string is a valid present value" do
      assert {:ok, %{"x" => ""}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{"x" => ""})
    end
  end

  describe "unknown variables" do
    test "rejected by default (strict)" do
      assert {:error, %Error{code: :unknown_variable}} =
               VariableValidator.validate(schema(%{"type" => "string"}), %{
                 "x" => "ok",
                 "extra" => "boom"
               })
    end

    test "allowed when permissive: true" do
      assert {:ok, %{"x" => "ok"}} =
               VariableValidator.validate(
                 schema(%{"type" => "string"}),
                 %{"x" => "ok", "extra" => "ignored"},
                 permissive: true
               )
    end
  end

  describe "error aggregation" do
    test "collects multiple simultaneous errors, ordered by variable name" do
      vschema = %{
        "b" => %{"type" => "integer"},
        "a" => %{"type" => "string"}
      }

      assert {:error, %Error{details: %{errors: errors}}} =
               VariableValidator.validate(vschema, %{"a" => 1, "b" => "x"})

      assert Enum.map(errors, & &1.variable) == ["a", "b"]
    end

    test "top-level code is homogeneous class when all errors share it" do
      vschema = %{"a" => %{"type" => "string"}, "b" => %{"type" => "string"}}

      assert {:error, %Error{code: :missing_variable}} =
               VariableValidator.validate(vschema, %{})
    end

    test "top-level code is invalid_variable when codes are mixed" do
      vschema = %{"a" => %{"type" => "string"}}
      # a missing (missing_variable) + unknown key (unknown_variable) => mixed
      assert {:error, %Error{code: :invalid_variable}} =
               VariableValidator.validate(vschema, %{"extra" => 1})
    end
  end

  describe "redact/2 and sensitive handling" do
    test "masks sensitive fields, leaves others" do
      vschema = %{
        "secret" => %{"type" => "string", "sensitive" => true},
        "public" => %{"type" => "string"}
      }

      {:ok, resolved} =
        VariableValidator.validate(vschema, %{"secret" => "hunter2", "public" => "ok"})

      assert VariableValidator.redact(vschema, resolved) == %{
               "secret" => "[REDACTED]",
               "public" => "ok"
             }
    end

    test "never echoes a raw sensitive value in an error" do
      vschema = %{"secret" => %{"type" => "integer", "sensitive" => true}}

      assert {:error, %Error{} = err} =
               VariableValidator.validate(vschema, %{"secret" => "TOPSECRET-XYZ"})

      refute inspect(err) =~ "TOPSECRET-XYZ"
    end
  end

  describe "property: never raises" do
    property "arbitrary supplied maps come back as {:ok, _} or {:error, %Error{}}, never crash" do
      type_gen =
        StreamData.member_of(~w(string integer float boolean list map json date uuid url email))

      value_gen =
        StreamData.one_of([
          StreamData.integer(),
          StreamData.float(),
          StreamData.boolean(),
          StreamData.binary(),
          StreamData.constant(nil),
          StreamData.list_of(StreamData.integer(), max_length: 3),
          StreamData.map_of(StreamData.string(:alphanumeric), StreamData.integer(), max_length: 3)
        ])

      check all(
              type <- type_gen,
              supplied <-
                StreamData.map_of(StreamData.string(:alphanumeric), value_gen, max_length: 4),
              required <- StreamData.boolean()
            ) do
        vschema = %{"x" => %{"type" => type, "required" => required}}

        result = VariableValidator.validate(vschema, supplied)

        assert match?({:ok, _}, result) or match?({:error, %Error{}}, result)
      end
    end
  end
end
