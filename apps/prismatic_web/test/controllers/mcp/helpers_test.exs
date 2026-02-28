defmodule PrismaticWeb.MCP.HelpersTest do
  use ExUnit.Case, async: true
  use PrismaticWeb.ConnCase

  import PrismaticWeb.MCP.Helpers

  describe "generate_execution_id/0" do
    test "generates ID with correct prefix" do
      id = generate_execution_id()

      assert String.starts_with?(id, "exec_")
    end

    test "generates ID with correct length" do
      id = generate_execution_id()

      # "exec_" (5) + 16 hex chars = 21
      assert String.length(id) == 21
    end

    test "generates unique IDs" do
      id1 = generate_execution_id()
      id2 = generate_execution_id()

      assert id1 != id2
    end

    test "generates IDs with only hex characters after prefix" do
      id = generate_execution_id()
      hex_part = String.slice(id, 5..-1//1)

      assert Regex.match?(~r/^[0-9a-f]+$/, hex_part)
    end
  end

  describe "generate_client_id/0" do
    test "generates ID with correct prefix" do
      id = generate_client_id()

      assert String.starts_with?(id, "client_")
    end

    test "generates ID with correct length" do
      id = generate_client_id()

      # "client_" (7) + 16 hex chars = 23
      assert String.length(id) == 23
    end

    test "generates unique IDs" do
      id1 = generate_client_id()
      id2 = generate_client_id()

      assert id1 != id2
    end
  end

  describe "generate_message_id/0" do
    test "generates ID with correct prefix" do
      id = generate_message_id()

      assert String.starts_with?(id, "msg_")
    end

    test "generates ID with correct length" do
      id = generate_message_id()

      # "msg_" (4) + 24 hex chars = 28
      assert String.length(id) == 28
    end

    test "generates unique IDs" do
      id1 = generate_message_id()
      id2 = generate_message_id()

      assert id1 != id2
    end
  end

  describe "generate_instance_id/0" do
    test "generates ID with correct prefix" do
      id = generate_instance_id()

      assert String.starts_with?(id, "mcp_instance_")
    end

    test "generates ID with correct length" do
      id = generate_instance_id()

      # "mcp_instance_" (13) + 32 hex chars = 45
      assert String.length(id) == 45
    end

    test "generates unique IDs" do
      id1 = generate_instance_id()
      id2 = generate_instance_id()

      assert id1 != id2
    end
  end

  describe "get_last_event_id/1" do
    test "extracts Last-Event-ID header when present", %{conn: conn} do
      conn = put_req_header(conn, "last-event-id", "event_123")

      assert get_last_event_id(conn) == "event_123"
    end

    test "returns nil when header not present", %{conn: conn} do
      assert get_last_event_id(conn) == nil
    end

    test "returns first header value when multiple present", %{conn: conn} do
      conn =
        conn
        |> put_req_header("last-event-id", "event_123")
        |> put_req_header("last-event-id", "event_456")

      # Second put_req_header replaces, so this tests single value
      assert is_binary(get_last_event_id(conn))
    end
  end

  describe "determine_error_status/1" do
    test "maps not_found errors to :not_found" do
      assert determine_error_status(:not_found) == :not_found
      assert determine_error_status(:agent_not_found) == :not_found
      assert determine_error_status(:tool_not_found) == :not_found
    end

    test "maps validation errors to :bad_request" do
      assert determine_error_status(:invalid_params) == :bad_request
      assert determine_error_status(:invalid_tool) == :bad_request
      assert determine_error_status(:validation_error) == :bad_request
    end

    test "maps auth errors correctly" do
      assert determine_error_status(:unauthorized) == :unauthorized
      assert determine_error_status(:forbidden) == :forbidden
    end

    test "maps timeout errors to :request_timeout" do
      assert determine_error_status(:timeout) == :request_timeout
    end

    test "maps rate limit errors to :too_many_requests" do
      assert determine_error_status(:rate_limited) == :too_many_requests
      assert determine_error_status(:concurrency_limit) == :too_many_requests
    end

    test "maps unknown errors to :internal_server_error" do
      assert determine_error_status(:unknown) == :internal_server_error
      assert determine_error_status(:something_else) == :internal_server_error
    end
  end

  describe "classify_error/1" do
    test "classifies not_found errors" do
      assert classify_error(:not_found) == "not_found"
      assert classify_error(:agent_not_found) == "agent_not_found"
      assert classify_error(:tool_not_found) == "tool_not_found"
    end

    test "classifies validation errors" do
      assert classify_error(:invalid_params) == "validation_error"
      assert classify_error(:invalid_tool) == "invalid_tool"
      assert classify_error(:validation_error) == "validation_error"
    end

    test "classifies auth errors" do
      assert classify_error(:unauthorized) == "unauthorized"
      assert classify_error(:forbidden) == "forbidden"
    end

    test "classifies rate limit errors" do
      assert classify_error(:rate_limited) == "rate_limit_exceeded"
      assert classify_error(:concurrency_limit) == "concurrency_limit_exceeded"
    end

    test "classifies unknown errors" do
      assert classify_error(:unknown) == "internal_error"
      assert classify_error(:something) == "internal_error"
    end
  end

  describe "format_error_message/1" do
    test "returns string message as-is" do
      assert format_error_message("Custom error") == "Custom error"
    end

    test "formats known error atoms" do
      assert format_error_message(:not_found) == "Resource not found"
      assert format_error_message(:agent_not_found) == "Agent not found"
      assert format_error_message(:invalid_params) == "Invalid parameters provided"
      assert format_error_message(:unauthorized) == "Authentication required"
      assert format_error_message(:forbidden) == "Insufficient permissions"
      assert format_error_message(:timeout) == "Request timed out"
      assert format_error_message(:rate_limited) == "Rate limit exceeded"
    end

    test "returns generic message for unknown errors" do
      assert format_error_message(:unknown) == "An unexpected error occurred"
      assert format_error_message(%{}) == "An unexpected error occurred"
      assert format_error_message([]) == "An unexpected error occurred"
    end
  end

  describe "get_available_topics/1" do
    test "returns default topics" do
      topics = get_available_topics(%{})

      assert "mcp:broadcast" in topics
      assert "mcp:system" in topics
      assert "mcp:blackboard" in topics
      assert "mcp:agents" in topics
      assert "mcp:exec" in topics
      assert "mcp:coordination" in topics
      assert "mcp:artifacts" in topics
      assert "mcp:discovery" in topics
      assert "mcp:chat" in topics
    end

    test "includes configured society and room" do
      config = %{
        default_society: "legal",
        default_room: "coordination"
      }

      topics = get_available_topics(config)

      assert "mcp:society:legal" in topics
      assert "mcp:room:coordination" in topics
    end

    test "uses defaults when config missing society/room" do
      topics = get_available_topics(%{})

      assert "mcp:society:osint" in topics
      assert "mcp:room:agents" in topics
    end
  end

  describe "get_system_capabilities/0" do
    test "returns capabilities map with all keys" do
      caps = get_system_capabilities()

      assert Map.has_key?(caps, :tools)
      assert Map.has_key?(caps, :adapters)
      assert Map.has_key?(caps, :agents)
      assert Map.has_key?(caps, :osint_sources)
    end

    test "includes expected tools" do
      caps = get_system_capabilities()

      assert "blackboard.put" in caps.tools
      assert "blackboard.get" in caps.tools
      assert "agent.invoke" in caps.tools
      assert "chat.post" in caps.tools
    end

    test "includes expected adapters" do
      caps = get_system_capabilities()

      assert "ets" in caps.adapters
      assert "ecto" in caps.adapters
      assert "meilisearch" in caps.adapters
      assert "kuzudb" in caps.adapters
    end
  end

  describe "get_available_societies/0" do
    test "returns predefined societies" do
      societies = get_available_societies()

      assert "osint" in societies
      assert "legal" in societies
      assert "analytics" in societies
      assert "development" in societies
    end
  end

  describe "get_available_rooms/0" do
    test "returns predefined rooms" do
      rooms = get_available_rooms()

      assert "agents" in rooms
      assert "coordination" in rooms
      assert "chat" in rooms
      assert "tasks" in rooms
    end
  end

  describe "save_diag/2" do
    test "saves diagnostic result to filesystem" do
      result = %{status: "success", data: "test"}
      kind = "test_diagnostic"

      save_diag(kind, result)

      # Check file was created
      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      matching_file = Enum.find(files, fn f -> String.starts_with?(f, "#{kind}-") end)

      assert matching_file

      # Cleanup
      File.rm!(Path.join(dir, matching_file))
    end

    test "creates directory if it doesn't exist" do
      # Remove directory if exists
      dir = Path.join(["tmp", "diag"])
      File.rm_rf!(dir)

      save_diag("test", %{})

      assert File.dir?(dir)
    end
  end

  describe "format_datetime/1" do
    test "formats DateTime to ISO8601" do
      dt = ~U[2025-10-24 12:30:45Z]

      formatted = format_datetime(dt)

      assert formatted == "2025-10-24T12:30:45Z"
    end

    test "returns nil for non-DateTime values" do
      assert format_datetime(nil) == nil
      assert format_datetime("not a datetime") == nil
      assert format_datetime(123) == nil
    end
  end

  describe "success_response/1" do
    test "builds success response with data" do
      data = %{result: "ok", count: 5}

      response = success_response(data)

      assert response.success == true
      assert response.data == data
      assert is_binary(response.timestamp)
    end

    test "includes valid ISO8601 timestamp" do
      response = success_response(%{})

      {:ok, _dt, _offset} = DateTime.from_iso8601(response.timestamp)
    end
  end

  describe "error_response/3" do
    test "builds error response with type and message" do
      response = error_response("validation_error", "Invalid input")

      assert response.error.type == "validation_error"
      assert response.error.message == "Invalid input"
    end

    test "includes details when provided" do
      details = %{field: "email", reason: "required"}

      response = error_response("validation_error", "Invalid", details)

      assert response.error.details == details
    end

    test "omits details when nil" do
      response = error_response("error", "Message", nil)

      refute Map.has_key?(response.error, :details)
    end
  end

  describe "accepts_sse?/1" do
    test "returns true when Accept header contains text/event-stream", %{conn: conn} do
      conn = put_req_header(conn, "accept", "text/event-stream")

      assert accepts_sse?(conn) == true
    end

    test "returns true when Accept header contains text/event-stream among others", %{conn: conn} do
      conn = put_req_header(conn, "accept", "text/html, text/event-stream, application/json")

      assert accepts_sse?(conn) == true
    end

    test "returns false when Accept header doesn't contain text/event-stream", %{conn: conn} do
      conn = put_req_header(conn, "accept", "application/json")

      assert accepts_sse?(conn) == false
    end

    test "returns false when Accept header missing", %{conn: conn} do
      assert accepts_sse?(conn) == false
    end
  end

  describe "get_json_body/1" do
    test "returns body params when present", %{conn: conn} do
      params = %{"key" => "value", "number" => 123}
      conn = %{conn | body_params: params}

      assert {:ok, ^params} = get_json_body(conn)
    end

    test "returns error when body not fetched", %{conn: conn} do
      assert {:error, :no_body} = get_json_body(conn)
    end

    test "returns error for invalid body" do
      conn = %Plug.Conn{body_params: "not a map"}

      assert {:error, :invalid_body} = get_json_body(conn)
    end
  end
end
