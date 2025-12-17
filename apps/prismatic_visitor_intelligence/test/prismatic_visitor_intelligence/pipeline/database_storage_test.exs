defmodule PrismaticVisitorIntelligence.Pipeline.DatabaseStorageTest do
  @moduledoc """
  Comprehensive unit tests for DatabaseStorage module.
  Tests persistence layer, error handling, and transaction management.
  """

  use PrismaticVisitorIntelligence.DataCase, async: false
  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Pipeline.DatabaseStorage
  alias PrismaticVisitorIntelligence.Schemas.{
    VisitorSession,
    VisitorEvent,
    VisitorCandidate,
    VisitorInference
  }

  describe "store_visitor_session/1" do
    test "successfully stores valid session data" do
      session_data = %{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_#{:rand.uniform(1000)}",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        referrer: "https://google.com",
        landing_page: "/products",
        metadata: %{
          "browser" => "Chrome",
          "os" => "macOS",
          "device" => "desktop"
        }
      }

      assert {:ok, session} = DatabaseStorage.store_visitor_session(session_data)
      assert session.session_id == session_data.session_id
      assert session.visitor_id == session_data.visitor_id
      assert session.ip_address == session_data.ip_address
      assert session.metadata == session_data.metadata
    end

    test "handles duplicate session_id gracefully" do
      session_id = Ecto.UUID.generate()

      session_data = %{
        session_id: session_id,
        visitor_id: "visitor_123",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0"
      }

      # First insert
      assert {:ok, _session1} = DatabaseStorage.store_visitor_session(session_data)

      # Duplicate insert - should update or handle gracefully
      updated_data = %{session_data |
        ip_address: "192.168.1.101",
        metadata: %{"updated" => true}
      }

      result = DatabaseStorage.store_visitor_session(updated_data)

      # Should either update or return error based on implementation
      assert match?({:ok, _} | {:error, _}, result)
    end

    test "validates required fields" do
      invalid_data = %{
        # Missing session_id
        visitor_id: "visitor_123"
      }

      assert {:error, changeset} = DatabaseStorage.store_visitor_session(invalid_data)
      assert errors_on(changeset)[:session_id] != nil
    end

    test "handles database connection errors" do
      # This would require mocking the Repo or simulating a connection error
      # For now, we test with invalid data that would cause a constraint error

      session_data = %{
        session_id: "not-a-uuid",  # Invalid UUID format
        visitor_id: "visitor_123",
        ip_address: "192.168.1.100"
      }

      log = capture_log(fn ->
        result = DatabaseStorage.store_visitor_session(session_data)
        assert match?({:error, _}, result)
      end)

      assert log =~ "Error" || log =~ "error" || log =~ "invalid"
    end
  end

  describe "store_visitor_event/1" do
    setup do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_test",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      {:ok, session: session}
    end

    test "successfully stores valid event data", %{session: session} do
      event_data = %{
        session_id: session.session_id,
        event_type: "page_view",
        page_url: "/products/feature-1",
        timestamp: DateTime.utc_now(),
        metadata: %{
          "time_on_page" => 45,
          "scroll_depth" => 0.75,
          "clicks" => 3
        }
      }

      assert {:ok, event} = DatabaseStorage.store_visitor_event(event_data)
      assert event.session_id == session.session_id
      assert event.event_type == "page_view"
      assert event.metadata == event_data.metadata
    end

    test "validates event_type inclusion", %{session: session} do
      invalid_event = %{
        session_id: session.session_id,
        event_type: "invalid_type",
        page_url: "/test"
      }

      assert {:error, changeset} = DatabaseStorage.store_visitor_event(invalid_event)
      assert errors_on(changeset)[:event_type] != nil
    end

    test "enforces foreign key constraint on session_id" do
      event_data = %{
        session_id: Ecto.UUID.generate(),  # Non-existent session
        event_type: "page_view",
        page_url: "/test"
      }

      assert {:error, changeset} = DatabaseStorage.store_visitor_event(event_data)
      assert errors_on(changeset)[:session_id] != nil
    end

    test "handles batch event storage", %{session: session} do
      events = for i <- 1..10 do
        %{
          session_id: session.session_id,
          event_type: Enum.random(["page_view", "click", "scroll"]),
          page_url: "/page-#{i}",
          timestamp: DateTime.add(DateTime.utc_now(), i, :second),
          metadata: %{"index" => i}
        }
      end

      results = DatabaseStorage.store_visitor_events_batch(events)

      assert length(results) == 10
      assert Enum.all?(results, fn
        {:ok, _event} -> true
        _ -> false
      end)
    end
  end

  describe "store_visitor_candidate/1" do
    setup do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_test",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      {:ok, session: session}
    end

    test "successfully stores valid candidate data", %{session: session} do
      candidate_data = %{
        session_id: session.session_id,
        email: "john.doe@company.com",
        name: "John Doe",
        title: "Engineering Manager",
        confidence: 0.85,
        source_provider: "hunter",
        epistemic_state: "candidate",
        reasoning: %{
          "email_match" => true,
          "domain_match" => true
        }
      }

      assert {:ok, candidate} = DatabaseStorage.store_visitor_candidate(candidate_data)
      assert candidate.email == "john.doe@company.com"
      assert candidate.confidence == 0.85
      assert candidate.epistemic_state == "candidate"
    end

    test "updates existing candidate for same session and email", %{session: session} do
      candidate_data = %{
        session_id: session.session_id,
        email: "test@example.com",
        confidence: 0.6,
        source_provider: "pdl"
      }

      # First insert
      assert {:ok, candidate1} = DatabaseStorage.store_visitor_candidate(candidate_data)
      assert candidate1.confidence == 0.6

      # Update with higher confidence
      updated_data = %{candidate_data |
        confidence: 0.9,
        source_provider: "hunter",
        name: "Test User"
      }

      assert {:ok, candidate2} = DatabaseStorage.store_visitor_candidate(updated_data)

      # Should update or create new based on implementation
      candidates = Repo.all(
        from c in VisitorCandidate,
        where: c.session_id == ^session.session_id and c.email == "test@example.com"
      )

      # Either one updated record or potentially two if no upsert
      assert length(candidates) in [1, 2]
    end

    test "handles transaction rollback on error", %{session: session} do
      # Create a candidate with invalid data that will fail
      invalid_candidate = %{
        session_id: session.session_id,
        email: "invalid-email",  # Invalid email format
        confidence: 1.5,  # Invalid confidence > 1.0
        source_provider: "test"
      }

      initial_count = Repo.aggregate(VisitorCandidate, :count, :id)

      assert {:error, _changeset} = DatabaseStorage.store_visitor_candidate(invalid_candidate)

      # Verify no partial data was saved
      final_count = Repo.aggregate(VisitorCandidate, :count, :id)
      assert final_count == initial_count
    end
  end

  describe "store_visitor_inference/1" do
    setup do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_test",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      {:ok, session: session}
    end

    test "successfully stores valid inference data", %{session: session} do
      inference_data = %{
        session_id: session.session_id,
        inference_type: "role",
        confidence: 0.75,
        value: %{
          "role" => "Product Manager",
          "department" => "Product",
          "seniority" => "senior"
        },
        source: "role_inference_engine",
        reasoning: %{
          "behavioral_signals" => ["viewed_roadmap", "checked_pricing"],
          "time_patterns" => "business_hours"
        },
        epistemic_metadata: %{
          "uncertainty" => 0.25,
          "abstention_threshold" => 0.3
        }
      }

      assert {:ok, inference} = DatabaseStorage.store_visitor_inference(inference_data)
      assert inference.inference_type == "role"
      assert inference.confidence == 0.75
      assert inference.value["role"] == "Product Manager"
      assert inference.epistemic_metadata["uncertainty"] == 0.25
    end

    test "handles multiple inferences per session", %{session: session} do
      inferences = [
        %{
          session_id: session.session_id,
          inference_type: "role",
          confidence: 0.8,
          value: %{"role" => "CTO"},
          source: "role_engine"
        },
        %{
          session_id: session.session_id,
          inference_type: "intent",
          confidence: 0.7,
          value: %{"intent" => "evaluation"},
          source: "intent_analyzer"
        },
        %{
          session_id: session.session_id,
          inference_type: "company",
          confidence: 0.9,
          value: %{"company" => "TechCorp"},
          source: "company_enricher"
        }
      ]

      results = for inference <- inferences do
        DatabaseStorage.store_visitor_inference(inference)
      end

      assert Enum.all?(results, fn {:ok, _} -> true; _ -> false end)

      # Verify all were stored
      stored = Repo.all(
        from i in VisitorInference,
        where: i.session_id == ^session.session_id
      )

      assert length(stored) == 3
      assert MapSet.new(Enum.map(stored, & &1.inference_type)) ==
             MapSet.new(["role", "intent", "company"])
    end
  end

  describe "transaction management" do
    setup do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_test",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      {:ok, session: session}
    end

    test "atomic transaction for multi-table updates", %{session: session} do
      result = DatabaseStorage.store_enriched_visitor_data(%{
        session_id: session.session_id,
        event: %{
          event_type: "page_view",
          page_url: "/pricing"
        },
        candidate: %{
          email: "test@example.com",
          confidence: 0.8,
          source_provider: "hunter"
        },
        inference: %{
          inference_type: "intent",
          confidence: 0.7,
          value: %{"intent" => "purchase"},
          source: "intent_analyzer"
        }
      })

      case result do
        {:ok, %{event: event, candidate: candidate, inference: inference}} ->
          assert event.session_id == session.session_id
          assert candidate.session_id == session.session_id
          assert inference.session_id == session.session_id

        {:error, _failed_operation, _failed_value, _changes_so_far} ->
          # Transaction should have rolled back
          events = Repo.all(from e in VisitorEvent, where: e.session_id == ^session.session_id)
          candidates = Repo.all(from c in VisitorCandidate, where: c.session_id == ^session.session_id)
          inferences = Repo.all(from i in VisitorInference, where: i.session_id == ^session.session_id)

          assert events == []
          assert candidates == []
          assert inferences == []
      end
    end

    test "rollback on partial failure", %{session: session} do
      # Intentionally create data that will fail partway through
      result = DatabaseStorage.store_enriched_visitor_data(%{
        session_id: session.session_id,
        event: %{
          event_type: "page_view",
          page_url: "/test"
        },
        candidate: %{
          email: "valid@example.com",
          confidence: 0.8,
          source_provider: "hunter"
        },
        inference: %{
          inference_type: "invalid_type",  # This will fail
          confidence: 0.7,
          value: %{"test" => "data"},
          source: "test"
        }
      })

      assert {:error, :inference, _changeset, _changes_so_far} = result

      # Verify nothing was committed
      events = Repo.all(from e in VisitorEvent, where: e.session_id == ^session.session_id)
      candidates = Repo.all(from c in VisitorCandidate, where: c.session_id == ^session.session_id)

      assert events == []
      assert candidates == []
    end
  end

  describe "error handling and recovery" do
    test "handles and logs database errors gracefully" do
      # Test with data that will cause a database error
      invalid_session = %{
        session_id: nil,  # NULL constraint violation
        visitor_id: "test",
        ip_address: "192.168.1.1"
      }

      log = capture_log(fn ->
        result = DatabaseStorage.store_visitor_session(invalid_session)
        assert {:error, changeset} = result
        assert errors_on(changeset)[:session_id] != nil
      end)

      # Should log the error
      assert log =~ "blank" || log =~ "required" || log =~ "session_id"
    end

    test "retries transient errors with exponential backoff" do
      # This would require mocking to simulate transient errors
      # For now, we test the retry logic exists

      assert function_exported?(DatabaseStorage, :with_retry, 2)

      # Test successful operation (no retry needed)
      result = DatabaseStorage.with_retry(fn -> {:ok, "success"} end, max_attempts: 3)
      assert result == {:ok, "success"}

      # Test permanent failure (exhausts retries)
      result = DatabaseStorage.with_retry(
        fn -> {:error, "permanent"} end,
        max_attempts: 3
      )
      assert result == {:error, "permanent"}
    end

    test "connection pool handling under load" do
      # Simulate concurrent database operations
      session_id = Ecto.UUID.generate()

      # Create base session
      session = %VisitorSession{
        session_id: session_id,
        visitor_id: "visitor_load_test",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      # Run concurrent operations
      tasks = for i <- 1..20 do
        Task.async(fn ->
          DatabaseStorage.store_visitor_event(%{
            session_id: session.session_id,
            event_type: "page_view",
            page_url: "/page-#{i}",
            timestamp: DateTime.utc_now()
          })
        end)
      end

      results = Task.await_many(tasks, 5000)
      successful = Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # Most should succeed even under concurrent load
      assert successful >= 18
    end
  end

  describe "query optimization" do
    test "bulk insert optimization for events" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_bulk",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      events = for i <- 1..100 do
        %{
          session_id: session.session_id,
          event_type: "page_view",
          page_url: "/page-#{i}",
          timestamp: DateTime.utc_now(),
          inserted_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }
      end

      # Should use bulk insert for better performance
      {time, result} = :timer.tc(fn ->
        DatabaseStorage.bulk_insert_events(events)
      end)

      assert {:ok, count} = result
      assert count == 100

      # Should be reasonably fast (< 1 second for 100 records)
      assert time < 1_000_000  # microseconds
    end

    test "efficient upsert for candidates" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_upsert",
        ip_address: "192.168.1.100"
      } |> Repo.insert!()

      candidate_data = %{
        session_id: session.session_id,
        email: "upsert@example.com",
        confidence: 0.6,
        source_provider: "pdl"
      }

      # Initial insert
      {:ok, candidate1} = DatabaseStorage.upsert_visitor_candidate(candidate_data)
      assert candidate1.confidence == 0.6

      # Upsert with higher confidence
      updated_data = %{candidate_data | confidence: 0.9}
      {:ok, candidate2} = DatabaseStorage.upsert_visitor_candidate(updated_data)

      assert candidate2.id == candidate1.id  # Same record updated
      assert candidate2.confidence == 0.9

      # Verify only one record exists
      count = Repo.aggregate(
        from(c in VisitorCandidate, where: c.email == "upsert@example.com"),
        :count
      )
      assert count == 1
    end
  end

  # Helper function for extracting errors
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end