# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Session factory for tests — synthetic session data.
defmodule PrismaticIntelligenceFusion.SessionFactory do
  @moduledoc """
  Factory for creating test sessions and related data structures.

  Provides convenient functions for generating test data for Intelligence
  Fusion sessions, entities, and workflow states.
  """

  @doc """
  Create a company entity for testing.

  ## Options
  * `:identifier` - Company name (default: random)
  * `:attributes` - Additional attributes map

  ## Examples

      entity = build_company_entity()
      entity = build_company_entity(identifier: "Navigara s.r.o.")
  """
  def build_company_entity(opts \\ []) do
    identifier = Keyword.get(opts, :identifier, "Test Company #{:rand.uniform(1000)}")
    attributes = Keyword.get(opts, :attributes, %{})

    %{
      type: :company,
      identifier: identifier,
      attributes: attributes
    }
  end

  @doc """
  Create a person entity for testing.

  ## Options
  * `:identifier` - Person name (default: random)
  * `:attributes` - Additional attributes map

  ## Examples

      entity = build_person_entity()
      entity = build_person_entity(identifier: "John Smith")
  """
  def build_person_entity(opts \\ []) do
    identifier = Keyword.get(opts, :identifier, "Test Person #{:rand.uniform(1000)}")
    attributes = Keyword.get(opts, :attributes, %{})

    %{
      type: :person,
      identifier: identifier,
      attributes: attributes
    }
  end

  @doc """
  Create a domain entity for testing.

  ## Options
  * `:identifier` - Domain name (default: random)
  * `:attributes` - Additional attributes map

  ## Examples

      entity = build_domain_entity()
      entity = build_domain_entity(identifier: "example.com")
  """
  def build_domain_entity(opts \\ []) do
    identifier = Keyword.get(opts, :identifier, "test-domain-#{:rand.uniform(1000)}.com")
    attributes = Keyword.get(opts, :attributes, %{})

    %{
      type: :domain,
      identifier: identifier,
      attributes: attributes
    }
  end

  @doc """
  Create a complete session state for testing.

  ## Options
  * `:session_id` - Session UUID (default: random)
  * `:entity` - Entity being investigated (default: company)
  * `:status` - Session status (default: :initializing)
  * `:osint_results` - OSINT results map (default: empty)
  * `:dd_entity_id` - DD entity UUID (default: nil)
  * `:academy_cases` - Academy case IDs list (default: empty)
  * `:evidence_chain` - Evidence events list (default: empty)

  ## Examples

      state = build_session_state()
      state = build_session_state(status: :osint_running, entity: build_person_entity())
  """
  def build_session_state(opts \\ []) do
    session_id = Keyword.get(opts, :session_id, Ecto.UUID.generate())
    entity = Keyword.get(opts, :entity, build_company_entity())
    status = Keyword.get(opts, :status, :initializing)
    osint_results = Keyword.get(opts, :osint_results, %{})
    dd_entity_id = Keyword.get(opts, :dd_entity_id)
    academy_cases = Keyword.get(opts, :academy_cases, [])
    evidence_chain = Keyword.get(opts, :evidence_chain, [])
    now = DateTime.utc_now()

    %{
      session_id: session_id,
      entity: entity,
      status: status,
      osint_results: osint_results,
      dd_entity_id: dd_entity_id,
      academy_cases: academy_cases,
      evidence_chain: evidence_chain,
      started_at: now,
      updated_at: now,
      metadata: %{}
    }
  end

  @doc """
  Create OSINT results map for testing.

  ## Options
  * `:tools` - List of tool names (default: common tools)
  * `:results_per_tool` - Number of results per tool (default: 3)

  ## Examples

      results = build_osint_results()
      results = build_osint_results(tools: ["czech-ares", "shodan"])
  """
  def build_osint_results(opts \\ []) do
    tools = Keyword.get(opts, :tools, ["czech-ares", "czech-commercial-register", "domain-analyzer"])
    results_per_tool = Keyword.get(opts, :results_per_tool, 3)

    for tool <- tools, into: %{} do
      run_id = Ecto.UUID.generate()
      results = for i <- 1..results_per_tool do
        %{
          id: "result-#{i}",
          data: %{
            "field_#{i}" => "value_#{i}",
            "score" => :rand.uniform(100) / 100.0
          },
          source: tool,
          timestamp: DateTime.utc_now()
        }
      end

      {run_id, %{
        tool: tool,
        status: :completed,
        results: results,
        metadata: %{
          execution_time_ms: :rand.uniform(5000),
          results_count: length(results)
        }
      }}
    end
  end

  @doc """
  Create evidence chain events for testing.

  ## Options
  * `:count` - Number of events (default: 5)
  * `:phases` - Phases to include (default: all phases)

  ## Examples

      evidence = build_evidence_chain()
      evidence = build_evidence_chain(count: 10, phases: [:initializing, :osint_running])
  """
  def build_evidence_chain(opts \\ []) do
    count = Keyword.get(opts, :count, 5)
    phases = Keyword.get(opts, :phases, [:initializing, :osint_running, :dd_processing, :academy_generating, :complete])

    base_time = DateTime.utc_now() |> DateTime.add(-count * 60, :second)

    for i <- 1..count do
      phase = Enum.at(phases, rem(i - 1, length(phases)))
      timestamp = DateTime.add(base_time, i * 60, :second)

      %{
        timestamp: timestamp,
        phase: phase,
        action: get_action_for_phase(phase),
        data: get_data_for_phase(phase, i)
      }
    end
  end

  @doc """
  Create Academy case IDs for testing.

  ## Options
  * `:count` - Number of cases (default: 2)

  ## Examples

      cases = build_academy_cases()
      cases = build_academy_cases(count: 5)
  """
  def build_academy_cases(opts \\ []) do
    count = Keyword.get(opts, :count, 2)

    for i <- 1..count do
      "academy-case-#{Ecto.UUID.generate()}-#{i}"
    end
  end

  @doc """
  Create a DD entity ID for testing.

  ## Examples

      entity_id = build_dd_entity_id()
  """
  def build_dd_entity_id do
    Ecto.UUID.generate()
  end

  # Private helper functions

  defp get_action_for_phase(:initializing), do: :session_started
  defp get_action_for_phase(:osint_running), do: :osint_tool_executed
  defp get_action_for_phase(:dd_processing), do: :dd_entity_created
  defp get_action_for_phase(:academy_generating), do: :academy_case_generated
  defp get_action_for_phase(:complete), do: :session_completed

  defp get_data_for_phase(:initializing, _i), do: %{message: "Session initialization started"}
  defp get_data_for_phase(:osint_running, i), do: %{tool: "tool-#{i}", run_id: Ecto.UUID.generate()}
  defp get_data_for_phase(:dd_processing, _i), do: %{entity_id: Ecto.UUID.generate()}
  defp get_data_for_phase(:academy_generating, i), do: %{case_id: "case-#{Ecto.UUID.generate()}-#{i}"}
  defp get_data_for_phase(:complete, _i), do: %{message: "Session completed successfully"}
end
