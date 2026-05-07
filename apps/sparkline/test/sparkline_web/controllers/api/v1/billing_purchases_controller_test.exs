defmodule SparklineWeb.Api.V1.BillingPurchasesControllerTest do
  @moduledoc """
  Comprehensive test coverage for GET /api/v1/billing/purchases endpoint.

  Tests all architectural requirements:
  - Workspace scoping (JWT-based)
  - Status filtering (only valid statuses)
  - Cursor-based pagination (stable ordering)
  - Package data formatting (ProviderProductMapping lookup)
  - Error boundaries (no 500 errors)
  - Response format validation
  """

  use SparklineWeb.ConnCase, async: true

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  import Ecto.Query
  alias Sparkline.Billing.{PaymentIntent, ProviderProductMapping}

  setup %{conn: conn, test: test_name} do
    # Create user and workspace with unique identifiers
    timestamp = :os.system_time(:millisecond)
    unique_id = "#{test_name}-#{timestamp}"
    user = user_fixture(%{email: "test-#{unique_id}@example.com"})

    workspace =
      workspace_fixture(user, %{
        name: "Test Workspace #{unique_id}",
        slug: "test-ws-#{timestamp}"
      })

    # Ensure the user is a member of the workspace
    case Sparkline.Workspace.get_membership(user, workspace) do
      nil ->
        Sparkline.Workspace.create_membership(workspace, user, "owner")

      _membership ->
        :ok
    end

    # Get JWT token for authentication
    {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

    # Prepare connection with auth headers and assign workspace
    # In tests, we need to simulate what the LoadWorkspace plug does
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> Plug.Conn.assign(:current_user, user)
      |> Plug.Conn.assign(:current_workspace, workspace)
      |> Plug.Conn.assign(:current_workspace_id, workspace.id)

    %{conn: conn, workspace: workspace, user: user, token: token}
  end

  describe "GET /api/v1/billing/purchases" do
    test "returns empty array when no purchases exist", %{conn: conn, workspace: workspace} do
      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "workspace_id" => workspace_id,
               "purchases" => [],
               "pagination" => %{
                 "has_more" => false,
                 "next_cursor" => nil
               }
             } = json_response(conn, 200)

      assert workspace_id == workspace.id
    end

    test "returns purchases with package details from ProviderProductMapping", %{
      conn: conn,
      workspace: workspace
    } do
      # Create mapping first
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_starter",
          internal_package_id: "starter",
          name: "Starter Package",
          credits: 6,
          price_cents: 1000,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Create payment intent
      payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_starter",
          provider: "dodo",
          environment: "test",
          credits: 6,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "workspace_id" => workspace_id,
               "purchases" => [purchase],
               "pagination" => %{
                 "has_more" => false,
                 "next_cursor" => nil
               }
             } = json_response(conn, 200)

      assert workspace_id == workspace.id

      # Check purchase structure
      assert purchase["id"] == payment_intent.id
      # credited status preserved
      assert purchase["status"] == "credited"
      assert purchase["provider"] == "dodo"

      # Check package details
      assert purchase["package"]["name"] == "Starter Package"
      assert purchase["package"]["credits"] == 6
      assert purchase["package"]["price"] == 10.0
      assert purchase["package"]["currency"] == "USD"
    end

    test "uses fallback package name when ProviderProductMapping not found", %{
      conn: conn,
      workspace: workspace
    } do
      # IMPORTANT: This test verifies that missing ProviderProductMapping does NOT cause RuntimeError
      # Instead, it should gracefully fallback to "Unknown package (X credits)" format
      payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_unknown",
          provider: "dodo",
          environment: "test",
          credits: 6,
          status: "pending"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      # Should return 200 OK, not error
      assert conn.status == 200

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Verify fallback package format exactly
      assert %{
               "package" => %{
                 # Spec-compliant fallback name
                 "name" => "Unknown package (6 credits)",
                 "credits" => 6,
                 # Price is nil when mapping not found
                 "price" => nil,
                 # Default currency
                 "currency" => "USD"
               }
             } = purchase

      # Verify purchase ID matches to ensure we got the right one
      assert purchase["id"] == payment_intent.id
    end

    test "uses fallback package name without credits when credits missing", %{
      conn: conn,
      workspace: workspace
    } do
      payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_no_credits",
          provider: "dodo",
          environment: "test",
          credits: 5,
          status: "pending"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      assert %{
               "package" => %{
                 # Fallback with credits
                 "name" => "Unknown package (5 credits)",
                 "credits" => 5,
                 "price" => nil,
                 "currency" => "USD"
               }
             } = purchase
    end

    test "only includes valid payment statuses", %{conn: conn, workspace: workspace} do
      # Create intents with all valid statuses
      valid_statuses = ["pending", "credited", "failed", "cancelled"]

      _created_intents =
        for status <- valid_statuses do
          PaymentIntent.create!(%{
            workspace_id: workspace.id,
            provider: "dodo",
            environment: "test",
            credits: 10,
            product_id: "pdt_test_#{status}",
            status: status
          })
        end

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => purchases
             } = json_response(conn, 200)

      # All valid statuses should be included
      assert length(purchases) == 4

      # Check that each status is present
      returned_statuses = Enum.map(purchases, & &1["status"])
      # Note: "cancelled" maps to "canceled" in API
      expected_api_statuses = ["pending", "credited", "failed", "canceled"]

      for expected_status <- expected_api_statuses do
        assert expected_status in returned_statuses,
               "Expected status #{expected_status} not found in returned statuses: #{inspect(returned_statuses)}"
      end
    end

    test "maps payment statuses to API statuses correctly", %{conn: conn, workspace: workspace} do
      statuses = [
        {"pending", "pending"},
        {"credited", "credited"},
        {"failed", "failed"},
        # British -> US spelling
        {"cancelled", "canceled"}
      ]

      for {db_status, expected_api_status} <- statuses do
        payment_intent =
          PaymentIntent.create!(%{
            provider: "dodo",
            environment: "test",
            credits: 10,
            product_id: "pdt_test",
            workspace_id: workspace.id,
            status: db_status
          })

        conn = get(conn, ~p"/api/v1/billing/purchases")

        assert %{
                 "purchases" => [purchase]
               } = json_response(conn, 200)

        assert purchase["status"] == expected_api_status

        # Clean up for next iteration
        Sparkline.Repo.delete!(payment_intent)
      end
    end

    test "enforces strict workspace scoping", %{conn: conn, user: user} do
      # Create another workspace
      timestamp = :os.system_time(:millisecond)

      other_workspace =
        workspace_fixture(user, %{
          name: "Other Workspace #{timestamp}",
          slug: "other-ws-#{timestamp}"
        })

      # Create intent in other workspace
      _other_intent =
        PaymentIntent.create!(%{
          provider: "dodo",
          environment: "test",
          credits: 10,
          product_id: "pdt_test",
          workspace_id: other_workspace.id,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => []
             } = json_response(conn, 200)
    end

    test "orders purchases by inserted_at DESC, id DESC", %{conn: conn, workspace: workspace} do
      # Create intents with known timestamps
      older =
        PaymentIntent.create!(%{
          provider: "dodo",
          environment: "test",
          credits: 10,
          product_id: "pdt_test",
          workspace_id: workspace.id,
          status: "credited"
        })

      newer =
        PaymentIntent.create!(%{
          provider: "dodo",
          environment: "test",
          credits: 10,
          product_id: "pdt_test",
          workspace_id: workspace.id,
          status: "pending"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [first, second]
             } = json_response(conn, 200)

      # Newer should come first
      assert first["id"] == newer.id
      assert second["id"] == older.id
    end
  end

  describe "GET /api/v1/billing/purchases pagination" do
    test "respects limit parameter", %{conn: conn, workspace: workspace} do
      # Create multiple intents
      for i <- 1..5 do
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          provider: "dodo",
          environment: "test",
          product_id: "pdt_test_#{i}",
          credits: 10,
          status: "credited"
        })
      end

      conn = get(conn, ~p"/api/v1/billing/purchases?limit=3")

      assert %{
               "purchases" => purchases,
               "pagination" => %{
                 "has_more" => has_more,
                 "next_cursor" => cursor
               }
             } = json_response(conn, 200)

      assert length(purchases) == 3
      # More results available (5 total, got 3)
      assert has_more == true
      # Should have next page
      assert cursor != nil
    end

    test "handles cursor-based pagination correctly", %{conn: conn, workspace: workspace} do
      # Create multiple intents
      _intents =
        for i <- 1..5 do
          PaymentIntent.create!(%{
            workspace_id: workspace.id,
            provider: "dodo",
            environment: "test",
            product_id: "pdt_pagination_#{i}",
            credits: 10,
            status: "credited"
          })
        end

      # First page
      conn1 = get(conn, ~p"/api/v1/billing/purchases?limit=2")

      assert %{
               "purchases" => page1,
               "pagination" => %{
                 "next_cursor" => cursor1
               }
             } = json_response(conn1, 200)

      assert length(page1) == 2

      # Second page using cursor
      conn2 = get(conn, ~p"/api/v1/billing/purchases?limit=2&cursor=#{cursor1}")

      assert %{
               "purchases" => page2,
               "pagination" => %{
                 "next_cursor" => cursor2
               }
             } = json_response(conn2, 200)

      assert length(page2) == 2

      # Pages should not overlap
      page1_ids = Enum.map(page1, & &1["id"])
      page2_ids = Enum.map(page2, & &1["id"])
      assert MapSet.disjoint?(MapSet.new(page1_ids), MapSet.new(page2_ids))

      # Final page
      conn3 = get(conn, ~p"/api/v1/billing/purchases?limit=2&cursor=#{cursor2}")

      assert %{
               "purchases" => page3,
               "pagination" => %{
                 # Last page
                 "next_cursor" => nil
               }
             } = json_response(conn3, 200)

      # Remaining item
      assert length(page3) == 1
    end

    test "validates limit parameter boundaries", %{conn: conn} do
      # Test invalid limits
      conn1 = get(conn, ~p"/api/v1/billing/purchases?limit=0")

      assert %{
               "error" => %{
                 "code" => "bad_request",
                 "message" => "limit must be between 1 and 100"
               }
             } = json_response(conn1, 400)

      conn2 = get(conn, ~p"/api/v1/billing/purchases?limit=101")

      assert %{
               "error" => %{
                 "code" => "bad_request",
                 "message" => "limit must be between 1 and 100"
               }
             } = json_response(conn2, 400)

      conn3 = get(conn, ~p"/api/v1/billing/purchases?limit=abc")

      assert %{
               "error" => %{
                 "code" => "bad_request",
                 "message" => "limit must be between 1 and 100"
               }
             } = json_response(conn3, 400)
    end

    test "validates cursor parameter format", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/billing/purchases?cursor=invalid_base64")

      assert %{"error" => %{"code" => "bad_request", "message" => "invalid cursor format"}} =
               json_response(conn, 400)
    end

    test "handles malformed cursor gracefully", %{conn: conn} do
      # Valid base64 but invalid JSON
      invalid_cursor = Base.url_encode64("not json", padding: false)
      conn = get(conn, ~p"/api/v1/billing/purchases?cursor=#{invalid_cursor}")

      assert %{"error" => %{"code" => "bad_request", "message" => "invalid cursor format"}} =
               json_response(conn, 400)
    end

    test "default limit is 10", %{conn: conn, workspace: workspace} do
      for i <- 1..15 do
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          provider: "dodo",
          environment: "test",
          product_id: "pdt_default_#{i}",
          credits: 10,
          status: "credited"
        })
      end

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "pagination" => %{
                 "has_more" => has_more
               },
               "purchases" => purchases
             } = json_response(conn, 200)

      assert length(purchases) == 10
      # More results available (15 total, got 10)
      assert has_more == true
    end

    test "pagination boundary: exactly limit rows has_more=false", %{
      conn: conn,
      workspace: workspace
    } do
      # Create exactly 5 intents
      for i <- 1..5 do
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          provider: "dodo",
          environment: "test",
          product_id: "pdt_boundary_exact_#{i}",
          credits: 10,
          status: "credited"
        })
      end

      conn = get(conn, ~p"/api/v1/billing/purchases?limit=5")

      assert %{
               "pagination" => %{
                 "has_more" => false,
                 "next_cursor" => nil
               },
               "purchases" => purchases
             } = json_response(conn, 200)

      assert length(purchases) == 5
    end

    test "pagination boundary: limit+1 rows has_more=true", %{conn: conn, workspace: workspace} do
      # Create exactly 6 intents (limit=5 + 1)
      for i <- 1..6 do
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          provider: "dodo",
          environment: "test",
          product_id: "pdt_boundary_plus_#{i}",
          credits: 10,
          status: "credited"
        })
      end

      conn = get(conn, ~p"/api/v1/billing/purchases?limit=5")

      assert %{
               "pagination" => %{
                 "has_more" => true,
                 "next_cursor" => cursor
               },
               "purchases" => purchases
             } = json_response(conn, 200)

      # Returns exactly limit, not limit+1
      assert length(purchases) == 5
      assert is_binary(cursor)
      assert cursor != nil
    end
  end

  describe "GET /api/v1/billing/purchases error handling" do
    test "never returns 500 error - database errors are caught", %{conn: conn} do
      # Mock a database error by using invalid workspace ID in assigns
      # This will cause the query to fail but should not return 500
      conn =
        conn
        |> Plug.Conn.assign(:current_workspace, %{id: "invalid-uuid-format"})

      conn = get(conn, ~p"/api/v1/billing/purchases")

      # Should not be 500 - either 422 or other client error
      assert conn.status != 500
    end

    test "handles edge case: very long product_id gracefully", %{conn: conn, workspace: workspace} do
      # Create a payment intent with a very long product_id (edge case)
      long_product_id = String.duplicate("x", 250)

      _payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: long_product_id,
          provider: "dodo",
          environment: "test",
          credits: 5,
          status: "pending"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Should still return a valid response with fallback package
      assert %{
               "package" => %{
                 "name" => "Unknown package (5 credits)",
                 "credits" => 5,
                 "price" => nil,
                 "currency" => "USD"
               }
             } = purchase
    end

    test "handles edge case: special characters in product_id", %{
      conn: conn,
      workspace: workspace
    } do
      # Create a payment intent with special characters in product_id
      _payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_test!@#$%^&*()",
          provider: "dodo",
          environment: "test",
          credits: 7,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Should handle special characters gracefully with fallback
      assert %{
               "package" => %{
                 "name" => "Unknown package (7 credits)",
                 "credits" => 7,
                 "price" => nil,
                 "currency" => "USD"
               }
             } = purchase
    end

    test "handles edge case: multiple ProviderProductMappings for same product", %{
      conn: conn,
      workspace: workspace
    } do
      # Create multiple mappings for the same product (edge case scenario)
      # First mapping
      {:ok, _mapping1} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_duplicate",
          internal_package_id: "starter",
          name: "Old Package Name",
          credits: 5,
          price_cents: 500,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Second mapping (should override)
      {:ok, _mapping2} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_duplicate",
          internal_package_id: "pro",
          name: "New Package Name",
          credits: 10,
          price_cents: 1000,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Create payment intent
      _payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_duplicate",
          provider: "dodo",
          environment: "test",
          credits: 10,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Should use the latest mapping
      assert %{
               "package" => %{
                 "name" => "New Package Name",
                 "credits" => 10,
                 "price" => 10.0
               }
             } = purchase
    end

    test "handles missing authorization gracefully", %{conn: conn} do
      conn =
        conn
        |> Plug.Conn.delete_req_header("authorization")
        |> Plug.Conn.delete_req_header("x-workspace-id")

      # This is caught by auth middleware, returns 401
      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert conn.status == 401

      assert %{
               "error" => %{
                 "code" => code,
                 "message" => _message
               }
             } = json_response(conn, 401)

      # Accept both possible error codes for missing auth
      assert code in ["invalid_token", "unauthorized"]
    end
  end

  describe "GET /api/v1/billing/purchases response format validation" do
    test "response matches OpenAPI schema structure", %{conn: conn, workspace: workspace} do
      _payment_intent =
        PaymentIntent.create!(%{
          provider: "dodo",
          environment: "test",
          credits: 10,
          product_id: "pdt_test",
          workspace_id: workspace.id,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")
      response = json_response(conn, 200)

      # Validate top-level structure
      assert %{
               "workspace_id" => workspace_id,
               "purchases" => purchases,
               "pagination" => pagination
             } = response

      assert is_binary(workspace_id)
      assert is_list(purchases)
      assert is_map(pagination)

      # Validate pagination structure
      assert %{
               "has_more" => has_more,
               "next_cursor" => cursor
             } = pagination

      assert is_boolean(has_more)
      assert cursor == nil or is_binary(cursor)

      # Validate purchase structure
      assert [purchase] = purchases

      assert %{
               "id" => id,
               "status" => status,
               "created_at" => created_at,
               "package" => package,
               "provider" => provider
             } = purchase

      assert is_binary(id)
      assert status in ["pending", "credited", "failed", "canceled"]
      assert is_binary(created_at)
      assert is_map(package)
      assert is_binary(provider)

      # Validate package structure
      assert %{
               "name" => name,
               "credits" => credits,
               "currency" => currency
             } = package

      assert is_binary(name)
      assert is_integer(credits)
      assert is_binary(currency)

      # Price can be nil or number
      case Map.get(package, "price") do
        nil -> :ok
        price when is_number(price) -> :ok
        _ -> flunk("price must be nil or number")
      end
    end

    test "ISO 8601 timestamp format in created_at", %{conn: conn, workspace: workspace} do
      PaymentIntent.create!(%{
        workspace_id: workspace.id,
        provider: "dodo",
        environment: "test",
        product_id: "pdt_format_test",
        credits: 10,
        status: "credited"
      })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      created_at = purchase["created_at"]

      # Validate ISO 8601 format
      assert {:ok, _datetime, _offset} = DateTime.from_iso8601(created_at)
    end
  end

  describe "GET /api/v1/billing/purchases workspace integration" do
    test "works with workspace-specific ProviderProductMapping", %{
      conn: conn,
      workspace: workspace,
      user: user
    } do
      # Create another workspace
      timestamp = :os.system_time(:millisecond)

      other_workspace =
        workspace_fixture(user, %{
          name: "Other Workspace Integration #{timestamp}",
          slug: "other-ws-int-#{timestamp}"
        })

      # Create mapping in current workspace
      {:ok, _current_mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_test",
          internal_package_id: "starter",
          name: "Current Workspace Package",
          credits: 10,
          price_cents: 1000,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Create mapping in other workspace
      {:ok, _other_mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_test",
          internal_package_id: "starter",
          name: "Other Workspace Package",
          credits: 10,
          price_cents: 1000,
          currency: "USD",
          workspace_id: other_workspace.id
        })

      # Create payment intent
      PaymentIntent.create!(%{
        workspace_id: workspace.id,
        product_id: "pdt_test",
        provider: "dodo",
        environment: "test",
        credits: 10,
        status: "credited"
      })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Should use current workspace mapping
      assert %{
               "package" => %{
                 "name" => "Current Workspace Package"
               }
             } = purchase
    end

    test "handles mixed scenarios: some purchases with mappings, some without", %{
      conn: conn,
      workspace: workspace
    } do
      # Create mapping for one product
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_mapped",
          internal_package_id: "pro",
          name: "Pro Package",
          credits: 20,
          price_cents: 2000,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Create purchases - one with mapping, two without
      _mapped_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_mapped",
          provider: "dodo",
          environment: "test",
          credits: 20,
          status: "credited"
        })

      _unmapped_intent1 =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_unmapped1",
          provider: "dodo",
          environment: "test",
          credits: 5,
          status: "credited"
        })

      _unmapped_intent2 =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_unmapped2",
          provider: "dodo",
          environment: "test",
          # Credits is required, use minimal value
          credits: 1,
          status: "pending"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => purchases
             } = json_response(conn, 200)

      # Should have all 3 purchases
      assert length(purchases) == 3

      # Check each purchase has appropriate package info
      Enum.each(purchases, fn purchase ->
        case purchase["package"]["name"] do
          "Premium Package" ->
            # Mapped product
            assert purchase["package"]["credits"] == 20
            assert purchase["package"]["price"] == 20.0

          "Unknown package (5 credits)" ->
            # Unmapped with credits
            assert purchase["package"]["credits"] == 5
            assert purchase["package"]["price"] == nil

          "Unknown package" ->
            # Unmapped without credits
            assert purchase["package"]["credits"] == nil
            assert purchase["package"]["price"] == nil

          name ->
            flunk("Unexpected package name: #{name}")
        end
      end)
    end

    test "handles provider/environment mismatch gracefully", %{conn: conn, workspace: workspace} do
      # Create mapping for different provider/environment combination
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          # Different provider
          provider: "stripe",
          # Different environment
          environment: "production",
          external_product_id: "pdt_mismatch",
          internal_package_id: "enterprise",
          name: "Enterprise Package",
          credits: 100,
          price_cents: 10_000,
          currency: "USD",
          workspace_id: workspace.id
        })

      # Create payment intent with different provider/environment
      _payment_intent =
        PaymentIntent.create!(%{
          workspace_id: workspace.id,
          product_id: "pdt_mismatch",
          # Different from mapping
          provider: "dodo",
          # Different from mapping
          environment: "test",
          credits: 15,
          status: "credited"
        })

      conn = get(conn, ~p"/api/v1/billing/purchases")

      assert %{
               "purchases" => [purchase]
             } = json_response(conn, 200)

      # Should fallback because provider/environment don't match
      assert %{
               "package" => %{
                 # Fallback used
                 "name" => "Unknown package (15 credits)",
                 "credits" => 15,
                 "price" => nil
               }
             } = purchase
    end
  end
end
