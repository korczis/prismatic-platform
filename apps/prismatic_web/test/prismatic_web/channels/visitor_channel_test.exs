defmodule PrismaticWeb.VisitorChannelTest do
  @moduledoc """
  Tests for the Visitor Intelligence Phoenix Channel.

  Tests channel joining, event handling, and reverse channel functionality.
  """

  use PrismaticWeb.ChannelCase

  alias PrismaticWeb.VisitorChannel
  alias PrismaticWeb.VisitorSocket

  describe "socket connection" do
    test "connects with visitor_id" do
      params = %{"visitor_id" => "test_visitor_123", "session_id" => "session_456"}

      assert {:ok, socket} = connect(VisitorSocket, params, %{})
      assert socket.assigns.visitor_id == "test_visitor_123"
      assert socket.assigns.session_id == "session_456"
    end

    test "generates visitor_id if not provided" do
      params = %{}

      assert {:ok, socket} = connect(VisitorSocket, params, %{})
      assert socket.assigns.visitor_id
      assert String.starts_with?(socket.assigns.visitor_id, "anon_")
    end

    test "assigns fingerprint_hash from params" do
      params = %{
        "visitor_id" => "test_visitor",
        "fingerprint_hash" => "abc123hash"
      }

      assert {:ok, socket} = connect(VisitorSocket, params, %{})
      assert socket.assigns.fingerprint_hash == "abc123hash"
    end
  end

  describe "channel joining" do
    setup do
      params = %{"visitor_id" => "test_visitor_123", "session_id" => "session_456"}
      {:ok, socket} = connect(VisitorSocket, params, %{})
      {:ok, socket: socket}
    end

    test "joins visitor:lobby channel", %{socket: socket} do
      assert {:ok, reply, _socket} = subscribe_and_join(socket, VisitorChannel, "visitor:lobby")
      assert reply.status == "connected"
      assert reply.visitor_id == "test_visitor_123"
    end

    test "joins visitor:{visitor_id} private channel", %{socket: socket} do
      assert {:ok, reply, _socket} = subscribe_and_join(socket, VisitorChannel, "visitor:test_visitor_123")
      assert reply.status == "connected"
      assert reply.visitor_id == "test_visitor_123"
    end

    test "rejects joining other visitor's private channel", %{socket: socket} do
      assert {:error, %{reason: "unauthorized"}} = subscribe_and_join(socket, VisitorChannel, "visitor:other_visitor")
    end
  end

  describe "event handling" do
    setup do
      params = %{"visitor_id" => "test_visitor_123", "session_id" => "session_456"}
      {:ok, socket} = connect(VisitorSocket, params, %{})
      {:ok, _reply, socket} = subscribe_and_join(socket, VisitorChannel, "visitor:lobby")
      {:ok, socket: socket}
    end

    test "handles 'event' with payload", %{socket: socket} do
      ref = push(socket, "event", %{"type" => "click", "data" => %{"x" => 100, "y" => 200}})

      assert_reply ref, :ok, %{received: true}
    end

    test "handles 'pageview' event", %{socket: socket} do
      ref =
        push(socket, "pageview", %{
          "url" => "https://example.com/page",
          "title" => "Test Page",
          "referrer" => "https://google.com"
        })

      assert_reply ref, :ok, %{received: true}
    end

    test "handles 'fingerprint' submission", %{socket: socket} do
      ref =
        push(socket, "fingerprint", %{
          "hash" => "fp_hash_12345",
          "components" => %{
            "canvas" => "canvas_hash",
            "webgl" => "webgl_hash",
            "fonts" => ["Arial", "Times"]
          },
          "entropy" => 42.5
        })

      assert_reply ref, :ok, %{stored: true, hash: "fp_hash_12345"}
    end

    test "handles 'evercookie_sync' event", %{socket: socket} do
      ref =
        push(socket, "evercookie_sync", %{
          "localStorage" => true,
          "sessionStorage" => true,
          "cookie" => true,
          "indexedDB" => false,
          "windowName" => true
        })

      assert_reply ref, :ok, %{synced: true, missing: ["indexedDB"]}
    end

    test "handles 'pong' heartbeat", %{socket: socket} do
      push(socket, "pong", %{})

      # pong doesn't reply, just updates activity
      refute_receive {:reply, _, _}, 100
    end

    test "handles 'identify' event", %{socket: socket} do
      ref =
        push(socket, "identify", %{
          "user_id" => "user_123",
          "traits" => %{
            "email" => "test@example.com",
            "name" => "Test User"
          }
        })

      assert_reply ref, :ok, %{identified: true}
    end

    test "handles 'js_result' from reverse channel", %{socket: socket} do
      push(socket, "js_result", %{
        "execution_id" => "exec_123",
        "success" => true,
        "result" => "executed"
      })

      # js_result doesn't reply
      refute_receive {:reply, _, _}, 100
    end
  end

  describe "reverse channel" do
    setup do
      params = %{"visitor_id" => "test_visitor_123", "session_id" => "session_456"}
      {:ok, socket} = connect(VisitorSocket, params, %{})
      {:ok, _reply, socket} = subscribe_and_join(socket, VisitorChannel, "visitor:lobby")
      {:ok, socket: socket}
    end

    test "receives request_fingerprint after join", %{socket: _socket} do
      # After joining, should receive fingerprint request
      assert_push "request_fingerprint", %{reason: "initial_join", include_components: true}
    end
  end

  describe "PubSub integration" do
    setup do
      params = %{"visitor_id" => "test_visitor_123", "session_id" => "session_456"}
      {:ok, socket} = connect(VisitorSocket, params, %{})
      {:ok, _reply, socket} = subscribe_and_join(socket, VisitorChannel, "visitor:lobby")

      # Subscribe to PubSub to verify broadcasts
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence")

      {:ok, socket: socket}
    end

    test "broadcasts visitor_joined event on join", %{socket: _socket} do
      assert_receive {:visitor_event, %{type: "visitor_joined", visitor_id: "test_visitor_123"}}
    end

    test "broadcasts event on 'event' message", %{socket: socket} do
      push(socket, "event", %{"type" => "custom", "data" => %{"key" => "value"}})

      assert_receive {:visitor_event, %{type: "custom", visitor_id: "test_visitor_123"}}
    end

    test "broadcasts fingerprint_captured on fingerprint submission", %{socket: socket} do
      push(socket, "fingerprint", %{
        "hash" => "test_hash",
        "components" => %{},
        "entropy" => 30.0
      })

      assert_receive {:visitor_event, %{type: "fingerprint_captured", visitor_id: "test_visitor_123"}}
    end
  end
end
