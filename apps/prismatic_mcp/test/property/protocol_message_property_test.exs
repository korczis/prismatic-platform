defmodule PrismaticMCP.ProtocolMessagePropertyTest do
  @moduledoc """
  Property-based tests for MCP Protocol Messages.

  Tests protocol invariants:
  - Message structure
  - JSON-RPC compliance
  - Request/Response correlation
  - Error handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for message IDs
  defp message_id do
    one_of([
      integer(1..1_000_000),
      string(:alphanumeric, min_length: 10, max_length: 30)
    ])
  end

  # Generator for JSON-RPC version
  defp jsonrpc_version do
    constant("2.0")
  end

  # Generator for MCP method names
  defp mcp_method do
    member_of([
      "initialize",
      "initialized",
      "shutdown",
      "exit",
      "tools/list",
      "tools/call",
      "resources/list",
      "resources/read",
      "prompts/list",
      "prompts/get",
      "logging/setLevel",
      "completion/complete",
      "sampling/createMessage"
    ])
  end

  # Generator for tool names
  defp tool_name do
    member_of([
      "blackboard.create",
      "blackboard.get",
      "blackboard.update",
      "blackboard.delete",
      "blackboard.query",
      "platform.compile",
      "platform.test",
      "platform.metrics"
    ])
  end

  # Generator for tool arguments
  defp tool_arguments do
    fixed_map(%{
      key: string(:alphanumeric, min_length: 3, max_length: 50),
      value:
        one_of([
          string(:printable, max_length: 200),
          integer(-1000..1000),
          boolean(),
          fixed_map(%{nested: string(:alphanumeric, max_length: 50)})
        ])
    })
  end

  # Generator for request params
  defp request_params do
    one_of([
      constant(%{}),
      fixed_map(%{name: tool_name(), arguments: tool_arguments()}),
      fixed_map(%{uri: string(:alphanumeric, min_length: 5, max_length: 100)}),
      fixed_map(%{level: member_of(["debug", "info", "warning", "error"])})
    ])
  end

  # Generator for request message
  defp request_message do
    gen all(
          id <- message_id(),
          method <- mcp_method(),
          params <- request_params()
        ) do
      %{
        jsonrpc: "2.0",
        id: id,
        method: method,
        params: params
      }
    end
  end

  # Generator for result data
  defp result_data do
    one_of([
      fixed_map(%{tools: list_of(fixed_map(%{name: tool_name()}), max_length: 10)}),
      fixed_map(%{
        resources:
          list_of(fixed_map(%{uri: string(:alphanumeric, max_length: 50)}), max_length: 10)
      }),
      fixed_map(%{
        content:
          list_of(fixed_map(%{type: constant("text"), text: string(:printable, max_length: 200)}),
            max_length: 5
          )
      }),
      fixed_map(%{success: boolean()})
    ])
  end

  # Generator for response message
  defp response_message do
    gen all(
          id <- message_id(),
          result <- result_data()
        ) do
      %{
        jsonrpc: "2.0",
        id: id,
        result: result
      }
    end
  end

  # Generator for error codes
  defp error_code do
    member_of([
      -32_700,
      -32_600,
      -32_601,
      -32_602,
      -32_603,
      -32_000
    ])
  end

  # Generator for error message
  defp error_message_gen do
    gen all(
          id <- message_id(),
          code <- error_code(),
          message <- string(:printable, min_length: 5, max_length: 100)
        ) do
      %{
        jsonrpc: "2.0",
        id: id,
        error: %{
          code: code,
          message: message
        }
      }
    end
  end

  # Generator for notification message
  defp notification_message do
    gen all(
          method <- mcp_method(),
          params <- request_params()
        ) do
      %{
        jsonrpc: "2.0",
        method: method,
        params: params
      }
    end
  end

  describe "request message properties" do
    property "request has required JSON-RPC fields" do
      check all(msg <- request_message(), max_runs: 100) do
        assert Map.has_key?(msg, :jsonrpc)
        assert Map.has_key?(msg, :id)
        assert Map.has_key?(msg, :method)
        assert msg.jsonrpc == "2.0"
      end
    end

    property "request ID is unique per message" do
      check all(
              messages <- list_of(request_message(), min_length: 2, max_length: 10),
              max_runs: 30
            ) do
        ids = Enum.map(messages, & &1.id)
        assert ids == Enum.uniq(ids)
      end
    end

    property "request method is valid MCP method" do
      check all(msg <- request_message(), max_runs: 100) do
        valid_methods = [
          "initialize",
          "initialized",
          "shutdown",
          "exit",
          "tools/list",
          "tools/call",
          "resources/list",
          "resources/read",
          "prompts/list",
          "prompts/get",
          "logging/setLevel",
          "completion/complete",
          "sampling/createMessage"
        ]

        assert msg.method in valid_methods
      end
    end

    property "request params is a map" do
      check all(msg <- request_message(), max_runs: 100) do
        assert is_map(msg.params)
      end
    end
  end

  describe "response message properties" do
    property "response has required JSON-RPC fields" do
      check all(msg <- response_message(), max_runs: 100) do
        assert Map.has_key?(msg, :jsonrpc)
        assert Map.has_key?(msg, :id)
        assert Map.has_key?(msg, :result)
        assert msg.jsonrpc == "2.0"
      end
    end

    property "response ID matches request ID" do
      check all(
              request <- request_message(),
              result <- result_data(),
              max_runs: 50
            ) do
        response = create_response(request, result)

        assert response.id == request.id
      end
    end

    property "response result is a map" do
      check all(msg <- response_message(), max_runs: 100) do
        assert is_map(msg.result)
      end
    end
  end

  describe "error message properties" do
    property "error has required JSON-RPC fields" do
      check all(msg <- error_message_gen(), max_runs: 100) do
        assert Map.has_key?(msg, :jsonrpc)
        assert Map.has_key?(msg, :id)
        assert Map.has_key?(msg, :error)
        assert msg.jsonrpc == "2.0"
      end
    end

    property "error has code and message" do
      check all(msg <- error_message_gen(), max_runs: 100) do
        assert Map.has_key?(msg.error, :code)
        assert Map.has_key?(msg.error, :message)
        assert is_integer(msg.error.code)
        assert is_binary(msg.error.message)
      end
    end

    property "standard error codes are in valid range" do
      check all(msg <- error_message_gen(), max_runs: 100) do
        code = msg.error.code

        # JSON-RPC standard errors or MCP-specific
        assert (code >= -32_700 and code <= -32_600) or
                 (code >= -32_099 and code <= -32_000)
      end
    end
  end

  describe "notification message properties" do
    property "notification has no ID" do
      check all(msg <- notification_message(), max_runs: 100) do
        refute Map.has_key?(msg, :id)
      end
    end

    property "notification has method and params" do
      check all(msg <- notification_message(), max_runs: 100) do
        assert Map.has_key?(msg, :method)
        assert Map.has_key?(msg, :params)
      end
    end
  end

  describe "message serialization properties" do
    property "request serializes to valid JSON" do
      check all(msg <- request_message(), max_runs: 50) do
        result = Jason.encode(msg)
        assert {:ok, _json} = result
      end
    end

    property "response serializes to valid JSON" do
      check all(msg <- response_message(), max_runs: 50) do
        result = Jason.encode(msg)
        assert {:ok, _json} = result
      end
    end

    property "serialization is reversible" do
      check all(msg <- request_message(), max_runs: 50) do
        {:ok, json} = Jason.encode(msg)
        {:ok, decoded} = Jason.decode(json)

        assert decoded["jsonrpc"] == msg.jsonrpc
        assert decoded["method"] == msg.method
      end
    end
  end

  describe "request/response correlation properties" do
    property "response correlates to request by ID" do
      check all(
              request <- request_message(),
              result <- result_data(),
              max_runs: 50
            ) do
        response = create_response(request, result)
        correlation = correlate(request, response)

        assert correlation == :matched
      end
    end

    property "mismatched IDs fail correlation" do
      check all(
              request <- request_message(),
              response <- response_message(),
              max_runs: 50
            ) do
        if request.id != response.id do
          correlation = correlate(request, response)
          assert correlation == :mismatched
        end
      end
    end
  end

  describe "tools/call message properties" do
    property "tools/call has name and arguments" do
      check all(
              name <- tool_name(),
              args <- tool_arguments(),
              max_runs: 50
            ) do
        msg = create_tool_call("tools/call", name, args)

        assert msg.params.name == name
        assert msg.params.arguments == args
      end
    end

    property "tool response has content array" do
      check all(
              text <- string(:printable, min_length: 1, max_length: 200),
              max_runs: 50
            ) do
        response = create_tool_response(text)

        assert is_list(response.result.content)
        assert !Enum.empty?(response.result.content)
      end
    end
  end

  describe "initialize handshake properties" do
    property "initialize request has protocolVersion" do
      check all(
              version <- member_of(["2024-11-05", "2024-10-07"]),
              max_runs: 30
            ) do
        msg = create_initialize_request(version)

        assert msg.params.protocolVersion == version
      end
    end

    property "initialize response has capabilities" do
      check all(
              tools <- boolean(),
              resources <- boolean(),
              prompts <- boolean(),
              max_runs: 30
            ) do
        response =
          create_initialize_response(%{
            tools: tools,
            resources: resources,
            prompts: prompts
          })

        assert is_map(response.result.capabilities)
      end
    end
  end

  describe "batch message properties" do
    property "batch is array of messages" do
      check all(
              messages <- list_of(request_message(), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        batch = create_batch(messages)

        assert is_list(batch)
        assert length(batch) == length(messages)
      end
    end

    property "batch responses match batch requests" do
      check all(
              requests <- list_of(request_message(), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        unique_requests =
          requests
          |> Enum.with_index()
          |> Enum.map(fn {r, idx} -> %{r | id: idx} end)

        responses = process_batch(unique_requests)

        assert length(responses) == length(unique_requests)

        Enum.zip(unique_requests, responses)
        |> Enum.each(fn {req, res} ->
          assert res.id == req.id
        end)
      end
    end
  end

  # Helper functions

  defp create_response(request, result) do
    %{
      jsonrpc: "2.0",
      id: request.id,
      result: result
    }
  end

  defp correlate(request, response) do
    if request.id == response.id, do: :matched, else: :mismatched
  end

  defp create_tool_call(method, name, args) do
    %{
      jsonrpc: "2.0",
      id: :rand.uniform(1_000_000),
      method: method,
      params: %{name: name, arguments: args}
    }
  end

  defp create_tool_response(text) do
    %{
      jsonrpc: "2.0",
      id: :rand.uniform(1_000_000),
      result: %{
        content: [%{type: "text", text: text}]
      }
    }
  end

  defp create_initialize_request(version) do
    %{
      jsonrpc: "2.0",
      id: 1,
      method: "initialize",
      params: %{
        protocolVersion: version,
        capabilities: %{},
        clientInfo: %{name: "test", version: "1.0.0"}
      }
    }
  end

  defp create_initialize_response(capabilities) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        protocolVersion: "2024-11-05",
        capabilities: capabilities,
        serverInfo: %{name: "prismatic-mcp", version: "1.0.0"}
      }
    }
  end

  defp create_batch(messages), do: messages

  defp process_batch(requests) do
    Enum.map(requests, fn req ->
      %{
        jsonrpc: "2.0",
        id: req.id,
        result: %{success: true}
      }
    end)
  end
end
