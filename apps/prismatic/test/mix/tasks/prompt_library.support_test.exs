defmodule Prismatic.PromptLibrary.CLI.SupportTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.CLI.Support
  alias Prismatic.PromptLibrary.Error

  @moduledoc """
  Unit tests for the shared CLI support module: argument parsing, file loading,
  exit-code mapping and struct-to-map conversion. These require no
  `Prismatic.PromptLibrary` facade.
  """

  describe "parse_var_pairs/1" do
    test "parses well-formed KEY=VALUE pairs into a string map" do
      assert {:ok, %{"a" => "1", "b" => "hello world"}} =
               Support.parse_var_pairs(["a=1", "b=hello world"])
    end

    test "keeps the '=' inside the value (parts: 2)" do
      assert {:ok, %{"expr" => "x=y=z"}} = Support.parse_var_pairs(["expr=x=y=z"])
    end

    test "empty list yields empty map" do
      assert {:ok, %{}} = Support.parse_var_pairs([])
    end

    test "reports the first malformed pair (no '=')" do
      assert {:error, "oops"} = Support.parse_var_pairs(["a=1", "oops", "b=2"])
    end

    test "reports a pair with an empty key" do
      assert {:error, "=novalue"} = Support.parse_var_pairs(["=novalue"])
    end
  end

  describe "read_variables_file/1" do
    @tag :tmp_dir
    test "loads a JSON object", %{tmp_dir: dir} do
      path = Path.join(dir, "vars.json")
      File.write!(path, ~s({"company": "Acme", "ico": "123"}))
      assert {:ok, %{"company" => "Acme", "ico" => "123"}} = Support.read_variables_file(path)
    end

    test "reports file-not-found" do
      assert {:error, message} = Support.read_variables_file("/nope/does-not-exist-xyz.json")
      assert message =~ "not found"
    end

    @tag :tmp_dir
    test "reports malformed JSON", %{tmp_dir: dir} do
      path = Path.join(dir, "bad.json")
      File.write!(path, "{not json")
      assert {:error, message} = Support.read_variables_file(path)
      assert message =~ "invalid JSON"
    end

    @tag :tmp_dir
    test "rejects a non-object JSON value", %{tmp_dir: dir} do
      path = Path.join(dir, "arr.json")
      File.write!(path, "[1,2,3]")
      assert {:error, message} = Support.read_variables_file(path)
      assert message =~ "must contain a JSON object"
    end
  end

  describe "read_json_object_file/1" do
    @tag :tmp_dir
    test "loads a spec object", %{tmp_dir: dir} do
      path = Path.join(dir, "spec.json")
      File.write!(path, ~s({"definition": {}, "version": {}}))
      assert {:ok, %{"definition" => %{}, "version" => %{}}} = Support.read_json_object_file(path)
    end

    test "reports missing spec file" do
      assert {:error, message} = Support.read_json_object_file("/nope/spec.json")
      assert message =~ "not found"
    end
  end

  describe "exit_code_for/1" do
    test "not_found family -> 3" do
      assert Support.exit_code_for(:not_found) == 3
      assert Support.exit_code_for(:version_not_found) == 3
    end

    test "validation family -> 4" do
      for code <- [
            :missing_variable,
            :unknown_variable,
            :invalid_variable,
            :invalid_variable_schema,
            :template_parse_error,
            :template_render_error,
            :output_contract_error
          ] do
        assert Support.exit_code_for(code) == 4
      end
    end

    test "conflict family -> 5" do
      assert Support.exit_code_for(:conflict) == 5
      assert Support.exit_code_for(:invalid_status_transition) == 5
    end

    test "unknown code -> 1" do
      assert Support.exit_code_for(:provider_error) == 1
    end

    test "accepts a full %Error{} struct" do
      assert Support.exit_code_for(Error.new(:not_found, "x")) == 3
    end
  end

  describe "definition_to_map/1 and version_to_map/1" do
    test "definition_to_map serialises scalar fields and ISO datetimes" do
      dt = ~U[2026-07-10 12:00:00.000000Z]

      definition = %{
        __struct__: Prismatic.PromptLibrary.Definition,
        id: "id-1",
        slug: "s",
        name: "N",
        description: nil,
        category: "cat",
        tags: ["a"],
        status: "draft",
        visibility: "private",
        owner_id: nil,
        tenant_id: nil,
        default_version_id: nil,
        inserted_at: dt,
        updated_at: dt
      }

      map = Support.definition_to_map(definition)
      assert map.slug == "s"
      assert map.inserted_at == "2026-07-10T12:00:00.000000Z"
      # JSON-encodable
      assert {:ok, _} = Jason.encode(map)
    end

    test "version_to_map is JSON-encodable" do
      version = %{
        __struct__: Prismatic.PromptLibrary.Version,
        id: "v-1",
        prompt_definition_id: "id-1",
        version: "1.0.0",
        schema_version: 1,
        system_template: nil,
        developer_template: nil,
        user_template: "hi {{name}}",
        assistant_prefill_template: nil,
        variable_schema: %{"name" => %{"type" => "string"}},
        defaults: %{},
        execution_defaults: %{},
        output_contract: nil,
        examples: [],
        changelog: nil,
        content_hash: nil,
        state: "draft",
        published_at: nil,
        published_by: nil,
        inserted_at: ~U[2026-07-10 12:00:00.000000Z]
      }

      map = Support.version_to_map(version)
      assert map.user_template == "hi {{name}}"
      assert {:ok, _} = Jason.encode(map)
    end
  end

  describe "messages_to_maps/1" do
    test "normalises role/content messages" do
      assert [%{role: :system, content: "a"}, %{role: :user, content: "b"}] =
               Support.messages_to_maps([
                 %{role: :system, content: "a"},
                 %{role: :user, content: "b"}
               ])
    end
  end
end
