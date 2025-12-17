defmodule PrismaticVisitorIntelligence.Integration.EnrichmentPipelineTest do
  @moduledoc """
  Integration test for the complete enrichment pipeline.

  Tests the flow: Company enrichment → Role inference → API exposure,
  ensuring all stages work together correctly.
  """

  use ExUnit.Case, async: false
  # use Phoenix.ConnTest # Not available in this app

  import ExUnit.CaptureLog

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.{
    Schemas.Visitor,
    Schemas.Customer,
    Clients.MultiProviderEnrichment,
    Heuristics.RoleHypothesisEngine,
    Auth.APIKey,
    Pipeline.EnrichmentCoordinator
  }

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Clean database
    Repo.delete_all(Visitor)
    Repo.delete_all(Customer)
    Repo.delete_all(APIKey)

    # Create test customer and API key
    {:ok, customer} = create_test_customer()
    {:ok, api_key} = create_api_key(customer)

    # Create test visitors
    {:ok, visitors} = create_test_visitors(customer, 10)

    on_exit(fn ->
      Repo.delete_all(Visitor)
      Repo.delete_all(Customer)
      Repo.delete_all(APIKey)
    end)

    %{
      customer: customer,
      api_key: api_key,
      visitors: visitors
    }
  end

  describe "Complete Enrichment Pipeline" do
    test "enriches visitor with company data then infers role", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock company enrichment
      :meck.new(MultiProviderEnrichment, [:passthrough])
      :meck.expect(MultiProviderEnrichment, :enrich_company, fn _domain ->
        {:ok, %{
          name: "TechCorp Inc",
          domain: "techcorp.com",
          size: "100-500",
          industry: "Software",
          linkedin_url: "https://linkedin.com/company/techcorp",
          technologies: ["React", "AWS", "PostgreSQL"],
          funding_total: 15_000_000,
          employee_count: 250
        }}
      end)

      # Mock person enrichment
      :meck.expect(MultiProviderEnrichment, :enrich_person, fn _email ->
        {:ok, %{
          name: "Jane Smith",
          email: "jane@techcorp.com",
          linkedin_url: "https://linkedin.com/in/janesmith",
          title: "Engineering Manager",
          seniority: "manager",
          department: "engineering"
        }}
      end)

      # Start enrichment pipeline
      {:ok, enriched} = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)

      # Verify company enrichment
      assert enriched.company_name == "TechCorp Inc"
      assert enriched.company_size == "100-500"
      assert enriched.company_industry == "Software"

      # Verify person enrichment
      assert enriched.person_name == "Jane Smith"
      assert enriched.person_title == "Engineering Manager"

      # Verify role inference
      assert enriched.inferred_role
      assert enriched.inferred_seniority == "manager"
      assert enriched.inferred_department == "engineering"
      assert enriched.role_confidence >= 0.7

      :meck.unload()
    end

    test "handles partial enrichment gracefully", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock partial enrichment (company found, person not found)
      :meck.new(MultiProviderEnrichment, [:passthrough])
      :meck.expect(MultiProviderEnrichment, :enrich_company, fn _domain ->
        {:ok, %{
          name: "PartialCorp",
          domain: "partialcorp.com",
          size: "50-100"
        }}
      end)

      :meck.expect(MultiProviderEnrichment, :enrich_person, fn _email ->
        {:error, :not_found}
      end)

      # Enrich visitor
      {:ok, enriched} = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)

      # Should have company data
      assert enriched.company_name == "PartialCorp"
      assert enriched.company_size == "50-100"

      # Should not have person data
      assert is_nil(enriched.person_name)
      assert is_nil(enriched.person_email)

      # Should still attempt role inference based on behavior
      assert enriched.inferred_role in [nil, "visitor", "prospect"]
      assert enriched.role_confidence <= 0.5  # Low confidence without person data

      :meck.unload()
    end

    test "enrichment appears in API responses", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      # Enrich visitor first
      visitor
      |> Ecto.Changeset.change(%{
        company_name: "APITest Corp",
        company_domain: "apitest.com",
        company_size: "500-1000",
        person_name: "API Tester",
        person_email: "tester@apitest.com",
        person_title: "QA Lead",
        inferred_role: "decision_maker",
        role_confidence: 0.85,
        enriched_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      |> Repo.update!()

      # Fetch via API
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")

      response = json_response(conn, 200)

      # Should include all enrichment data
      assert response["company"]["name"] == "APITest Corp"
      assert response["company"]["domain"] == "apitest.com"
      assert response["company"]["size"] == "500-1000"

      assert response["person"]["name"] == "API Tester"
      assert response["person"]["email"] == "tester@apitest.com"
      assert response["person"]["title"] == "QA Lead"

      assert response["inference"]["role"] == "decision_maker"
      assert response["inference"]["confidence"] == 0.85

      assert response["enrichment_status"] == "complete"
      assert response["enriched_at"]
    end
  end

  describe "Multi-Provider Enrichment" do
    test "falls back to secondary providers on primary failure" do
      # Mock provider responses
      :meck.new(PrismaticVisitorIntelligence.Clients.Hunter, [:passthrough])
      :meck.new(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, [:passthrough])
      :meck.new(PrismaticVisitorIntelligence.Clients.Lusha, [:passthrough])

      # Hunter fails
      :meck.expect(PrismaticVisitorIntelligence.Clients.Hunter, :enrich, fn _ ->
        {:error, :rate_limited}
      end)

      # PeopleDataLabs succeeds
      :meck.expect(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, :enrich, fn _ ->
        {:ok, %{
          company: %{name: "PDL Company", domain: "pdl.com"},
          person: %{name: "PDL Person", email: "person@pdl.com"}
        }}
      end)

      # Lusha not called (PDL succeeded)
      :meck.expect(PrismaticVisitorIntelligence.Clients.Lusha, :enrich, fn _ ->
        raise "Should not be called"
      end)

      # Run enrichment
      result = MultiProviderEnrichment.enrich(%{domain: "test.com"})

      # Should get PDL data
      assert {:ok, data} = result
      assert data.company.name == "PDL Company"
      assert data.person.name == "PDL Person"

      :meck.unload()
    end

    test "merges data from multiple providers", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock providers with complementary data
      :meck.new(PrismaticVisitorIntelligence.Clients.Hunter, [:passthrough])
      :meck.new(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, [:passthrough])

      :meck.expect(PrismaticVisitorIntelligence.Clients.Hunter, :enrich, fn _ ->
        {:ok, %{
          person: %{
            email: "hunter@example.com",
            name: "Hunter Name"
          }
        }}
      end)

      :meck.expect(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, :enrich, fn _ ->
        {:ok, %{
          company: %{
            name: "PDL Company",
            size: "100-500",
            industry: "Technology"
          }
        }}
      end)

      # Run multi-provider enrichment
      {:ok, merged} = MultiProviderEnrichment.enrich_with_merge(visitor)

      # Should have data from both providers
      assert merged.person.email == "hunter@example.com"
      assert merged.person.name == "Hunter Name"
      assert merged.company.name == "PDL Company"
      assert merged.company.size == "100-500"

      :meck.unload()
    end

    test "handles all providers failing", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock all providers to fail
      :meck.new(PrismaticVisitorIntelligence.Clients.Hunter, [:passthrough])
      :meck.new(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, [:passthrough])
      :meck.new(PrismaticVisitorIntelligence.Clients.Lusha, [:passthrough])

      :meck.expect(PrismaticVisitorIntelligence.Clients.Hunter, :enrich, fn _ ->
        {:error, :api_error}
      end)

      :meck.expect(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, :enrich, fn _ ->
        {:error, :rate_limited}
      end)

      :meck.expect(PrismaticVisitorIntelligence.Clients.Lusha, :enrich, fn _ ->
        {:error, :invalid_credentials}
      end)

      # Run enrichment
      result = MultiProviderEnrichment.enrich(visitor)

      # Should return error with details
      assert {:error, reason} = result
      assert reason == :all_providers_failed or is_map(reason)

      :meck.unload()
    end
  end

  describe "Role Inference Engine" do
    test "infers technical role from behavior patterns" do
      behavior = %{
        pages_visited: [
          "/docs/api",
          "/docs/authentication",
          "/github",
          "/changelog",
          "/api-reference"
        ],
        time_on_pages: %{
          "/docs/api" => 450,
          "/docs/authentication" => 320,
          "/github" => 180
        },
        actions: ["viewed_code_sample", "copied_api_key", "downloaded_sdk"],
        referrer: "stackoverflow.com"
      }

      person = %{
        title: "Senior Software Engineer",
        department: "Engineering"
      }

      result = RoleHypothesisEngine.infer_role(behavior, person, nil)

      assert result.role == "technical_evaluator"
      assert result.confidence >= 0.8
      assert "developer" in result.personas
      assert result.intent == "technical_evaluation"
    end

    test "infers decision maker role from behavior" do
      behavior = %{
        pages_visited: [
          "/pricing",
          "/case-studies",
          "/about",
          "/contact-sales",
          "/enterprise"
        ],
        time_on_pages: %{
          "/pricing" => 180,
          "/case-studies" => 420
        },
        actions: ["clicked_contact_sales", "downloaded_whitepaper"],
        referrer: "linkedin.com"
      }

      person = %{
        title: "VP of Engineering",
        seniority: "executive"
      }

      company = %{
        size: "1000-5000",
        industry: "Finance"
      }

      result = RoleHypothesisEngine.infer_role(behavior, person, company)

      assert result.role == "decision_maker"
      assert result.confidence >= 0.85
      assert "executive" in result.personas
      assert result.intent == "purchase_evaluation"
      assert result.budget_authority == true
    end

    test "infers researcher role from academic behavior" do
      behavior = %{
        pages_visited: [
          "/blog/technical-deep-dive",
          "/docs/architecture",
          "/whitepaper",
          "/blog/benchmark-results"
        ],
        time_on_pages: %{
          "/blog/technical-deep-dive" => 600,
          "/docs/architecture" => 450
        },
        actions: ["downloaded_whitepaper", "subscribed_newsletter"],
        referrer: "scholar.google.com"
      }

      result = RoleHypothesisEngine.infer_role(behavior, nil, nil)

      assert result.role in ["researcher", "technical_evaluator"]
      assert result.confidence >= 0.6
      assert result.intent in ["research", "learning"]
    end

    test "low confidence when insufficient data" do
      sparse_behavior = %{
        pages_visited: ["/"],
        time_on_pages: %{"/" => 5},
        actions: []
      }

      result = RoleHypothesisEngine.infer_role(sparse_behavior, nil, nil)

      assert result.role in ["visitor", "unknown", nil]
      assert result.confidence < 0.3
    end
  end

  describe "Enrichment Pipeline Performance" do
    test "enriches multiple visitors in parallel", %{visitors: visitors} do
      # Take first 5 visitors
      test_visitors = Enum.take(visitors, 5)

      # Mock fast enrichment
      :meck.new(MultiProviderEnrichment, [:passthrough])
      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        Process.sleep(100)  # Simulate API call
        {:ok, %{
          company: %{name: "Parallel Corp"},
          person: %{name: "Parallel Person"}
        }}
      end)

      # Time parallel enrichment
      {time, results} = :timer.tc(fn ->
        tasks = Enum.map(test_visitors, fn visitor ->
          Task.async(fn ->
            EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
          end)
        end)

        Task.await_many(tasks, 5000)
      end)

      # Should complete in ~100ms (parallel), not 500ms (sequential)
      assert time < 200_000  # microseconds
      assert length(results) == 5
      assert Enum.all?(results, &match?({:ok, _}, &1))

      :meck.unload()
    end

    test "rate limits enrichment requests", %{visitors: visitors} do
      # Configure rate limit
      Application.put_env(:prismatic_visitor_intelligence, :enrichment_rate_limit, 3)

      # Mock enrichment
      :meck.new(MultiProviderEnrichment, [:passthrough])
      call_times = []

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        call_times = [System.monotonic_time(:millisecond) | call_times]
        {:ok, %{company: %{name: "RateLimited Corp"}}}
      end)

      # Try to enrich 5 visitors rapidly
      for visitor <- Enum.take(visitors, 5) do
        spawn(fn ->
          EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
        end)
      end

      Process.sleep(2000)

      # Check that calls were rate limited
      # With limit of 3, 5 calls should take some time
      sorted_times = Enum.sort(call_times)
      if length(sorted_times) >= 4 do
        time_span = List.last(sorted_times) - List.first(sorted_times)
        assert time_span > 500  # Should be spread over time
      end

      # Reset rate limit
      Application.delete_env(:prismatic_visitor_intelligence, :enrichment_rate_limit)
      :meck.unload()
    end

    test "caches enrichment results", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock enrichment
      :meck.new(MultiProviderEnrichment, [:passthrough])
      call_count = :counters.new(1, [])

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        :counters.add(call_count, 1, 1)
        {:ok, %{company: %{name: "Cached Corp"}}}
      end)

      # First enrichment
      {:ok, result1} = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
      assert result1.company_name == "Cached Corp"

      # Second enrichment (should use cache)
      {:ok, result2} = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
      assert result2.company_name == "Cached Corp"

      # Provider should only be called once
      assert :counters.get(call_count, 1) == 1

      :meck.unload()
    end
  end

  describe "Enrichment Error Recovery" do
    test "retries on transient failures", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock enrichment with transient failure
      :meck.new(MultiProviderEnrichment, [:passthrough])
      attempt = :counters.new(1, [])

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        count = :counters.add(attempt, 1, 1)
        if count <= 2 do
          {:error, :timeout}
        else
          {:ok, %{company: %{name: "Retry Success Corp"}}}
        end
      end)

      # Should retry and eventually succeed
      {:ok, result} = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
      assert result.company_name == "Retry Success Corp"
      assert :counters.get(attempt, 1) == 3  # Initial + 2 retries

      :meck.unload()
    end

    test "logs enrichment failures", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock permanent failure
      :meck.new(MultiProviderEnrichment, [:passthrough])
      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        {:error, :invalid_api_key}
      end)

      log = capture_log(fn ->
        result = EnrichmentCoordinator.enrich_visitor(visitor.visitor_id)
        assert {:error, _} = result
      end)

      assert log =~ "Enrichment failed"
      assert log =~ "invalid_api_key"
      assert log =~ visitor.visitor_id

      :meck.unload()
    end

    test "partial enrichment on provider timeout", %{visitors: visitors} do
      visitor = List.first(visitors)

      # Mock slow provider
      :meck.new(PrismaticVisitorIntelligence.Clients.Hunter, [:passthrough])
      :meck.expect(PrismaticVisitorIntelligence.Clients.Hunter, :enrich, fn _ ->
        Process.sleep(5000)  # Will timeout
        {:ok, %{person: %{name: "Too Late"}}}
      end)

      # Mock fast provider
      :meck.new(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, [:passthrough])
      :meck.expect(PrismaticVisitorIntelligence.Clients.PeopleDataLabs, :enrich, fn _ ->
        {:ok, %{company: %{name: "Fast Corp"}}}
      end)

      # Configure short timeout
      Application.put_env(:prismatic_visitor_intelligence, :enrichment_timeout, 1000)

      # Should get partial enrichment
      {:ok, result} = MultiProviderEnrichment.enrich_with_timeout(visitor, 1000)
      assert result.company.name == "Fast Corp"
      refute Map.has_key?(result, :person)  # Slow provider timed out

      # Reset config
      Application.delete_env(:prismatic_visitor_intelligence, :enrichment_timeout)
      :meck.unload()
    end
  end

  # Helper Functions

  defp create_test_customer do
    %Customer{}
    |> Customer.changeset(%{
      name: "Enrichment Test Customer",
      domain: "enrich-test.com",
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
      name: "Test API Key",
      key: :crypto.strong_rand_bytes(32) |> Base.encode64(),
      scopes: ["read"],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.add(DateTime.utc_now(), 3600, :second) |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_test_visitors(customer, count) do
    visitors = for i <- 1..count do
      %Visitor{
        customer_id: customer.id,
        visitor_id: "visitor_#{i}",
        first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        page_views: :rand.uniform(20),
        sessions_count: :rand.uniform(5)
      } |> Repo.insert!()
    end
    {:ok, visitors}
  end
end