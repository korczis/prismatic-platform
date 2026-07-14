defmodule Prismatic.PromptLibrary.OutputContractTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.OutputContract

  describe "nil / plain_text" do
    test "nil passes the raw text through" do
      assert {:ok, "anything"} = OutputContract.validate(nil, "anything")
    end

    test "plain_text passes the raw text through" do
      assert {:ok, "hello"} = OutputContract.validate(%{"type" => "plain_text"}, "hello")
    end
  end

  describe "json_object" do
    test "decodes valid JSON" do
      assert {:ok, %{"a" => 1}} = OutputContract.validate(%{"type" => "json_object"}, ~s({"a":1}))
    end

    test "rejects invalid JSON with :output_contract_error" do
      assert {:error, %Error{code: :output_contract_error}} =
               OutputContract.validate(%{"type" => "json_object"}, "{not json")
    end

    test "does not put the full raw_text in the message; snippet is bounded" do
      big = "{" <> String.duplicate("x", 5_000)

      assert {:error, %Error{message: message, details: %{snippet: snippet}}} =
               OutputContract.validate(%{"type" => "json_object"}, big)

      assert byte_size(message) < 200
      assert byte_size(snippet) <= 200
    end
  end

  describe "json_schema" do
    @schema %{
      "type" => "object",
      "properties" => %{"age" => %{"type" => "integer"}},
      "required" => ["age"]
    }

    test "accepts output conforming to the schema" do
      contract = %{"type" => "json_schema", "schema" => @schema}
      assert {:ok, %{"age" => 30}} = OutputContract.validate(contract, ~s({"age":30}))
    end

    test "rejects output violating the schema" do
      contract = %{"type" => "json_schema", "schema" => @schema}

      assert {:error, %Error{code: :output_contract_error, details: %{schema_errors: errors}}} =
               OutputContract.validate(contract, ~s({"age":"old"}))

      assert is_list(errors) and errors != []
    end

    test "rejects non-JSON output under a json_schema contract at the parse step" do
      contract = %{"type" => "json_schema", "schema" => @schema}

      assert {:error, %Error{code: :output_contract_error}} =
               OutputContract.validate(contract, "totally not json")
    end

    test "malformed json_schema contract (missing schema) fails safely" do
      assert {:error, %Error{code: :output_contract_error}} =
               OutputContract.validate(%{"type" => "json_schema"}, ~s({"age":1}))
    end
  end

  describe "unknown / malformed contract type" do
    test "unknown type is :output_contract_error, does not crash" do
      assert {:error, %Error{code: :output_contract_error, message: message}} =
               OutputContract.validate(%{"type" => "yaml"}, "x")

      assert message =~ "yaml"
    end

    test "contract map without a type is :output_contract_error" do
      assert {:error, %Error{code: :output_contract_error}} =
               OutputContract.validate(%{"foo" => "bar"}, "x")
    end
  end
end
