# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Test data factory — synthetic data for storage adapter tests.
defmodule PrismaticStorageDuckdb.Test.StorageFactory do
  @moduledoc """
  Test data factory for storage adapters.

  Provides functions to generate test data suitable for various storage
  adapters including analytics data, AIAD entities, and generic test data.
  """

  @doc """
  Build test data items based on the specified type.

  ## Types

  - `:analytics_data` - Analytics and metrics data for DuckDB
  - `:agent` - AIAD agent specifications
  - `:command` - AIAD command definitions
  - `:workflow` - AIAD workflow definitions
  - `:documentation` - Documentation entries
  - `:session_context` - Session context data
  - `:generic` - Generic key-value data

  ## Examples

      iex> StorageFactory.build(:analytics_data)
      %{key: "analytics_001", value: %{event_id: "...", ...}}

      iex> StorageFactory.build(:agent)
      %{key: "agent:test-agent", value: %{name: "...", ...}}
  """
  @spec build(atom()) :: %{key: String.t(), value: term()}
  def build(type) when type in [:analytics_data, :agent, :command, :workflow, :documentation, :session_context, :generic] do
    case type do
      :analytics_data -> build_analytics_data()
      :agent -> build_agent()
      :command -> build_command()
      :workflow -> build_workflow()
      :documentation -> build_documentation()
      :session_context -> build_session_context()
      :generic -> build_generic()
    end
  end

  @doc """
  Generate a batch of test data items.

  ## Options

  - `:count` - Number of items to generate (default: 10)
  - `:type` - Type of data to generate (default: :generic)

  ## Returns

  List of `{key, value}` tuples
  """
  @spec batch_data(keyword()) :: [{String.t(), term()}]
  def batch_data(opts \\ []) do
    count = Keyword.get(opts, :count, 10)
    type = Keyword.get(opts, :type, :generic)

    for i <- 1..count do
      item = build(type)
      key = "#{item.key}_#{i}"
      {key, item.value}
    end
  end

  # Private factory functions

  defp build_analytics_data do
    base_timestamp = DateTime.utc_now()

    %{
      key: "analytics_#{:rand.uniform(100000)}",
      value: %{
        event_id: "event_#{:rand.uniform(100000)}",
        timestamp: DateTime.add(base_timestamp, -:rand.uniform(86_400), :second),
        metrics: %{
          page_views: Enum.random(100..10_000),
          unique_visitors: Enum.random(50..5000),
          bounce_rate: :rand.uniform() * 0.8,  # 0-80%
          conversion_rate: :rand.uniform() * 0.1,  # 0-10%
          avg_session_duration: :rand.uniform(600) + 30,  # 30-630 seconds
          revenue: :rand.uniform(1000) + 0.0,

          # Geographic distribution
          geographic: %{
            top_countries: ["US", "CA", "UK", "DE", "FR"],
            distribution: %{
              "US" => :rand.uniform() * 0.5,
              "CA" => :rand.uniform() * 0.2,
              "UK" => :rand.uniform() * 0.15,
              "DE" => :rand.uniform() * 0.1,
              "FR" => :rand.uniform() * 0.05
            }
          },

          # Device breakdown
          devices: %{
            desktop: :rand.uniform() * 0.6,
            mobile: :rand.uniform() * 0.35,
            tablet: :rand.uniform() * 0.05
          },

          # Time-series data
          hourly_data: generate_hourly_data()
        },
        dimensions: %{
          source: Enum.random(["organic", "paid", "social", "email", "direct"]),
          medium: Enum.random(["search", "display", "social", "email", "referral"]),
          campaign: Enum.random(["summer_2024", "q4_promo", "brand_awareness", "product_launch"]),
          country: Enum.random(["US", "CA", "UK", "DE", "FR", "AU", "JP"]),
          device_category: Enum.random(["desktop", "mobile", "tablet"])
        }
      }
    }
  end

  defp build_agent do
    agent_name = "test-agent-#{:rand.uniform(1000)}"

    %{
      key: "agent:#{agent_name}",
      value: %{
        "agent-spec" => %{
          name: agent_name,
          version: "1.0.0",
          description: "Test agent for storage adapter testing",
          domain: Enum.random(["storage", "intelligence", "quality", "security", "performance"]),
          hierarchy_level: Enum.random(1..5),
          capabilities: [
            Enum.random(["data_storage", "analytics", "search", "indexing"]),
            Enum.random(["query_optimization", "caching", "replication", "backup"])
          ],
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            test_data: true,
            complexity: Enum.random(["simple", "moderate", "complex"])
          }
        }
      }
    }
  end

  defp build_command do
    command_name = "test-command-#{:rand.uniform(1000)}"

    %{
      key: "command:#{command_name}",
      value: %{
        "command-spec" => %{
          name: command_name,
          description: "Test command for storage adapter testing",
          syntax: "/#{command_name} <param>",
          parameters: [
            %{name: "param", type: "string", required: true, description: "Test parameter"}
          ],
          agent_id: "test-agent-#{:rand.uniform(100)}",
          examples: [
            "/#{command_name} example_value"
          ],
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            test_data: true,
            category: Enum.random(["utility", "analytics", "search", "admin"])
          }
        }
      }
    }
  end

  defp build_workflow do
    workflow_id = "workflow_#{:rand.uniform(100000)}"

    %{
      key: "workflow:#{workflow_id}",
      value: %{
        workflow: %{
          id: workflow_id,
          name: "Test Workflow #{:rand.uniform(1000)}",
          description: "Test workflow for storage adapter testing",
          steps: [
            %{step: 1, action: "initialize", agent: "test-agent-1"},
            %{step: 2, action: "process", agent: "test-agent-2"},
            %{step: 3, action: "finalize", agent: "test-agent-3"}
          ],
          agent_ids: ["test-agent-1", "test-agent-2", "test-agent-3"],
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            test_data: true,
            complexity: Enum.random(["simple", "moderate", "complex"]),
            estimated_duration: "#{:rand.uniform(120)} minutes"
          }
        }
      }
    }
  end

  defp build_documentation do
    doc_id = "doc_#{:rand.uniform(100000)}"

    %{
      key: "doc:#{doc_id}",
      value: %{
        documentation: %{
          id: doc_id,
          title: "Test Documentation #{:rand.uniform(1000)}",
          content: """
          # Test Documentation

          This is test documentation for storage adapter testing.

          ## Overview

          This document contains sample content for testing purposes.

          ## Features

          - Feature A: #{Enum.random(["Enabled", "Disabled"])}
          - Feature B: #{Enum.random(["Active", "Inactive"])}
          - Feature C: #{Enum.random(["Available", "Unavailable"])}

          ## Code Example

          ```elixir
          def test_function do
            :ok
          end
          ```

          ## References

          - [Reference 1](https://example.com/ref1)
          - [Reference 2](https://example.com/ref2)
          """,
          type: "markdown",
          category: Enum.random(["tutorial", "reference", "guide", "api"]),
          tags: [
            Enum.random(["storage", "testing", "example", "demo"]),
            Enum.random(["documentation", "guide", "reference", "tutorial"])
          ],
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            test_data: true,
            word_count: 150 + :rand.uniform(500),
            reading_time: "#{1 + :rand.uniform(5)} minutes"
          }
        }
      }
    }
  end

  defp build_session_context do
    session_id = "session_#{:rand.uniform(100000)}"
    session_date = Date.add(Date.utc_today(), -:rand.uniform(30))

    %{
      key: "session:#{session_id}",
      value: %{
        session_context: %{
          id: session_id,
          session_date: session_date,
          agent_name: "test-agent-#{:rand.uniform(100)}",
          context: %{
            objective: "Test session for storage adapter",
            actions_taken: [
              "Initialized test environment",
              "Generated test data",
              "Executed test scenarios"
            ],
            deliverables: [
              "Test results",
              "Performance metrics",
              "Validation report"
            ],
            decisions: [
              "Use in-memory database for tests",
              "Generate synthetic data",
              "Focus on core functionality"
            ],
            next_steps: [
              "Run integration tests",
              "Validate performance",
              "Document results"
            ],
            file_modifications: [
              "test/support/real_backends.ex",
              "test/support/storage_factory.ex"
            ]
          },
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            test_data: true,
            duration: "#{30 + :rand.uniform(120)} minutes",
            complexity: Enum.random(["low", "medium", "high"])
          }
        }
      }
    }
  end

  defp build_generic do
    key_id = :rand.uniform(100_000)

    %{
      key: "generic_#{key_id}",
      value: %{
        id: key_id,
        type: "generic_test_data",
        name: "Test Item #{key_id}",
        description: "Generic test data for storage adapter testing",
        properties: %{
          string_prop: "test_string_#{:rand.uniform(1000)}",
          integer_prop: :rand.uniform(10_000),
          float_prop: :rand.uniform() * 1000,
          boolean_prop: Enum.random([true, false]),
          list_prop: [
            "item_#{:rand.uniform(100)}",
            "item_#{:rand.uniform(100)}",
            "item_#{:rand.uniform(100)}"
          ],
          nested_map: %{
            nested_string: "nested_value_#{:rand.uniform(100)}",
            nested_integer: :rand.uniform(1000),
            deeply_nested: %{
              deep_prop: "deep_value_#{:rand.uniform(50)}"
            }
          }
        },
        metadata: %{
          created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          test_data: true,
          category: Enum.random(["test", "demo", "example", "sample"]),
          tags: [
            Enum.random(["generic", "test", "data", "sample"]),
            Enum.random(["storage", "adapter", "testing", "validation"])
          ]
        }
      }
    }
  end

  # Helper function to generate hourly data for analytics
  defp generate_hourly_data do
    for hour <- 0..23 do
      base_traffic = 100
      peak_hours = [9, 10, 11, 14, 15, 16, 19, 20, 21]

      traffic_multiplier = if hour in peak_hours, do: 2.0 + :rand.uniform(), else: 1.0

      %{
        hour: hour,
        visits: trunc(base_traffic * traffic_multiplier * (0.5 + :rand.uniform())),
        page_views: trunc(base_traffic * traffic_multiplier * (2 + :rand.uniform() * 3)),
        bounce_rate: 0.3 + (:rand.uniform() * 0.4),  # 30-70%
        avg_duration: 120 + (:rand.uniform() * 300)  # 2-7 minutes
      }
    end
  end
end
