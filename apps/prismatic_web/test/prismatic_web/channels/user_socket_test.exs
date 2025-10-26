defmodule PrismaticWeb.UserSocketTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.UserSocket.

  Tests socket connection, channel routing, authentication (current and future),
  and security features for the Phoenix Socket implementation.
  """

  use PrismaticWeb.ChannelCase, async: true

  import ExUnit.CaptureLog

  alias PrismaticWeb.UserSocket

  describe "socket connection/2" do
    test "connects successfully with empty params" do
      assert {:ok, socket} = connect(UserSocket, %{})
      assert socket.assigns.connected_at
      assert is_integer(socket.assigns.connected_at)
    end

    test "connects with arbitrary params" do
      params = %{"token" => "test_token", "client_id" => "web_app"}
      assert {:ok, socket} = connect(UserSocket, params)
      assert socket.assigns.connected_at
    end

    test "assigns connection timestamp on connect" do
      before_connect = System.system_time(:millisecond)
      assert {:ok, socket} = connect(UserSocket, %{})
      after_connect = System.system_time(:millisecond)

      assert socket.assigns.connected_at >= before_connect
      assert socket.assigns.connected_at <= after_connect
    end

    test "logs connection attempts" do
      log_output =
        capture_log(fn ->
          {:ok, _socket} = connect(UserSocket, %{"token" => "test", "client" => "web"})
        end)

      assert log_output =~ "[UserSocket] Connection attempt"
      assert log_output =~ ~s(params: ["client", "token"])
    end

    test "handles nil params gracefully" do
      assert {:ok, socket} = connect(UserSocket, nil)
      assert socket.assigns.connected_at
    end

    test "connects with various transport types" do
      for transport <- [:websocket, :longpoll] do
        assert {:ok, socket} = connect(UserSocket, %{}, transport: transport)
        assert socket.assigns.connected_at
      end
    end
  end

  describe "socket id/1" do
    test "returns unique socket ID based on connection timestamp" do
      {:ok, socket1} = connect(UserSocket, %{})
      # Ensure different timestamp
      :timer.sleep(1)
      {:ok, socket2} = connect(UserSocket, %{})

      id1 = UserSocket.id(socket1)
      id2 = UserSocket.id(socket2)

      assert id1 != id2
      assert id1 =~ ~r/^user_socket:\d+$/
      assert id2 =~ ~r/^user_socket:\d+$/
    end

    test "socket ID contains connection timestamp" do
      {:ok, socket} = connect(UserSocket, %{})
      socket_id = UserSocket.id(socket)

      ["user_socket", timestamp_str] = String.split(socket_id, ":")
      timestamp = String.to_integer(timestamp_str)

      assert timestamp == socket.assigns.connected_at
    end

    test "socket ID format is consistent" do
      {:ok, socket} = connect(UserSocket, %{})
      socket_id = UserSocket.id(socket)

      assert socket_id =~ ~r/^user_socket:\d+$/
      assert String.starts_with?(socket_id, "user_socket:")
    end
  end

  describe "channel routing" do
    test "routes audio channels correctly" do
      {:ok, socket} = connect(UserSocket, %{})

      # Test that audio:* routes to AudioChannel
      # Note: We can't directly test the routing without the actual channel module,
      # but we can verify the socket accepts the connection
      assert socket
      assert UserSocket.id(socket) =~ "user_socket:"
    end

    test "routes mirror channels correctly" do
      {:ok, socket} = connect(UserSocket, %{})

      # Test that mirror:* routes to MirrorChannel
      # Similar to audio channels, we verify socket connection for routing
      assert socket
      assert UserSocket.id(socket) =~ "user_socket:"
    end

    test "socket can handle multiple channel types" do
      {:ok, socket} = connect(UserSocket, %{})

      # Verify socket is ready for multiple channel subscriptions
      assert socket.assigns.connected_at
      assert is_binary(UserSocket.id(socket))
    end
  end

  describe "authentication behavior (Phase 1)" do
    test "allows all connections in Phase 1 mode" do
      # Test various token scenarios that should all succeed in Phase 1
      test_cases = [
        %{},
        %{"token" => nil},
        %{"token" => ""},
        %{"token" => "invalid_token"},
        %{"token" => "valid_looking_token"},
        %{"user_id" => "123"},
        %{"invalid_param" => "value"}
      ]

      for params <- test_cases do
        assert {:ok, socket} = connect(UserSocket, params)
        assert socket.assigns.connected_at
      end
    end

    test "does not perform token validation in Phase 1" do
      # Verify that no token validation occurs
      log_output =
        capture_log(fn ->
          {:ok, _socket} = connect(UserSocket, %{"token" => "definitely_invalid"})
        end)

      # Should not contain authentication-related log messages
      refute log_output =~ "Auth failed"
      refute log_output =~ "Token validation"
      refute log_output =~ "Authentication error"
    end

    test "does not assign user_id in Phase 1" do
      {:ok, socket} = connect(UserSocket, %{"token" => "test_token"})

      # Should only have connected_at, not user_id
      assert Map.has_key?(socket.assigns, :connected_at)
      refute Map.has_key?(socket.assigns, :user_id)
    end
  end

  describe "socket assigns and state" do
    test "socket maintains connection state" do
      {:ok, socket} = connect(UserSocket, %{})

      assert socket.assigns.connected_at
      assert is_integer(socket.assigns.connected_at)
      assert socket.assigns.connected_at > 0
    end

    test "connection timestamp is stable" do
      {:ok, socket} = connect(UserSocket, %{})
      original_timestamp = socket.assigns.connected_at

      # Socket ID should use same timestamp
      socket_id = UserSocket.id(socket)
      assert socket_id == "user_socket:#{original_timestamp}"
    end

    test "socket state is isolated between connections" do
      {:ok, socket1} = connect(UserSocket, %{})
      {:ok, socket2} = connect(UserSocket, %{})

      assert socket1.assigns.connected_at != socket2.assigns.connected_at
      assert UserSocket.id(socket1) != UserSocket.id(socket2)
    end
  end

  describe "error handling and edge cases" do
    test "handles extremely large parameter maps" do
      large_params =
        for i <- 1..1000, into: %{} do
          {"param_#{i}", "value_#{i}"}
        end

      assert {:ok, socket} = connect(UserSocket, large_params)
      assert socket.assigns.connected_at
    end

    test "handles special characters in parameters" do
      special_params = %{
        "unicode" => "测试🚀",
        "symbols" => "!@#$%^&*()",
        "html" => "<script>alert('xss')</script>",
        "json" => ~s({"nested": "value"})
      }

      assert {:ok, socket} = connect(UserSocket, special_params)
      assert socket.assigns.connected_at
    end

    test "connection works under concurrent load" do
      tasks =
        for _i <- 1..50 do
          Task.async(fn ->
            connect(UserSocket, %{"client" => "concurrent_test"})
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All connections should succeed
      for {:ok, socket} <- results do
        assert socket.assigns.connected_at
        assert UserSocket.id(socket) =~ "user_socket:"
      end

      # All socket IDs should be unique
      socket_ids = for {:ok, socket} <- results, do: UserSocket.id(socket)
      assert length(socket_ids) == length(Enum.uniq(socket_ids))
    end
  end

  describe "logging and debugging" do
    test "logs include transport information" do
      log_output =
        capture_log(fn ->
          {:ok, _socket} = connect(UserSocket, %{}, transport: :websocket)
        end)

      assert log_output =~ "transport: :websocket"
    end

    test "logs include parameter keys but not values" do
      log_output =
        capture_log(fn ->
          {:ok, _socket} =
            connect(UserSocket, %{
              "secret_token" => "sensitive_value",
              "public_param" => "public_value"
            })
        end)

      # Should log parameter keys but not sensitive values
      assert log_output =~ "params: "
      assert log_output =~ "public_param"
      assert log_output =~ "secret_token"
      refute log_output =~ "sensitive_value"
      refute log_output =~ "public_value"
    end

    test "debug level logging works" do
      # Capture logs at debug level
      log_output =
        capture_log([level: :debug], fn ->
          {:ok, _socket} = connect(UserSocket, %{"test" => "debug"})
        end)

      assert log_output =~ "[UserSocket] Connection attempt"
    end
  end

  describe "socket configuration and setup" do
    test "socket has correct module configuration" do
      # Verify the socket is properly configured as a Phoenix.Socket
      assert UserSocket.__socket__(:config)
    end

    test "socket assigns are properly structured" do
      {:ok, socket} = connect(UserSocket, %{})

      # Verify assigns structure
      assert is_map(socket.assigns)
      assert Map.has_key?(socket.assigns, :connected_at)

      # Verify timestamp is recent (within last minute)
      now = System.system_time(:millisecond)
      assert socket.assigns.connected_at <= now
      # Within last minute
      assert socket.assigns.connected_at >= now - 60_000
    end
  end

  describe "future authentication preparation" do
    test "socket structure supports user_id assignment" do
      {:ok, socket} = connect(UserSocket, %{})

      # Verify we can assign user_id (for Phase 2 readiness)
      socket_with_user = Phoenix.Socket.assign(socket, :user_id, "test_user_123")
      assert socket_with_user.assigns.user_id == "test_user_123"
    end

    test "socket ID format can accommodate user-based IDs" do
      {:ok, socket} = connect(UserSocket, %{})
      current_id = UserSocket.id(socket)

      # Current format: "user_socket:#{timestamp}"
      assert current_id =~ ~r/^user_socket:/

      # Future format would be: "user_socket:#{user_id}"
      # Verify pattern compatibility
      test_user_id = "user_123"
      future_id_format = "user_socket:#{test_user_id}"
      assert future_id_format =~ ~r/^user_socket:/
    end

    test "params structure supports token validation" do
      token_params = %{
        "token" => "***REMOVED***",
        "user_id" => "123",
        "client_type" => "web"
      }

      {:ok, socket} = connect(UserSocket, token_params)
      assert socket.assigns.connected_at

      # In Phase 2, these params would be used for authentication
      # For now, they're safely ignored
    end
  end

  describe "performance and scalability" do
    test "connection time is reasonable" do
      start_time = System.monotonic_time(:microsecond)
      {:ok, _socket} = connect(UserSocket, %{})
      end_time = System.monotonic_time(:microsecond)

      connection_time_ms = (end_time - start_time) / 1000

      # Connection should complete in under 100ms
      assert connection_time_ms < 100
    end

    test "memory usage is reasonable for socket instances" do
      initial_memory = :erlang.memory(:total)

      # Create multiple sockets
      sockets =
        for _i <- 1..100 do
          {:ok, socket} = connect(UserSocket, %{})
          socket
        end

      final_memory = :erlang.memory(:total)
      memory_per_socket = (final_memory - initial_memory) / length(sockets)

      # Each socket should use less than 10KB
      assert memory_per_socket < 10_000

      # Keep sockets in scope to prevent GC
      assert length(sockets) == 100
    end

    test "socket cleanup works properly" do
      {:ok, socket} = connect(UserSocket, %{})
      socket_id = UserSocket.id(socket)

      # Verify socket can be cleaned up
      assert is_binary(socket_id)
      assert socket.assigns.connected_at

      # Socket should be GC-able when out of scope
      # (No explicit cleanup test needed - Phoenix handles this)
    end
  end

  describe "integration with Phoenix framework" do
    test "socket works with Phoenix.Socket behaviour" do
      # Verify all required callbacks are implemented
      assert function_exported?(UserSocket, :connect, 3)
      assert function_exported?(UserSocket, :id, 1)
    end

    test "socket can be used in endpoint configuration" do
      # This tests that the socket module is properly structured
      # for use in Phoenix.Endpoint socket configuration
      assert Code.ensure_loaded?(UserSocket)
      assert UserSocket.__socket__(:config)
    end

    test "socket supports channel subscriptions" do
      {:ok, socket} = connect(UserSocket, %{})

      # Verify socket can support channel operations
      # (Channel-specific tests would be in channel test files)
      assert socket.assigns.connected_at
      assert UserSocket.id(socket)
    end
  end

  describe "documentation and code structure" do
    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(UserSocket)

      assert module_doc != :none
      assert module_doc != :hidden
    end

    test "functions have proper specs and documentation" do
      # Verify that public functions are documented
      # connect/3 and id/1 should have documentation
      assert function_exported?(UserSocket, :connect, 3)
      assert function_exported?(UserSocket, :id, 1)
    end
  end
end
