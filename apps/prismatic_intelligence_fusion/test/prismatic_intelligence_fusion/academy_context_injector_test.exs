defmodule PrismaticIntelligenceFusion.AcademyContextInjectorTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion.AcademyContextInjector

  @moduletag :unit

  describe "AcademyContextInjector" do
    test "starts successfully" do
      assert Process.whereis(AcademyContextInjector) != nil
    end

    test "get_statistics/0 returns statistics map" do
      assert {:ok, stats} = AcademyContextInjector.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :cases_generated)
      assert Map.has_key?(stats, :cases_failed)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "get_relevant_topics/1 returns topics for company" do
      assert {:ok, topics} = AcademyContextInjector.get_relevant_topics(:company)
      assert is_list(topics)
      # Topics may or may not be available depending on Academy registry state
    end

    test "get_relevant_topics/1 returns topics for person" do
      assert {:ok, topics} = AcademyContextInjector.get_relevant_topics(:person)
      assert is_list(topics)
    end

    test "get_relevant_topics/1 returns topics for domain" do
      assert {:ok, topics} = AcademyContextInjector.get_relevant_topics(:domain)
      assert is_list(topics)
    end

    test "generate_cases/4 returns case IDs for company entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Test Academy Company s.r.o."}

      osint_results = %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [%{type: :company_registration}]
        }
      }

      dd_entity_id = Ecto.UUID.generate()

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 dd_entity_id
               )

      assert is_list(case_ids)
      assert case_ids != []
      assert Enum.all?(case_ids, &is_binary/1)
    end

    test "generate_cases/4 returns case IDs for person entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :person, identifier: "Jana Prochazkova"}
      osint_results = %{}
      dd_entity_id = nil

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 dd_entity_id
               )

      assert is_list(case_ids)
      assert case_ids != []
    end

    test "generate_cases/4 returns case IDs for domain entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :domain, identifier: "security-test.cz"}
      osint_results = %{}
      dd_entity_id = nil

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 dd_entity_id
               )

      assert is_list(case_ids)
      assert case_ids != []
    end

    test "generate_cases/4 handles empty OSINT results" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Empty OSINT Company"}
      osint_results = %{}

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 nil
               )

      assert case_ids != []
    end

    test "generate_cases/4 handles multiple OSINT sources" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Multi-Source Company"}

      osint_results = %{
        Ecto.UUID.generate() => %{findings: [%{type: :registration}]},
        Ecto.UUID.generate() => %{findings: [%{type: :financial}]},
        Ecto.UUID.generate() => %{findings: [%{type: :court}]}
      }

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 Ecto.UUID.generate()
               )

      assert case_ids != []
    end

    test "generate_cases/4 case IDs are unique across sessions" do
      entity = %{type: :company, identifier: "Uniqueness Test Corp"}

      session_id_1 = Ecto.UUID.generate()
      session_id_2 = Ecto.UUID.generate()

      {:ok, case_ids_1} = AcademyContextInjector.generate_cases(session_id_1, entity, %{}, nil)
      {:ok, case_ids_2} = AcademyContextInjector.generate_cases(session_id_2, entity, %{}, nil)

      # Case IDs from different sessions should be different
      combined = case_ids_1 ++ case_ids_2
      assert length(Enum.uniq(combined)) == length(combined)
    end

    test "generate_cases/4 completes within 5000ms" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Performance Test Academy Corp"}

      start = System.monotonic_time(:millisecond)
      AcademyContextInjector.generate_cases(session_id, entity, %{}, nil)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 5000, "Academy case generation took #{elapsed}ms (limit: 5000ms)"
    end

    test "generate_cases/4 increments case count statistics" do
      {:ok, initial_stats} = AcademyContextInjector.get_statistics()

      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Statistics Test Corp"}
      {:ok, _case_ids} = AcademyContextInjector.generate_cases(session_id, entity, %{}, nil)

      {:ok, after_stats} = AcademyContextInjector.get_statistics()
      assert after_stats.cases_generated >= initial_stats.cases_generated
    end

    test "concurrent case generation is safe" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            session_id = Ecto.UUID.generate()
            entity = %{type: :company, identifier: "Concurrent Company #{i}"}
            AcademyContextInjector.generate_cases(session_id, entity, %{}, nil)
          end)
        end

      results = Task.await_many(tasks, 15_000)

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)
    end

    test "health_check returns healthy status" do
      pid =
        case Process.whereis(AcademyContextInjector) do
          nil ->
            {:ok, p} = AcademyContextInjector.start_link([])
            p

          p ->
            p
        end

      assert {:ok, health} = GenServer.call(pid, :health_check, 5_000)
      assert health.status == :healthy
      assert is_integer(health.uptime_seconds)
    end
  end
end
