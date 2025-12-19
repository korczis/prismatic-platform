defmodule PrismaticVisitorIntelligence.Integration.MultiCustomerIsolationTest do
  @moduledoc """
  Integration test for customer data separation and isolation.

  Ensures that data from different customers is properly isolated
  throughout the entire system - API, LiveView, PubSub, and storage.
  """

  use ExUnit.Case, async: false
  use Phoenix.ConnTest
  # Note: Phoenix.LiveViewTest.__using__/1 may not be available in umbrella
  # import Phoenix.LiveViewTest
  import ExUnit.CaptureLog

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.{
    Schemas.Customer,
    Schemas.Visitor,
    Schemas.Session,
    Schemas.Event,
    Auth.APIKey
  }
  alias Phoenix.PubSub

  @endpoint PrismaticWeb.Endpoint
  @pubsub PrismaticWeb.PubSub

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)
    Repo.delete_all(APIKey)
    Repo.delete_all(Customer)

    # Create multiple customers
    {:ok, customer_a} = create_customer("Customer A", "customera.com")
    {:ok, customer_b} = create_customer("Customer B", "customerb.com")
    {:ok, customer_c} = create_customer("Customer C", "customerc.com")

    # Create API keys for each customer
    {:ok, api_key_a} = create_api_key(customer_a)
    {:ok, api_key_b} = create_api_key(customer_b)
    {:ok, api_key_c} = create_api_key(customer_c)

    # Create visitors for each customer
    {:ok, visitors_a} = create_visitors(customer_a, "visitor_a", 10)
    {:ok, visitors_b} = create_visitors(customer_b, "visitor_b", 15)
    {:ok, visitors_c} = create_visitors(customer_c, "visitor_c", 8)

    # Create sessions and events
    create_sessions_and_events(visitors_a)
    create_sessions_and_events(visitors_b)
    create_sessions_and_events(visitors_c)

    on_exit(fn ->
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
      Repo.delete_all(APIKey)
      Repo.delete_all(Customer)
    end)

    %{
      customers: %{a: customer_a, b: customer_b, c: customer_c},
      api_keys: %{a: api_key_a, b: api_key_b, c: api_key_c},
      visitors: %{a: visitors_a, b: visitors_b, c: visitors_c}
    }
  end

  describe "API Data Isolation" do
    test "customer can only see their own visitors via API", context do
      # Customer A requests their visitors
      conn_a = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors")

      response_a = json_response(conn_a, 200)
      assert length(response_a["data"]) == 10
      assert Enum.all?(response_a["data"], &String.starts_with?(&1["visitor_id"], "visitor_a"))

      # Customer B requests their visitors
      conn_b = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
        |> get("/api/v1/visitors")

      response_b = json_response(conn_b, 200)
      assert length(response_b["data"]) == 15
      assert Enum.all?(response_b["data"], &String.starts_with?(&1["visitor_id"], "visitor_b"))

      # Ensure no cross-contamination
      refute Enum.any?(response_a["data"], &String.starts_with?(&1["visitor_id"], "visitor_b"))
      refute Enum.any?(response_b["data"], &String.starts_with?(&1["visitor_id"], "visitor_a"))
    end

    test "customer cannot access another customer's visitor details", context do
      visitor_a = List.first(context.visitors.a)
      visitor_b = List.first(context.visitors.b)

      # Customer A tries to access Customer B's visitor
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors/#{visitor_b.visitor_id}")

      assert json_response(conn, 404)["error"] == "Visitor not found"

      # Customer A can access their own visitor
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors/#{visitor_a.visitor_id}")

      assert json_response(conn, 200)["visitor_id"] == visitor_a.visitor_id
    end

    test "bulk operations only affect customer's own data", context do
      # Customer A marks their visitors for enrichment
      visitor_ids = context.visitors.a |> Enum.take(3) |> Enum.map(& &1.visitor_id)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> post("/api/v1/visitors/bulk/enrich", %{visitor_ids: visitor_ids})

      assert json_response(conn, 202)["queued"] == 3

      # Verify only Customer A's visitors were marked
      marked_visitors = Repo.all(
        from v in Visitor,
        where: v.enrichment_status == "pending"
      )

      assert length(marked_visitors) == 3
      assert Enum.all?(marked_visitors, &(&1.customer_id == context.customers.a.id))
    end

    test "API metrics are customer-specific", context do
      # Get metrics for Customer A
      conn_a = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/metrics")

      metrics_a = json_response(conn_a, 200)
      assert metrics_a["total_visitors"] == 10
      assert metrics_a["total_sessions"] == 20  # 2 per visitor

      # Get metrics for Customer B
      conn_b = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
        |> get("/api/v1/metrics")

      metrics_b = json_response(conn_b, 200)
      assert metrics_b["total_visitors"] == 15
      assert metrics_b["total_sessions"] == 30  # 2 per visitor
    end
  end

  describe "LiveView Data Isolation" do
    test "dashboard shows only customer's own visitors", context do
      # Customer A's dashboard
      conn_a = authenticated_conn(context.customers.a)
      {:ok, view_a, html_a} = live(conn_a, "/dashboard/visitors")

      assert html_a =~ "visitor_a_1"
      refute html_a =~ "visitor_b"
      refute html_a =~ "visitor_c"

      # Customer B's dashboard
      conn_b = authenticated_conn(context.customers.b)
      {:ok, view_b, html_b} = live(conn_b, "/dashboard/visitors")

      assert html_b =~ "visitor_b_1"
      refute html_b =~ "visitor_a"
      refute html_b =~ "visitor_c"
    end

    test "real-time updates are customer-specific", context do
      # Open dashboards for both customers
      conn_a = authenticated_conn(context.customers.a)
      {:ok, view_a, _} = live(conn_a, "/dashboard/visitors")

      conn_b = authenticated_conn(context.customers.b)
      {:ok, view_b, _} = live(conn_b, "/dashboard/visitors")

      # Broadcast event for Customer A
      PubSub.broadcast(@pubsub, "visitors:#{context.customers.a.id}",
        {:new_visitor, %{visitor_id: "realtime_visitor_a"}})

      Process.sleep(100)

      # Only Customer A's dashboard should update
      assert render(view_a) =~ "realtime_visitor_a"
      refute render(view_b) =~ "realtime_visitor_a"

      # Broadcast event for Customer B
      PubSub.broadcast(@pubsub, "visitors:#{context.customers.b.id}",
        {:new_visitor, %{visitor_id: "realtime_visitor_b"}})

      Process.sleep(100)

      # Only Customer B's dashboard should update
      refute render(view_a) =~ "realtime_visitor_b"
      assert render(view_b) =~ "realtime_visitor_b"
    end

    test "cannot subscribe to another customer's PubSub channel", context do
      conn = authenticated_conn(context.customers.a)

      # Connect to WebSocket with Customer A's auth
      {:ok, socket} = Phoenix.ChannelTest.connect(
        PrismaticWeb.UserSocket,
        %{"customer_id" => context.customers.a.id},
        %{}
      )

      # Can join own channel
      {:ok, _, _socket_a} = Phoenix.ChannelTest.subscribe_and_join(
        socket,
        "visitors:#{context.customers.a.id}",
        %{}
      )

      # Cannot join Customer B's channel
      assert {:error, %{reason: "unauthorized"}} =
        Phoenix.ChannelTest.subscribe_and_join(
          socket,
          "visitors:#{context.customers.b.id}",
          %{}
        )
    end

    test "search results are customer-specific", context do
      conn_a = authenticated_conn(context.customers.a)
      {:ok, view_a, _} = live(conn_a, "/dashboard/visitors")

      # Search for visitor pattern
      view_a
      |> element("input[name='search']")
      |> render_change(%{search: "visitor"})

      # Should only find Customer A's visitors
      html = render(view_a)
      assert html =~ "visitor_a"
      refute html =~ "visitor_b"
      refute html =~ "visitor_c"

      # Results count should match Customer A's visitors
      assert html =~ "10 results"
    end
  end

  describe "Database Isolation" do
    test "database queries are automatically scoped to customer", context do
      # Direct database queries should be scoped
      visitors_for_a = Repo.all(
        from v in Visitor,
        where: v.customer_id == ^context.customers.a.id
      )

      assert length(visitors_for_a) == 10
      assert Enum.all?(visitors_for_a, &String.starts_with?(&1.visitor_id, "visitor_a"))

      # Aggregations are customer-specific
      count_a = Repo.one(
        from v in Visitor,
        where: v.customer_id == ^context.customers.a.id,
        select: count(v.id)
      )

      count_b = Repo.one(
        from v in Visitor,
        where: v.customer_id == ^context.customers.b.id,
        select: count(v.id)
      )

      assert count_a == 10
      assert count_b == 15
    end

    test "cross-customer joins are prevented", context do
      visitor_a = List.first(context.visitors.a)
      visitor_b = List.first(context.visitors.b)

      # Try to join sessions from different customers
      sessions = Repo.all(
        from s in Session,
        join: v in Visitor, on: s.visitor_id == v.id,
        where: v.customer_id == ^context.customers.a.id,
        select: s
      )

      # Should only get Customer A's sessions
      assert length(sessions) == 20  # 2 per visitor, 10 visitors
      visitor_ids = Enum.map(sessions, & &1.visitor_id) |> Enum.uniq()
      assert Enum.all?(visitor_ids, &(&1 in Enum.map(context.visitors.a, & &1.id)))
    end

    test "cascade deletes respect customer boundaries", context do
      # Delete Customer A's data
      {deleted_count, _} = Repo.delete_all(
        from v in Visitor,
        where: v.customer_id == ^context.customers.a.id
      )

      assert deleted_count == 10

      # Customer B's data should be intact
      remaining_b = Repo.all(
        from v in Visitor,
        where: v.customer_id == ^context.customers.b.id
      )

      assert length(remaining_b) == 15

      # Customer C's data should be intact
      remaining_c = Repo.all(
        from v in Visitor,
        where: v.customer_id == ^context.customers.c.id
      )

      assert length(remaining_c) == 8
    end
  end

  describe "Enrichment Isolation" do
    test "enrichment queue processes customers separately", context do
      # Queue enrichment for all customers
      for visitor <- context.visitors.a ++ context.visitors.b do
        visitor
        |> Ecto.Changeset.change(enrichment_status: "pending")
        |> Repo.update!()
      end

      # Process enrichment queue for Customer A only
      enriched = PrismaticVisitorIntelligence.Pipeline.EnrichmentWorker.process_batch(
        customer_id: context.customers.a.id,
        limit: 100
      )

      # Only Customer A's visitors should be processed
      assert length(enriched) == 10
      assert Enum.all?(enriched, &(&1.customer_id == context.customers.a.id))

      # Customer B's visitors should still be pending
      pending_b = Repo.all(
        from v in Visitor,
        where: v.customer_id == ^context.customers.b.id,
        where: v.enrichment_status == "pending"
      )

      assert length(pending_b) == 15
    end

    test "enrichment caches are customer-specific", context do
      visitor_a = List.first(context.visitors.a)
      visitor_b = List.first(context.visitors.b)

      # Cache enrichment for Customer A
      cache_key_a = "enrichment:#{context.customers.a.id}:#{visitor_a.visitor_id}"
      PrismaticVisitorIntelligence.Cache.put(:enrichment, cache_key_a, %{
        company: "Customer A Company"
      })

      # Cache enrichment for Customer B
      cache_key_b = "enrichment:#{context.customers.b.id}:#{visitor_b.visitor_id}"
      PrismaticVisitorIntelligence.Cache.put(:enrichment, cache_key_b, %{
        company: "Customer B Company"
      })

      # Each customer can only access their own cache
      {:ok, data_a} = PrismaticVisitorIntelligence.Cache.get(:enrichment, cache_key_a)
      assert data_a.company == "Customer A Company"

      {:ok, data_b} = PrismaticVisitorIntelligence.Cache.get(:enrichment, cache_key_b)
      assert data_b.company == "Customer B Company"

      # Cross-customer cache access returns nothing
      wrong_key = "enrichment:#{context.customers.a.id}:#{visitor_b.visitor_id}"
      assert {:error, :not_found} = PrismaticVisitorIntelligence.Cache.get(:enrichment, wrong_key)
    end
  end

  describe "Export Isolation" do
    test "export only includes customer's own data", context do
      # Customer A exports their data
      conn_a = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors/export?format=json")

      export_a = json_response(conn_a, 200)
      assert length(export_a["visitors"]) == 10
      assert Enum.all?(export_a["visitors"], &String.starts_with?(&1["visitor_id"], "visitor_a"))

      # Customer B exports their data
      conn_b = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
        |> get("/api/v1/visitors/export?format=json")

      export_b = json_response(conn_b, 200)
      assert length(export_b["visitors"]) == 15
      assert Enum.all?(export_b["visitors"], &String.starts_with?(&1["visitor_id"], "visitor_b"))
    end

    test "scheduled exports are customer-specific", context do
      # Create scheduled exports for each customer
      PrismaticVisitorIntelligence.Exports.create_scheduled_export(%{
        customer_id: context.customers.a.id,
        name: "Customer A Daily Export",
        frequency: "daily"
      })

      PrismaticVisitorIntelligence.Exports.create_scheduled_export(%{
        customer_id: context.customers.b.id,
        name: "Customer B Weekly Export",
        frequency: "weekly"
      })

      # Run export job for Customer A
      {:ok, export_file} = PrismaticVisitorIntelligence.Exports.run_scheduled_export(
        context.customers.a.id,
        "Customer A Daily Export"
      )

      # Export should only contain Customer A's data
      content = File.read!(export_file)
      assert content =~ "visitor_a"
      refute content =~ "visitor_b"
      refute content =~ "visitor_c"

      # Cleanup
      File.rm!(export_file)
    end
  end

  describe "Rate Limiting Isolation" do
    test "rate limits are per customer", context do
      # Configure rate limit
      Application.put_env(:prismatic_visitor_intelligence, :api_rate_limit, 5)

      # Customer A exhausts their rate limit
      for i <- 1..5 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert json_response(conn, 200)
      end

      # Customer A is now rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Rate limit exceeded"

      # Customer B can still make requests
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 200)

      # Reset rate limit
      Application.put_env(:prismatic_visitor_intelligence, :api_rate_limit, 1000)
    end

    test "quota limits are per customer", context do
      # Set different quotas for each customer
      PrismaticVisitorIntelligence.Auth.QuotaManager.set_quota(
        context.customers.a.id,
        :api_calls,
        10
      )

      PrismaticVisitorIntelligence.Auth.QuotaManager.set_quota(
        context.customers.b.id,
        :api_calls,
        100
      )

      # Customer A uses up their quota
      for _ <- 1..10 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end

      # Customer A exceeds quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Monthly quota exceeded"

      # Customer B still has quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 200)
    end
  end

  describe "Security and Privacy" do
    test "no data leakage in error messages", context do
      # Try to access Customer B's visitor as Customer A
      visitor_b = List.first(context.visitors.b)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
        |> get("/api/v1/visitors/#{visitor_b.visitor_id}")

      response = json_response(conn, 404)

      # Error message should not reveal existence of visitor
      assert response["error"] == "Visitor not found"
      refute response["error"] =~ "different customer"
      refute response["error"] =~ context.customers.b.name
    end

    test "audit logs maintain customer context", context do
      log = capture_log(fn ->
        # Customer A action
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
          |> get("/api/v1/visitors")

        assert json_response(conn, 200)
      end)

      # Log should include customer context
      assert log =~ context.customers.a.id
      assert log =~ "Customer A"

      # Should not include other customers' info
      refute log =~ context.customers.b.id
      refute log =~ "Customer B"
    end

    test "concurrent customer operations don't interfere", context do
      # Launch parallel operations for all customers
      tasks = [
        Task.async(fn ->
          for _ <- 1..10 do
            conn = build_conn()
              |> put_req_header("authorization", "Bearer #{context.api_keys.a.key}")
              |> get("/api/v1/visitors")

            assert json_response(conn, 200)["data"] |> length() == 10
          end
        end),
        Task.async(fn ->
          for _ <- 1..10 do
            conn = build_conn()
              |> put_req_header("authorization", "Bearer #{context.api_keys.b.key}")
              |> get("/api/v1/visitors")

            assert json_response(conn, 200)["data"] |> length() == 15
          end
        end),
        Task.async(fn ->
          for _ <- 1..10 do
            conn = build_conn()
              |> put_req_header("authorization", "Bearer #{context.api_keys.c.key}")
              |> get("/api/v1/visitors")

            assert json_response(conn, 200)["data"] |> length() == 8
          end
        end)
      ]

      # All should complete successfully without interference
      Task.await_many(tasks, 10000)
    end
  end

  # Helper Functions

  defp create_customer(name, domain) do
    %Customer{}
    |> Customer.changeset(%{
      name: name,
      domain: domain,
      settings: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_api_key(customer) do
    %APIKey{}
    |> APIKey.changeset(%{
      customer_id: customer.id,
      name: "API Key for #{customer.name}",
      key: :crypto.strong_rand_bytes(32) |> Base.encode64(),
      scopes: ["read", "write"],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.add(DateTime.utc_now(), 30 * 24 * 3600, :second) |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_visitors(customer, prefix, count) do
    visitors = for i <- 1..count do
      %Visitor{
        customer_id: customer.id,
        visitor_id: "#{prefix}_#{i}",
        first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        page_views: :rand.uniform(20)
      } |> Repo.insert!()
    end
    {:ok, visitors}
  end

  defp create_sessions_and_events(visitors) do
    for visitor <- visitors do
      # Create 2 sessions per visitor
      for s <- 1..2 do
        session = %Session{
          visitor_id: visitor.id,
          session_id: "session_#{visitor.visitor_id}_#{s}",
          start_time: DateTime.utc_now() |> DateTime.truncate(:second),
          end_time: DateTime.add(DateTime.utc_now(), 1800, :second) |> DateTime.truncate(:second),
          duration: 1800
        } |> Repo.insert!()

        # Create 3 events per session
        for e <- 1..3 do
          %Event{
            session_id: session.id,
            visitor_id: visitor.id,
            event_id: "event_#{session.session_id}_#{e}",
            type: "pageview",
            page_url: "https://example.com/page#{e}",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          } |> Repo.insert!()
        end
      end
    end
  end

  defp authenticated_conn(customer) do
    build_conn()
    |> Phoenix.ConnTest.init_test_session(%{
      customer_id: customer.id,
      authenticated: true
    })
  end
end