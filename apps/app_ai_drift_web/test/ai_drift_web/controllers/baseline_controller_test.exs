defmodule AppAiDriftWeb.BaselineControllerTest do
  use AppAiDriftWeb.ConnCase

  alias AppAiDrift.Storage.BaselineStore

  setup do
    # BaselineManager is already started by the application
    :ok
  end

  describe "create/2" do
    test "creates baseline with valid params", %{conn: conn} do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "tenant-123",
        "baseline_type" => "rolling"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-tenant-id", "tenant-123")
        |> post("/api/v1/baselines", params)

      assert %{
               "baseline" => baseline,
               "message" => "Baseline created successfully"
             } = json_response(conn, 200)

      assert baseline["system_id"] == "test-system"
      assert baseline["tenant_id"] == "tenant-123"
      assert baseline["baseline_type"] == "rolling"
      assert baseline["statistics"]
    end

    test "returns error for missing required params", %{conn: conn} do
      params = %{
        "baseline_type" => "rolling"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/baselines", params)

      assert %{
               "error" => %{
                 "code" => "missing_params",
                 "message" => "tenant_id and system_id are required"
               }
             } = json_response(conn, 422)
    end

    test "creates initial baseline type", %{conn: conn} do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "tenant-123",
        "baseline_type" => "initial"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/baselines", params)

      assert %{
               "baseline" => baseline,
               "message" => "Baseline created successfully"
             } = json_response(conn, 200)

      assert baseline["baseline_type"] == "initial"
    end

    test "creates seasonal baseline type", %{conn: conn} do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "tenant-123",
        "baseline_type" => "seasonal"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/baselines", params)

      assert %{
               "baseline" => baseline,
               "message" => "Baseline created successfully"
             } = json_response(conn, 200)

      assert baseline["baseline_type"] == "seasonal"
    end
  end

  describe "index/2" do
    test "lists baselines for tenant", %{conn: conn} do
      # Create a baseline first
      {:ok, _baseline} =
        BaselineStore.store_baseline(%{
          system_id: "test-system",
          tenant_id: "tenant-123",
          version: "v1",
          computed_at: DateTime.utc_now(),
          statistics: %{"mean" => 0.5, "std" => 0.1, "min" => 0.0, "max" => 1.0},
          sample_size: 100
        })

      conn =
        conn
        |> put_req_header("x-tenant-id", "tenant-123")
        |> get("/api/v1/baselines")

      assert %{"baselines" => baselines} = json_response(conn, 200)
      assert is_list(baselines)
    end

    test "filters baselines by system_id", %{conn: conn} do
      # Create baselines for different systems
      {:ok, _} =
        BaselineStore.store_baseline(%{
          system_id: "system-1",
          tenant_id: "tenant-123",
          version: "v1",
          computed_at: DateTime.utc_now(),
          statistics: %{"mean" => 0.5, "std" => 0.1, "min" => 0.0, "max" => 1.0},
          sample_size: 100
        })

      {:ok, _} =
        BaselineStore.store_baseline(%{
          system_id: "system-2",
          tenant_id: "tenant-123",
          version: "v1",
          computed_at: DateTime.utc_now(),
          statistics: %{"mean" => 0.5, "std" => 0.1, "min" => 0.0, "max" => 1.0},
          sample_size: 100
        })

      conn =
        conn
        |> put_req_header("x-tenant-id", "tenant-123")
        |> get("/api/v1/baselines?system_id=system-1")

      assert %{"baselines" => baselines} = json_response(conn, 200)
      assert Enum.all?(baselines, &(&1["system_id"] == "system-1"))
    end

    test "returns error for missing tenant_id", %{conn: conn} do
      conn = get(conn, "/api/v1/baselines")

      assert %{
               "error" => %{
                 "code" => "missing_tenant",
                 "message" => "tenant_id is required"
               }
             } = json_response(conn, 400)
    end

    test "supports pagination", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-tenant-id", "tenant-123")
        |> get("/api/v1/baselines?limit=10&offset=0")

      assert %{"baselines" => _baselines} = json_response(conn, 200)
    end
  end

  describe "show/2" do
    test "returns baseline by id", %{conn: conn} do
      {:ok, baseline} =
        BaselineStore.store_baseline(%{
          system_id: "test-system",
          tenant_id: "tenant-123",
          version: "v1",
          computed_at: DateTime.utc_now(),
          statistics: %{"mean" => 0.5, "std" => 0.1, "min" => 0.0, "max" => 1.0},
          sample_size: 100
        })

      conn =
        conn
        |> put_req_header("x-tenant-id", "tenant-123")
        |> get("/api/v1/baselines/#{baseline.id}")

      response = json_response(conn, 200)
      assert response["id"] == baseline.id
      assert response["system_id"] == "test-system"
    end

    test "returns 404 for non-existent baseline", %{conn: conn} do
      fake_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("x-tenant-id", "tenant-123")
        |> get("/api/v1/baselines/#{fake_id}")

      assert %{
               "error" => %{
                 "code" => "not_found",
                 "message" => "Baseline not found"
               }
             } = json_response(conn, 404)
    end

    test "returns error for missing tenant_id", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/api/v1/baselines/#{fake_id}")

      assert %{
               "error" => %{
                 "code" => "missing_tenant",
                 "message" => "tenant_id is required"
               }
             } = json_response(conn, 400)
    end
  end
end
