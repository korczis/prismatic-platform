defmodule PrismaticWeb.Api.VisitorsControllerTest do
  @moduledoc """
  Comprehensive unit tests for VisitorsController.
  Tests customer API endpoints, filtering, pagination, and response formatting.
  """

  use PrismaticWeb.ConnCase, async: true

  import Mox
  import Phoenix.ConnTest

  alias PrismaticVisitorIntelligence.Schemas.VisitorCandidate
  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  setup :verify_on_exit!

  setup %{conn: conn} do
    # Setup authentication for protected endpoints
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("x-api-key", "test-api-key")

    expect(AuthMock, :validate_api_key, fn "test-api-key" ->
      {:ok, %{account_id: "acc_test", permissions: [:read_visitors]}}
    end)

    {:ok, conn: conn}
  end

  describe "GET /api/visitors" do
    test "returns paginated list of visitors", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn params ->
        assert params.page == 1
        assert params.page_size == 25

        {:ok,
         %{
           data: [
             %{
               session_id: Ecto.UUID.generate(),
               visitor_id: "visitor_1",
               first_seen: ~U[2024-01-15 10:00:00Z],
               last_seen: ~U[2024-01-15 11:00:00Z],
               page_views: 5,
               company: "TechCorp",
               inferred_role: "Engineering Manager"
             },
             %{
               session_id: Ecto.UUID.generate(),
               visitor_id: "visitor_2",
               first_seen: ~U[2024-01-15 09:00:00Z],
               last_seen: ~U[2024-01-15 09:30:00Z],
               page_views: 3,
               company: nil,
               inferred_role: nil
             }
           ],
           meta: %{
             total: 2,
             page: 1,
             page_size: 25,
             total_pages: 1
           }
         }}
      end)

      conn = get(conn, "/api/visitors")

      assert response = json_response(conn, 200)
      assert length(response["data"]) == 2
      assert response["meta"]["total"] == 2
      assert response["meta"]["page"] == 1
    end

    test "filters visitors by date range", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn params ->
        assert params.from == ~U[2024-01-01 00:00:00Z]
        assert params.to == ~U[2024-01-31 23:59:59Z]

        {:ok,
         %{
           data: [],
           meta: %{total: 0, page: 1, page_size: 25, total_pages: 0}
         }}
      end)

      conn =
        get(conn, "/api/visitors", %{
          "from" => "2024-01-01",
          "to" => "2024-01-31"
        })

      assert json_response(conn, 200)
    end

    test "filters visitors by company", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn params ->
        assert params.company == "TechCorp"

        {:ok,
         %{
           data: [
             %{
               session_id: Ecto.UUID.generate(),
               visitor_id: "visitor_techcorp",
               company: "TechCorp"
             }
           ],
           meta: %{total: 1, page: 1, page_size: 25, total_pages: 1}
         }}
      end)

      conn = get(conn, "/api/visitors", %{"company" => "TechCorp"})

      assert response = json_response(conn, 200)
      assert length(response["data"]) == 1
      assert hd(response["data"])["company"] == "TechCorp"
    end

    test "filters by identified status", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn params ->
        assert params.identified == true

        {:ok,
         %{
           data: [
             %{
               session_id: Ecto.UUID.generate(),
               visitor_id: "visitor_identified",
               email: "john@techcorp.com",
               name: "John Doe",
               identified: true
             }
           ],
           meta: %{total: 1, page: 1, page_size: 25, total_pages: 1}
         }}
      end)

      conn = get(conn, "/api/visitors", %{"identified" => "true"})

      assert response = json_response(conn, 200)
      assert hd(response["data"])["identified"] == true
    end

    test "sorts visitors by various fields", %{conn: conn} do
      test_cases = [
        {"last_seen", "desc"},
        {"page_views", "desc"},
        {"company", "asc"},
        {"first_seen", "asc"}
      ]

      for {sort_by, order} <- test_cases do
        expect(VisitorContextMock, :list_visitors, fn params ->
          assert params.sort_by == String.to_atom(sort_by)
          assert params.order == String.to_atom(order)

          {:ok, %{data: [], meta: %{total: 0, page: 1, page_size: 25, total_pages: 0}}}
        end)

        conn =
          build_conn()
          |> put_req_header("x-api-key", "test-api-key")
          |> get("/api/visitors", %{"sort_by" => sort_by, "order" => order})

        assert json_response(conn, 200)
      end
    end

    test "handles invalid parameters gracefully", %{conn: conn} do
      conn =
        get(conn, "/api/visitors", %{
          "page" => "not-a-number",
          "from" => "invalid-date"
        })

      assert response = json_response(conn, 422)
      assert response["error"] == "validation_error"
      assert response["errors"]["page"]
      assert response["errors"]["from"]
    end
  end

  describe "GET /api/visitors/:id" do
    test "returns detailed visitor information", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      expect(VisitorContextMock, :get_visitor, fn ^session_id ->
        {:ok,
         %{
           session_id: session_id,
           visitor_id: "visitor_123",
           first_seen: ~U[2024-01-15 10:00:00Z],
           last_seen: ~U[2024-01-15 11:30:00Z],
           page_views: 12,
           # seconds
           total_duration: 5400,
           company: %{
             name: "TechCorp",
             domain: "techcorp.com",
             industry: "Technology",
             size: "1000-5000"
           },
           candidates: [
             %{
               email: "john.doe@techcorp.com",
               name: "John Doe",
               title: "VP Engineering",
               confidence: 0.85,
               provider: "hunter"
             }
           ],
           inferences: %{
             role: "Technical Decision Maker",
             intent: "Product Evaluation",
             stage: "Consideration"
           },
           events: [
             %{
               type: "page_view",
               url: "/pricing",
               timestamp: ~U[2024-01-15 10:05:00Z],
               duration: 120
             },
             %{
               type: "download",
               url: "/whitepapers/roi-guide.pdf",
               timestamp: ~U[2024-01-15 10:15:00Z]
             }
           ]
         }}
      end)

      conn = get(conn, "/api/visitors/#{session_id}")

      assert response = json_response(conn, 200)
      assert response["session_id"] == session_id
      assert response["page_views"] == 12
      assert response["company"]["name"] == "TechCorp"
      assert length(response["candidates"]) == 1
      assert response["inferences"]["role"] == "Technical Decision Maker"
    end

    test "returns 404 for non-existent visitor", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      expect(VisitorContextMock, :get_visitor, fn ^session_id ->
        {:error, :not_found}
      end)

      conn = get(conn, "/api/visitors/#{session_id}")

      assert response = json_response(conn, 404)
      assert response["error"] == "not_found"
    end

    test "validates UUID format", %{conn: conn} do
      conn = get(conn, "/api/visitors/not-a-uuid")

      assert response = json_response(conn, 400)
      assert response["error"] == "invalid_id"
    end
  end

  describe "GET /api/visitors/:id/timeline" do
    test "returns visitor activity timeline", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      expect(VisitorContextMock, :get_visitor_timeline, fn ^session_id ->
        {:ok,
         [
           %{
             timestamp: ~U[2024-01-15 10:00:00Z],
             type: "session_start",
             details: %{referrer: "google.com"}
           },
           %{
             timestamp: ~U[2024-01-15 10:01:00Z],
             type: "page_view",
             details: %{url: "/", duration: 30}
           },
           %{
             timestamp: ~U[2024-01-15 10:05:00Z],
             type: "enrichment",
             details: %{company: "TechCorp", confidence: 0.9}
           },
           %{
             timestamp: ~U[2024-01-15 10:10:00Z],
             type: "identification",
             details: %{email: "john@techcorp.com", confidence: 0.85}
           }
         ]}
      end)

      conn = get(conn, "/api/visitors/#{session_id}/timeline")

      assert response = json_response(conn, 200)
      assert length(response["timeline"]) == 4
      assert hd(response["timeline"])["type"] == "session_start"
    end
  end

  describe "POST /api/visitors/export" do
    test "exports visitors data in CSV format", %{conn: conn} do
      expect(VisitorContextMock, :export_visitors, fn params ->
        assert params.format == :csv
        assert params.fields == [:session_id, :visitor_id, :company, :email, :page_views]

        csv_data = """
        session_id,visitor_id,company,email,page_views
        #{Ecto.UUID.generate()},visitor_1,TechCorp,john@techcorp.com,12
        #{Ecto.UUID.generate()},visitor_2,StartupInc,jane@startup.com,8
        """

        {:ok, csv_data}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/visitors/export", %{
          "format" => "csv",
          "fields" => ["session_id", "visitor_id", "company", "email", "page_views"]
        })

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/csv"]
      assert get_resp_header(conn, "content-disposition") != []

      assert conn.resp_body =~ "session_id,visitor_id,company,email,page_views"
    end

    test "exports visitors data in JSON format", %{conn: conn} do
      expect(VisitorContextMock, :export_visitors, fn params ->
        assert params.format == :json

        {:ok,
         [
           %{
             session_id: Ecto.UUID.generate(),
             visitor_id: "visitor_1",
             company: "TechCorp"
           }
         ]}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/visitors/export", %{"format" => "json"})

      assert response = json_response(conn, 200)
      assert is_list(response)
    end

    test "limits export size to prevent abuse", %{conn: conn} do
      expect(VisitorContextMock, :count_visitors, fn _params ->
        # Over limit
        100_001
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/visitors/export", %{"format" => "csv"})

      assert response = json_response(conn, 400)
      assert response["error"] == "export_limit_exceeded"
      assert response["limit"] == 100_000
    end
  end

  describe "GET /api/visitors/stats" do
    test "returns aggregated visitor statistics", %{conn: conn} do
      expect(VisitorContextMock, :get_visitor_stats, fn params ->
        assert params.from
        assert params.to

        {:ok,
         %{
           summary: %{
             total_visitors: 1523,
             identified_visitors: 342,
             total_page_views: 8745,
             # seconds
             average_session_duration: 245.7,
             bounce_rate: 0.32
           },
           top_companies: [
             %{name: "TechCorp", visitors: 45, page_views: 523},
             %{name: "StartupInc", visitors: 32, page_views: 287},
             %{name: "Enterprise Co", visitors: 28, page_views: 412}
           ],
           top_pages: [
             %{url: "/pricing", views: 823, avg_duration: 145},
             %{url: "/features", views: 687, avg_duration: 98},
             %{url: "/", views: 1245, avg_duration: 32}
           ],
           visitor_trends: [
             %{date: ~D[2024-01-01], visitors: 52, page_views: 287},
             %{date: ~D[2024-01-02], visitors: 48, page_views: 312},
             %{date: ~D[2024-01-03], visitors: 61, page_views: 398}
           ]
         }}
      end)

      conn =
        get(conn, "/api/visitors/stats", %{
          "from" => "2024-01-01",
          "to" => "2024-01-31"
        })

      assert response = json_response(conn, 200)
      assert response["summary"]["total_visitors"] == 1523
      assert length(response["top_companies"]) == 3
      assert length(response["visitor_trends"]) == 3
    end

    test "calculates conversion funnel", %{conn: conn} do
      expect(VisitorContextMock, :get_conversion_funnel, fn _params ->
        {:ok,
         %{
           steps: [
             %{name: "Landing Page", visitors: 1000, conversion_rate: 1.0},
             %{name: "Product Page", visitors: 650, conversion_rate: 0.65},
             %{name: "Pricing Page", visitors: 320, conversion_rate: 0.32},
             %{name: "Contact/Demo", visitors: 85, conversion_rate: 0.085}
           ],
           overall_conversion: 0.085
         }}
      end)

      conn = get(conn, "/api/visitors/funnel")

      assert response = json_response(conn, 200)
      assert length(response["steps"]) == 4
      assert response["overall_conversion"] == 0.085
    end
  end

  describe "authentication and authorization" do
    test "requires valid API key", %{conn: _conn} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> get("/api/visitors")

      assert json_response(conn, 401)["error"] == "unauthorized"
    end

    test "validates API key permissions", %{conn: _conn} do
      conn = put_req_header(build_conn(), "x-api-key", "limited-key")

      expect(AuthMock, :validate_api_key, fn "limited-key" ->
        # No permissions
        {:ok, %{account_id: "acc_limited", permissions: []}}
      end)

      conn = get(conn, "/api/visitors")

      assert json_response(conn, 403)["error"] == "insufficient_permissions"
    end

    test "enforces account-level data isolation", %{conn: _conn} do
      conn = put_req_header(build_conn(), "x-api-key", "account-a-key")

      expect(AuthMock, :validate_api_key, fn "account-a-key" ->
        {:ok, %{account_id: "acc_a", permissions: [:read_visitors]}}
      end)

      expect(VisitorContextMock, :list_visitors, fn params ->
        # Should automatically filter by account
        assert params.account_id == "acc_a"

        {:ok, %{data: [], meta: %{total: 0, page: 1, page_size: 25, total_pages: 0}}}
      end)

      conn = get(conn, "/api/visitors")
      assert json_response(conn, 200)
    end
  end

  describe "response caching" do
    test "caches frequently accessed data", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      expect(VisitorContextMock, :get_visitor, 1, fn ^session_id ->
        {:ok,
         %{
           session_id: session_id,
           visitor_id: "cached_visitor",
           cache_key: "visitor:#{session_id}",
           # 5 minutes
           ttl: 300
         }}
      end)

      # First request - hits database
      conn = get(conn, "/api/visitors/#{session_id}")
      assert json_response(conn, 200)

      # Second request - should use cache (mock expects only 1 call)
      conn =
        build_conn()
        |> put_req_header("x-api-key", "test-api-key")
        |> get("/api/visitors/#{session_id}")

      assert json_response(conn, 200)
      assert get_resp_header(conn, "x-cache") == ["HIT"]
    end

    test "respects cache control headers", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn _params ->
        {:ok, %{data: [], meta: %{total: 0, page: 1, page_size: 25, total_pages: 0}}}
      end)

      conn =
        conn
        |> put_req_header("cache-control", "no-cache")
        |> get("/api/visitors")

      assert json_response(conn, 200)
      assert get_resp_header(conn, "x-cache") == ["BYPASS"]
    end
  end

  describe "error handling" do
    test "handles database errors gracefully", %{conn: conn} do
      expect(VisitorContextMock, :list_visitors, fn _params ->
        {:error, :database_error}
      end)

      conn = get(conn, "/api/visitors")

      assert response = json_response(conn, 500)
      assert response["error"] == "internal_server_error"
      # Don't leak internal details
      refute response["details"]
    end

    test "validates query parameters", %{conn: conn} do
      conn =
        get(conn, "/api/visitors", %{
          "page" => -1,
          "page_size" => 1001
        })

      assert response = json_response(conn, 422)
      assert response["errors"]["page"] =~ "must be greater than 0"
      assert response["errors"]["page_size"] =~ "maximum is 1000"
    end
  end
end
