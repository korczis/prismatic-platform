defmodule PrismaticApi.Realtime.SocketTest do
  @moduledoc """
  Comprehensive tests for PrismaticApi.Realtime.Socket.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Realtime.Socket

  # ================================================================================================
  # Module Structure Tests
  # ================================================================================================

  describe "module structure" do
    test "defines connect/3 callback" do
      assert function_exported?(Socket, :connect, 3)
    end

    test "defines id/1 callback" do
      assert function_exported?(Socket, :id, 1)
    end

    test "defines socket_timeout/0 function" do
      assert function_exported?(Socket, :socket_timeout, 0)
    end
  end

  # ================================================================================================
  # Connect Tests with Prism Token
  # ================================================================================================

  describe "connect/3 with prism token" do
    test "connects with valid prism_ prefixed token" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "***REMOVED***"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:user_id] =~ "api_user:"
      assert socket.assigns[:user_context][:roles] == [:api]
      assert socket.assigns[:user_context][:anonymous] == false
    end

    test "extracts user_id from prism token" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "prism_testuser1234"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      # User ID should be derived from token
      assert socket.assigns[:user_id] =~ "api_user:testuser"
    end
  end

  # ================================================================================================
  # Connect Tests with Test Token
  # ================================================================================================

  describe "connect/3 with test token" do
    test "connects with valid test_ prefixed token" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token_123"}
      connect_info = %{peer_data: %{address: {192, 168, 1, 100}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:user_id] == "test_user"
      assert socket.assigns[:user_context][:roles] == [:admin]
      assert socket.assigns[:user_context][:anonymous] == false
    end

    test "test tokens grant admin role" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_anything"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert :admin in socket.assigns[:user_context][:roles]
    end
  end

  # ================================================================================================
  # Connect Tests with Invalid Token
  # ================================================================================================

  describe "connect/3 with invalid token" do
    test "rejects random invalid token" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "random_gibberish_token"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      result = Socket.connect(params, socket, connect_info)

      assert {:error, :unauthorized} = result
    end

    test "rejects token without recognized prefix" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "invalid_token_format"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      result = Socket.connect(params, socket, connect_info)

      assert {:error, :unauthorized} = result
    end

    test "rejects empty token string" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => ""}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      result = Socket.connect(params, socket, connect_info)

      assert {:error, :unauthorized} = result
    end
  end

  # ================================================================================================
  # Connect Tests without Token (Anonymous)
  # ================================================================================================

  describe "connect/3 without token" do
    test "allows anonymous connection" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{}
      connect_info = %{peer_data: %{address: {10, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:user_id] =~ "anonymous:"
      assert socket.assigns[:user_context][:roles] == [:viewer]
      assert socket.assigns[:user_context][:anonymous] == true
    end

    test "generates unique anonymous IDs" do
      socket1 = %Phoenix.Socket{assigns: %{}}
      socket2 = %Phoenix.Socket{assigns: %{}}
      params = %{}
      connect_info = %{peer_data: %{address: {10, 0, 0, 1}}}

      {:ok, socket1} = Socket.connect(params, socket1, connect_info)
      {:ok, socket2} = Socket.connect(params, socket2, connect_info)

      assert socket1.assigns[:user_id] != socket2.assigns[:user_id]
    end
  end

  # ================================================================================================
  # Connect Tests with Session
  # ================================================================================================

  describe "connect/3 with session" do
    test "extracts user_id from session" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{}

      connect_info = %{
        session: %{"user_id" => "session_user_123"},
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:user_id] == "session_user_123"
      assert socket.assigns[:user_context][:roles] == [:user]
      assert socket.assigns[:user_context][:anonymous] == false
    end

    test "session nil user_id falls back to anonymous" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{}

      connect_info = %{
        session: %{"user_id" => nil},
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:user_id] =~ "anonymous:"
    end
  end

  # ================================================================================================
  # Client IP Extraction Tests
  # ================================================================================================

  describe "client IP extraction" do
    test "extracts IP from x-forwarded-for header" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        x_headers: [{"x-forwarded-for", "203.0.113.50, 70.41.3.18, 150.172.238.178"}],
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "203.0.113.50"
    end

    test "trims whitespace from x-forwarded-for" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        x_headers: [{"x-forwarded-for", "  10.0.0.1  , 20.0.0.1"}],
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "10.0.0.1"
    end

    test "falls back to peer_data when no x-forwarded-for" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        x_headers: [],
        peer_data: %{address: {192, 168, 1, 50}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "192.168.1.50"
    end

    test "uses peer_data when x_headers is nil" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}
      connect_info = %{peer_data: %{address: {10, 20, 30, 40}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "10.20.30.40"
    end

    test "handles missing peer_data gracefully" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}
      connect_info = %{}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "unknown"
    end

    test "handles IPv6 address format" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        peer_data: %{address: {0, 0, 0, 0, 0, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      # IPv6 tuple joined with dots
      assert socket.assigns[:client_ip] == "0.0.0.0.0.0.0.1"
    end
  end

  # ================================================================================================
  # Socket Assigns Initialization Tests
  # ================================================================================================

  describe "socket assigns initialization" do
    test "initializes connected_at timestamp" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert %DateTime{} = socket.assigns[:connected_at]
    end

    test "initializes subscriptions as empty MapSet" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:subscriptions] == MapSet.new()
    end

    test "initializes user_context with all required fields" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "prism_testtoken"}
      connect_info = %{peer_data: %{address: {127, 0, 0, 1}}}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      context = socket.assigns[:user_context]
      assert Map.has_key?(context, :roles)
      assert Map.has_key?(context, :anonymous)
    end
  end

  # ================================================================================================
  # ID Function Tests
  # ================================================================================================

  describe "id/1" do
    test "returns user socket ID for authenticated users" do
      socket = %Phoenix.Socket{
        assigns: %{user_id: "user_12345"}
      }

      assert Socket.id(socket) == "user_socket:user_12345"
    end

    test "returns nil for socket without user_id" do
      socket = %Phoenix.Socket{assigns: %{}}

      assert Socket.id(socket) == nil
    end

    test "returns nil when user_id is nil" do
      socket = %Phoenix.Socket{assigns: %{user_id: nil}}

      assert Socket.id(socket) == nil
    end

    test "handles various user_id formats" do
      for user_id <- ["simple", "user:123", "api_user:abc", "anonymous:xyz123"] do
        socket = %Phoenix.Socket{assigns: %{user_id: user_id}}
        assert Socket.id(socket) == "user_socket:#{user_id}"
      end
    end
  end

  # ================================================================================================
  # Socket Timeout Tests
  # ================================================================================================

  describe "socket_timeout/0" do
    test "returns configured timeout value" do
      timeout = Socket.socket_timeout()

      assert is_integer(timeout)
      assert timeout > 0
    end

    test "returns consistent value on multiple calls" do
      timeout1 = Socket.socket_timeout()
      timeout2 = Socket.socket_timeout()

      assert timeout1 == timeout2
    end
  end

  # ================================================================================================
  # Edge Cases
  # ================================================================================================

  describe "edge cases" do
    test "handles empty connect_info" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}
      connect_info = %{}

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "unknown"
    end

    test "handles nil in x_headers list" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        x_headers: [{"other-header", "value"}],
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      assert socket.assigns[:client_ip] == "127.0.0.1"
    end

    test "token takes precedence over session" do
      socket = %Phoenix.Socket{assigns: %{}}
      params = %{"token" => "test_token"}

      connect_info = %{
        session: %{"user_id" => "session_user"},
        peer_data: %{address: {127, 0, 0, 1}}
      }

      {:ok, socket} = Socket.connect(params, socket, connect_info)

      # Token authentication should take precedence
      assert socket.assigns[:user_id] == "test_user"
    end
  end
end
