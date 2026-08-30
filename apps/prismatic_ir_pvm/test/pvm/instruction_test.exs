defmodule PVM.InstructionTest do
  use ExUnit.Case, async: true

  alias PVM.Instruction

  doctest PVM.Instruction

  describe "new/1" do
    test "builds a struct with only :op given, defaulting metadata to an empty map" do
      instr = Instruction.new(op: :log)

      assert instr.op == :log
      assert instr.metadata == %{}
      assert instr.id == nil
    end

    test "explicit metadata overrides the default" do
      instr = Instruction.new(op: :log, metadata: %{trace_id: "abc"})

      assert instr.metadata == %{trace_id: "abc"}
    end

    test "raises when :op is omitted (enforced key)" do
      assert_raise ArgumentError, fn -> Instruction.new(id: "i1") end
    end
  end

  describe "from_map/1" do
    test "builds a struct from a fully string-keyed map" do
      assert Instruction.from_map(%{
               "op" => "read_data",
               "id" => "i1",
               "node_id" => "n1",
               "args" => %{"source" => "api"},
               "inputs" => [],
               "outputs" => ["r1"],
               "metadata" => %{}
             }) == %Instruction{
               op: :read_data,
               id: "i1",
               node_id: "n1",
               args: %{source: "api"},
               inputs: [],
               outputs: ["r1"],
               metadata: %{}
             }
    end

    test "builds a struct from an atom-keyed map" do
      assert Instruction.from_map(%{
               op: :transform,
               id: "i2",
               node_id: "n2",
               args: %{operation: "uppercase"},
               inputs: ["a"],
               outputs: ["b"],
               metadata: %{stage: 1}
             }) == %Instruction{
               op: :transform,
               id: "i2",
               node_id: "n2",
               args: %{operation: "uppercase"},
               inputs: ["a"],
               outputs: ["b"],
               metadata: %{stage: 1}
             }
    end

    test "defaults args/inputs/outputs/metadata when absent from the map" do
      instr = Instruction.from_map(%{"op" => "log", "id" => "i3", "node_id" => "n3"})

      assert instr.args == %{}
      assert instr.inputs == []
      assert instr.outputs == []
      assert instr.metadata == %{}
    end
  end

  describe "category/1" do
    test "core ops" do
      assert Instruction.category(Instruction.new(op: :read_data)) == :core
      assert Instruction.category(Instruction.new(op: :assert)) == :core
    end

    test "io_crawling ops" do
      assert Instruction.category(Instruction.new(op: :http_fetch)) == :io_crawling
      assert Instruction.category(Instruction.new(op: :timeout_handle)) == :io_crawling
    end

    test "extraction_parsing ops" do
      assert Instruction.category(Instruction.new(op: :parse_html)) == :extraction_parsing
      assert Instruction.category(Instruction.new(op: :schema_validate)) == :extraction_parsing
    end

    test "session_context ops" do
      assert Instruction.category(Instruction.new(op: :session_start)) == :session_context
      assert Instruction.category(Instruction.new(op: :squad_aggregate)) == :session_context
    end

    test "unknown op falls back to :core" do
      assert Instruction.category(Instruction.new(op: :totally_unknown_op)) == :core
    end
  end

  describe "control_flow?/1" do
    test "true for branch/parallel_begin/parallel_end" do
      assert Instruction.control_flow?(Instruction.new(op: :branch))
      assert Instruction.control_flow?(Instruction.new(op: :parallel_begin))
      assert Instruction.control_flow?(Instruction.new(op: :parallel_end))
    end

    test "false for a non control-flow op" do
      refute Instruction.control_flow?(Instruction.new(op: :log))
    end
  end

  describe "side_effect?/1" do
    test "true for write/persist ops (first and last in the guard list)" do
      assert Instruction.side_effect?(Instruction.new(op: :write_data))
      assert Instruction.side_effect?(Instruction.new(op: :git_push))
    end

    test "false for a read-only op" do
      refute Instruction.side_effect?(Instruction.new(op: :read_data))
    end
  end

  describe "parallelizable?/1" do
    test "true for stateless ops (first and last in the guard list)" do
      assert Instruction.parallelizable?(Instruction.new(op: :read_data))
      assert Instruction.parallelizable?(Instruction.new(op: :schema_validate))
    end

    test "false for a sequential/stateful op" do
      refute Instruction.parallelizable?(Instruction.new(op: :git_commit))
    end
  end

  describe "network_access?/1" do
    test "true for network ops (first and last in the guard list)" do
      assert Instruction.network_access?(Instruction.new(op: :http_fetch))
      assert Instruction.network_access?(Instruction.new(op: :upload_data))
    end

    test "false for a local-only op" do
      refute Instruction.network_access?(Instruction.new(op: :parse_html))
    end
  end

  describe "data_transformation?/1" do
    test "true for transform/extraction ops (first and last in the guard list)" do
      assert Instruction.data_transformation?(Instruction.new(op: :transform))
      assert Instruction.data_transformation?(Instruction.new(op: :image_ocr))
    end

    test "false for a non-transforming op" do
      refute Instruction.data_transformation?(Instruction.new(op: :log))
    end
  end

  describe "validate/1 - structural checks" do
    test "rejects a nil id" do
      instr = Instruction.new(op: :log, node_id: "n1", args: %{}, inputs: [], outputs: [])

      assert Instruction.validate(instr) == {:error, "Instruction ID cannot be empty"}
    end

    test "rejects an empty-string id" do
      instr = Instruction.new(op: :log, id: "", node_id: "n1", args: %{}, inputs: [], outputs: [])

      assert Instruction.validate(instr) == {:error, "Instruction ID cannot be empty"}
    end

    test "rejects a nil node_id" do
      instr = Instruction.new(op: :log, id: "i1", args: %{}, inputs: [], outputs: [])

      assert Instruction.validate(instr) ==
               {:error, "Instruction must reference original node ID"}
    end

    test "rejects an empty-string node_id" do
      instr = Instruction.new(op: :log, id: "i1", node_id: "", args: %{}, inputs: [], outputs: [])

      assert Instruction.validate(instr) ==
               {:error, "Instruction must reference original node ID"}
    end

    test "rejects args that is not a map" do
      instr = %Instruction{op: :log, id: "i1", node_id: "n1", args: "nope", inputs: [], outputs: []}

      assert Instruction.validate(instr) == {:error, "Instruction args must be a map"}
    end

    test "rejects inputs that is not a list" do
      instr = %Instruction{
        op: :log,
        id: "i1",
        node_id: "n1",
        args: %{},
        inputs: "nope",
        outputs: []
      }

      assert Instruction.validate(instr) == {:error, "Instruction inputs must be a list"}
    end

    test "rejects outputs that is not a list" do
      instr = %Instruction{
        op: :log,
        id: "i1",
        node_id: "n1",
        args: %{},
        inputs: [],
        outputs: "nope"
      }

      assert Instruction.validate(instr) == {:error, "Instruction outputs must be a list"}
    end
  end

  describe "validate/1 - single required-key op-specific checks" do
    @single_key_ops [
      {:read_data, :source, "read_data instruction requires :source in args"},
      {:transform, :operation, "transform instruction requires :operation in args"},
      {:write_data, :destination, "write_data instruction requires :destination in args"},
      {:write_output, :destination, "write_output instruction requires :destination in args"},
      {:parallel_begin, :group_id, "parallel_begin instruction requires :group_id in args"},
      {:parallel_end, :group_id, "parallel_end instruction requires :group_id in args"},
      {:http_fetch, :url, "http_fetch instruction requires :url in args"},
      {:browser_script, :script, "browser_script instruction requires :script in args"},
      {:pagination, :strategy, "pagination instruction requires :strategy in args"},
      {:rate_limit, :requests_per_second, "rate_limit instruction requires :requests_per_second in args"},
      {:download_file, :url, "download_file instruction requires :url in args"},
      {:websocket_connect, :url, "websocket_connect instruction requires :url in args"},
      {:api_auth, :auth_type, "api_auth instruction requires :auth_type in args"},
      {:parse_html, :selector, "parse_html instruction requires :selector in args"},
      {:extract_pattern, :pattern, "extract_pattern instruction requires :pattern in args"},
      {:normalize_entity, :entity_type, "normalize_entity instruction requires :entity_type in args"},
      {:json_transform, :transformation, "json_transform instruction requires :transformation in args"},
      {:xml_extract, :xpath, "xml_extract instruction requires :xpath in args"},
      {:validate_format, :format, "validate_format instruction requires :format in args"},
      {:schema_validate, :schema, "schema_validate instruction requires :schema in args"}
    ]

    test "each op requires its documented key and succeeds once supplied" do
      for {op, key, message} <- @single_key_ops do
        missing =
          Instruction.new(op: op, id: "i1", node_id: "n1", args: %{}, inputs: [], outputs: [])

        present =
          Instruction.new(
            op: op,
            id: "i1",
            node_id: "n1",
            args: %{key => "x"},
            inputs: [],
            outputs: []
          )

        assert Instruction.validate(missing) == {:error, message},
               "expected #{op} to require #{key}"

        assert Instruction.validate(present) == :ok,
               "expected #{op} to pass once #{key} is set"
      end
    end
  end

  describe "validate/1 - multi-field op-specific checks" do
    test "aggregate requires at least two inputs" do
      one_input =
        Instruction.new(op: :aggregate, id: "i1", node_id: "n1", args: %{}, inputs: ["a"], outputs: [])

      two_inputs =
        Instruction.new(
          op: :aggregate,
          id: "i1",
          node_id: "n1",
          args: %{},
          inputs: ["a", "b"],
          outputs: []
        )

      assert Instruction.validate(one_input) ==
               {:error, "aggregate instruction requires at least 2 inputs"}

      assert Instruction.validate(two_inputs) == :ok
    end

    test "branch requires condition, on_true and on_false, checked in that order" do
      base = [op: :branch, id: "i1", node_id: "n1", inputs: [], outputs: []]

      assert Instruction.validate(Instruction.new(base ++ [args: %{}])) ==
               {:error, "branch instruction requires :condition in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{condition: "x > 1"}])) ==
               {:error, "branch instruction requires :on_true in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{condition: "x > 1", on_true: "a"}])) ==
               {:error, "branch instruction requires :on_false in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{condition: "x > 1", on_true: "a", on_false: "b"}])) ==
               :ok
    end

    test "call_tool requires server and tool" do
      base = [op: :call_tool, id: "i1", node_id: "n1", inputs: [], outputs: []]

      assert Instruction.validate(Instruction.new(base ++ [args: %{}])) ==
               {:error, "call_tool instruction requires :server in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{server: "s"}])) ==
               {:error, "call_tool instruction requires :tool in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{server: "s", tool: "t"}])) ==
               :ok
    end

    test "upload_data requires url and data" do
      base = [op: :upload_data, id: "i1", node_id: "n1", inputs: [], outputs: []]

      assert Instruction.validate(Instruction.new(base ++ [args: %{}])) ==
               {:error, "upload_data instruction requires :url in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{url: "u"}])) ==
               {:error, "upload_data instruction requires :data in args"}

      assert Instruction.validate(Instruction.new(base ++ [args: %{url: "u", data: "d"}])) ==
               :ok
    end

    test "file_create/file_modify/file_delete require :path" do
      for op <- [:file_create, :file_modify, :file_delete] do
        missing =
          Instruction.new(op: op, id: "i1", node_id: "n1", args: %{}, inputs: [], outputs: [])

        present =
          Instruction.new(
            op: op,
            id: "i1",
            node_id: "n1",
            args: %{path: "/tmp/x"},
            inputs: [],
            outputs: []
          )

        assert Instruction.validate(missing) == {:error, "#{op} instruction requires :path in args"}
        assert Instruction.validate(present) == :ok
      end
    end

    test "ticket_create/ticket_complete/ticket_update require :ticket_id" do
      for op <- [:ticket_create, :ticket_complete, :ticket_update] do
        missing =
          Instruction.new(op: op, id: "i1", node_id: "n1", args: %{}, inputs: [], outputs: [])

        present =
          Instruction.new(
            op: op,
            id: "i1",
            node_id: "n1",
            args: %{ticket_id: "T-1"},
            inputs: [],
            outputs: []
          )

        assert Instruction.validate(missing) ==
                 {:error, "#{op} instruction requires :ticket_id in args"}

        assert Instruction.validate(present) == :ok
      end
    end
  end

  describe "validate/1 - ops with no extra requirements" do
    test "always ok regardless of args" do
      for op <- [
            :proxy_rotate,
            :session_manage,
            :retry_logic,
            :timeout_handle,
            :csv_parse,
            :pdf_extract,
            :image_ocr,
            :log,
            :assert,
            :session_start,
            :session_end,
            :record_decision,
            :squad_deploy,
            :squad_aggregate,
            :quality_check,
            :test_run,
            :benchmark,
            :git_commit,
            :git_push
          ] do
        instr = Instruction.new(op: op, id: "i1", node_id: "n1", args: %{}, inputs: [], outputs: [])

        assert Instruction.validate(instr) == :ok, "expected #{op} to always validate"
      end
    end
  end
end
