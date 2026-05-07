defmodule Prismatic.UniversalCase.Generators do
  @moduledoc """
  Data generators for property-based and fixture-based testing.
  Provides realistic test data for all Prismatic domains.
  """

  @doc """
  Generate unique identifier for test isolation.
  """
  def unique_id(prefix \\ "test") do
    timestamp = System.unique_integer([:positive, :monotonic])
    "#{prefix}_#{timestamp}"
  end

  @doc """
  Generate random string of given length.
  """
  def random_string(length \\ 16) do
    :crypto.strong_rand_bytes(div(length, 2) + 1)
    |> Base.encode64(padding: false)
    |> binary_part(0, length)
  end

  @doc """
  Generate random email address.
  """
  def random_email do
    "#{random_string(8)}@#{random_string(6)}.test"
  end

  @doc """
  Generate random Czech ICO (company identifier).
  """
  def random_ico do
    # Generate 8-digit ICO with valid checksum
    base = Enum.random(10_000_000..99_999_999)
    Integer.to_string(base)
  end

  @doc """
  Generate random IPv4 address.
  """
  def random_ipv4 do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  @doc """
  Generate random domain name.
  """
  def random_domain do
    "#{random_string(8)}.#{Enum.random(["com", "org", "net", "test"])}"
  end

  @doc """
  Generate mycelial pattern fixture.

  ## Options
  - `:id` - Pattern identifier
  - `:domain` - Source domain
  - `:confidence` - Pattern confidence (0.0-1.0)
  - `:fingerprint` - Pattern fingerprint
  - `:metadata` - Additional metadata
  """
  def mycelial_pattern(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("pattern")),
      domain: Keyword.get(opts, :domain, :osint),
      confidence: Keyword.get(opts, :confidence, :rand.uniform()),
      fingerprint: Keyword.get(opts, :fingerprint, random_string(32)),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagation_targets: Keyword.get(opts, :targets, [])
    }
  end

  @doc """
  Generate agent specification fixture.

  ## Options
  - `:id` - Agent identifier
  - `:type` - Agent type
  - `:capabilities` - List of capabilities
  - `:config` - Configuration map
  """
  def agent_spec(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("agent")),
      type: Keyword.get(opts, :type, "test_agent"),
      capabilities: Keyword.get(opts, :capabilities, ["testing"]),
      config: Keyword.get(opts, :config, %{
        timeout: 30_000,
        max_concurrent_tasks: 5
      }),
      metadata: %{
        description: "Test agent for #{Keyword.get(opts, :type, "testing")}",
        version: "1.0.0"
      }
    }
  end

  @doc """
  Generate OSINT signal fixture.

  ## Options
  - `:source` - Signal source
  - `:type` - Signal type
  - `:data` - Signal payload
  - `:confidence` - Signal confidence
  """
  def osint_signal(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("signal")),
      source: Keyword.get(opts, :source, :osint_engine),
      type: Keyword.get(opts, :type, :intelligence),
      data: Keyword.get(opts, :data, %{
        target: random_domain(),
        evidence: ["whois_data", "dns_records"]
      }),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      confidence: Keyword.get(opts, :confidence, 0.85)
    }
  end

  @doc """
  Generate investigation case fixture.
  """
  def investigation_case(opts \\ []) do
    identifier_type = Keyword.get(opts, :identifier_type, :email)

    identifier = case identifier_type do
      :email -> random_email()
      :domain -> random_domain()
      :ico -> random_ico()
      :ip -> random_ipv4()
      _ -> random_string()
    end

    %{
      id: Keyword.get(opts, :id, unique_id("case")),
      identifier: identifier,
      identifier_type: identifier_type,
      status: Keyword.get(opts, :status, :pending),
      priority: Keyword.get(opts, :priority, :normal),
      metadata: Keyword.get(opts, :metadata, %{}),
      tags: Keyword.get(opts, :tags, []),
      assigned_to: Keyword.get(opts, :assigned_to, "test_investigator")
    }
  end

  @doc """
  Generate epistemic run fixture.
  """
  def epistemic_run(case_id, opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("run")),
      case_id: case_id,
      status: Keyword.get(opts, :status, :pending),
      progress: Keyword.get(opts, :progress, %{
        completion_pct: 0,
        current_phase: :initialization,
        agents_active: [],
        artifacts_collected: 0
      }),
      mcp_context: Keyword.get(opts, :mcp_context, %{
        blackboard_key: "epistemic_run_#{unique_id()}",
        society_id: unique_id("society")
      }),
      agents_used: Keyword.get(opts, :agents_used, []),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate IR result fixture.
  """
  def ir_result(run_id, opts \\ []) do
    result_type = Keyword.get(opts, :result_type, :osint_data)

    data = case result_type do
      :osint_data -> %{
        sources: ["whois", "dns", "social_media"],
        data_points: Enum.random(10..50),
        collection_method: "automated"
      }
      :analysis -> %{
        risk_level: Enum.random([:low, :medium, :high]),
        confidence: :rand.uniform(),
        reasoning: "Statistical analysis of collected data"
      }
      :evidence -> %{
        evidence_type: Enum.random(["digital_footprint", "public_records"]),
        reliability: Enum.random([:high, :medium, :low])
      }
      _ -> %{}
    end

    field_name = case result_type do
      :osint_data -> :osint_data
      :analysis -> :analysis
      :evidence -> :evidence
      _ -> :metadata
    end

    base_map = %{
      id: Keyword.get(opts, :id, unique_id("result")),
      run_id: run_id,
      agent_id: Keyword.get(opts, :agent_id, "test_agent"),
      result_type: result_type,
      confidence_score: Keyword.get(opts, :confidence_score, :rand.uniform()),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Map.put(base_map, field_name, data)
  end

  @doc """
  Generate blackboard frame fixture.
  """
  def blackboard_frame(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("frame")),
      key: Keyword.get(opts, :key, unique_id("key")),
      data: Keyword.get(opts, :data, %{test: true}),
      metadata: Keyword.get(opts, :metadata, %{
        source: :test,
        created_by: "test_agent"
      }),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate task fixture for agent testing.
  """
  def agent_task(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, unique_id("task")),
      type: Keyword.get(opts, :type, "test_task"),
      priority: Keyword.get(opts, :priority, :normal),
      data: Keyword.get(opts, :data, %{}),
      requirements: Keyword.get(opts, :requirements, ["testing"]),
      timeout: Keyword.get(opts, :timeout, 30_000),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate list of entities with given generator.
  """
  def list_of(generator, count_range \\ 1..5) do
    count = Enum.random(count_range)
    Enum.map(1..count, fn _ -> generator.() end)
  end

  @doc """
  Generate one of the provided options.
  """
  def one_of(options) when is_list(options) do
    Enum.random(options)
  end
end
