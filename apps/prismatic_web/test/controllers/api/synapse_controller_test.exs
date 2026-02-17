defmodule PrismaticWeb.API.SynapseControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.CrossDomainPubSub
  alias Phoenix.PubSub

  @pubsub_server Prismatic.PubSub
  @ai_topic "cross_domain:ai"

  setup do
    # Subscribe to the AI topic to intercept broadcasted messages
    PubSub.subscribe(@pubsub_server, @ai_topic)
    :ok
  end

  describe "POST /api/v1/synapse/context-update" do
    test "when payload is valid, broadcasts event and returns 204", %{conn: conn} do
      payload = %{
        "target" => "gemini",
        "timestamp" => "2026-02-17T10:00:00Z"
      }

      conn = post(conn, "/api/v1/synapse/context-update", payload)

      assert response(conn, 204)

      # Assert that the correct event was broadcast via CrossDomainPubSub
      assert_broadcast {:cross_domain_event, :ai, expected_event}, 500
      
      # We can perform a deeper check on the broadcasted event if needed
      assert %{
               type: :ai_context_updated,
               target: "gemini",
               timestamp: "2026-02-17T10:00:00Z",
               source: "Project Synapse Hook"
             } = expected_event
    end

    test "when payload is invalid, returns 400", %{conn: conn} do
      # Payload missing "target"
      payload = %{"timestamp" => "2026-02-17T10:00:00Z"}

      conn = post(conn, "/api/v1/synapse/context-update", payload)

      assert response(conn, 400)
      assert conn.resp_body == "{"error":"Invalid payload. Missing 'target' or 'timestamp'."}"
      
      # Ensure no message was broadcast on invalid payload
      refute_broadcast _
    end

    test "when payload is empty, returns 400", %{conn: conn} do
      conn = post(conn, "/api/v1/synapse/context-update", %{})

      assert response(conn, 400)
      assert conn.resp_body == "{"error":"Invalid payload. Missing 'target' or 'timestamp'."}"
      
      refute_broadcast _
    end
  end
end
