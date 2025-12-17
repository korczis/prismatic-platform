defmodule PrismaticVisitorIntelligence.TestHelpers do
  @moduledoc """
  Common test helper functions and utilities for Visitor Intelligence tests.
  Provides factory functions, mock data generators, and assertion helpers.
  """

  import ExUnit.Assertions, only: [assert: 2]

  # Factory functions

  @doc """
  Creates a valid visitor session with optional overrides.
  """
  def visitor_session_factory(attrs \\ %{}) do
    defaults = %{
      session_id: Ecto.UUID.generate(),
      visitor_id: "visitor_#{:rand.uniform(10000)}",
      ip_address: random_ip(),
      user_agent: random_user_agent(),
      referrer: random_referrer(),
      landing_page: random_page(),
      started_at: DateTime.utc_now(),
      last_activity_at: DateTime.utc_now(),
      metadata: %{
        "browser" => random_browser(),
        "os" => random_os(),
        "device" => random_device()
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a valid visitor event with optional overrides.
  """
  def visitor_event_factory(attrs \\ %{}) do
    defaults = %{
      session_id: attrs[:session_id] || Ecto.UUID.generate(),
      event_type: random_event_type(),
      page_url: random_page(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        "duration" => :rand.uniform(300),
        "scroll_depth" => :rand.uniform() * 100,
        "clicks" => :rand.uniform(10)
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a valid visitor candidate with optional overrides.
  """
  def visitor_candidate_factory(attrs \\ %{}) do
    defaults = %{
      session_id: attrs[:session_id] || Ecto.UUID.generate(),
      email: random_email(),
      name: random_name(),
      title: random_title(),
      confidence: :rand.uniform() * 0.5 + 0.5,  # 0.5 - 1.0
      source_provider: random_provider(),
      epistemic_state: "candidate",
      reasoning: %{
        "signal_strength" => Enum.random(["low", "medium", "high"]),
        "correlation" => :rand.uniform()
      },
      metadata: %{
        "enriched_at" => DateTime.utc_now()
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a valid visitor inference with optional overrides.
  """
  def visitor_inference_factory(attrs \\ %{}) do
    defaults = %{
      session_id: attrs[:session_id] || Ecto.UUID.generate(),
      inference_type: random_inference_type(),
      confidence: :rand.uniform() * 0.4 + 0.6,  # 0.6 - 1.0
      value: inference_value_for_type(attrs[:inference_type] || random_inference_type()),
      source: "test_engine",
      version: "1.0.0",
      reasoning: %{
        "signals" => ["test_signal_1", "test_signal_2"],
        "correlation" => :rand.uniform()
      },
      epistemic_metadata: %{
        "uncertainty" => :rand.uniform() * 0.3,
        "abstention_threshold" => 0.3
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a batch of visitor events for a session.
  """
  def create_event_sequence(session_id, count \\ 10) do
    base_time = DateTime.utc_now()

    for i <- 0..(count - 1) do
      %{
        session_id: session_id,
        event_type: sequence_event_type(i, count),
        page_url: sequence_page_url(i, count),
        timestamp: DateTime.add(base_time, i * 60, :second),
        metadata: %{
          "sequence_index" => i,
          "duration" => 30 + :rand.uniform(120)
        }
      }
    end
  end

  @doc """
  Creates a realistic visitor journey.
  """
  def create_visitor_journey(opts \\ []) do
    session_id = Keyword.get(opts, :session_id, Ecto.UUID.generate())
    visitor_type = Keyword.get(opts, :type, :evaluator)

    session = visitor_session_factory(%{
      session_id: session_id,
      referrer: journey_referrer(visitor_type),
      landing_page: journey_landing_page(visitor_type)
    })

    events = journey_events(visitor_type, session_id)

    candidate = if visitor_type in [:qualified_lead, :customer] do
      visitor_candidate_factory(%{
        session_id: session_id,
        confidence: journey_confidence(visitor_type)
      })
    else
      nil
    end

    inference = visitor_inference_factory(%{
      session_id: session_id,
      inference_type: "role",
      value: %{"role" => journey_role(visitor_type)},
      confidence: journey_confidence(visitor_type)
    })

    %{
      session: session,
      events: events,
      candidate: candidate,
      inference: inference
    }
  end

  # Random data generators

  defp random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp random_user_agent do
    agents = [
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) Chrome/96.0.4664.110",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Firefox/95.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) Safari/605.1.15",
      "Mozilla/5.0 (X11; Linux x86_64) Chrome/96.0.4664.45"
    ]
    Enum.random(agents)
  end

  defp random_referrer do
    referrers = [
      "https://google.com",
      "https://linkedin.com",
      "https://twitter.com",
      "https://github.com",
      "direct",
      nil
    ]
    Enum.random(referrers)
  end

  defp random_page do
    pages = [
      "/",
      "/products",
      "/features",
      "/pricing",
      "/about",
      "/blog",
      "/docs",
      "/contact"
    ]
    Enum.random(pages)
  end

  defp random_browser do
    Enum.random(["Chrome", "Firefox", "Safari", "Edge"])
  end

  defp random_os do
    Enum.random(["macOS", "Windows", "Linux", "iOS", "Android"])
  end

  defp random_device do
    Enum.random(["desktop", "mobile", "tablet"])
  end

  defp random_event_type do
    Enum.random(["page_view", "click", "scroll", "form_submit", "download"])
  end

  defp random_email do
    first = Enum.random(["john", "jane", "bob", "alice", "mike", "sarah"])
    last = Enum.random(["smith", "doe", "johnson", "williams", "brown"])
    domain = Enum.random(["techcorp", "startup", "enterprise", "company"])
    "#{first}.#{last}@#{domain}.com"
  end

  defp random_name do
    first = Enum.random(["John", "Jane", "Robert", "Alice", "Michael", "Sarah"])
    last = Enum.random(["Smith", "Doe", "Johnson", "Williams", "Brown", "Davis"])
    "#{first} #{last}"
  end

  defp random_title do
    titles = [
      "Software Engineer",
      "Product Manager",
      "VP of Engineering",
      "CTO",
      "Engineering Manager",
      "Data Scientist",
      "DevOps Engineer",
      "Sales Manager",
      "Marketing Director"
    ]
    Enum.random(titles)
  end

  defp random_provider do
    Enum.random(["hunter", "pdl", "lusha", "clearbit"])
  end

  defp random_inference_type do
    Enum.random(["role", "intent", "company", "behavior", "engagement"])
  end

  defp inference_value_for_type("role") do
    %{
      "role" => random_title(),
      "department" => Enum.random(["Engineering", "Product", "Sales", "Marketing"]),
      "seniority" => Enum.random(["junior", "middle", "senior", "executive"])
    }
  end

  defp inference_value_for_type("intent") do
    %{
      "intent" => Enum.random(["research", "evaluation", "purchase", "support"]),
      "urgency" => Enum.random(["low", "medium", "high"])
    }
  end

  defp inference_value_for_type("company") do
    %{
      "company" => "#{Enum.random(["Tech", "Global", "Acme"])} Corp",
      "industry" => Enum.random(["Technology", "Finance", "Healthcare"]),
      "size" => Enum.random(["1-10", "11-50", "51-200", "201-1000", "1000+"])
    }
  end

  defp inference_value_for_type("behavior") do
    %{
      "pattern" => Enum.random(["explorer", "evaluator", "buyer", "researcher"]),
      "engagement_level" => Enum.random(["low", "medium", "high"])
    }
  end

  defp inference_value_for_type("engagement") do
    %{
      "score" => :rand.uniform() * 100,
      "trend" => Enum.random(["increasing", "stable", "decreasing"])
    }
  end

  defp inference_value_for_type(_), do: %{"value" => "test"}

  # Journey helpers

  defp journey_referrer(:direct), do: nil
  defp journey_referrer(:organic), do: "https://google.com"
  defp journey_referrer(:social), do: "https://linkedin.com"
  defp journey_referrer(:evaluator), do: "https://google.com"
  defp journey_referrer(:qualified_lead), do: "https://comparison-site.com"
  defp journey_referrer(_), do: "https://google.com"

  defp journey_landing_page(:evaluator), do: "/products"
  defp journey_landing_page(:qualified_lead), do: "/pricing"
  defp journey_landing_page(:researcher), do: "/blog"
  defp journey_landing_page(_), do: "/"

  defp journey_events(:evaluator, session_id) do
    [
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/products",
        metadata: %{"duration" => 180}
      }),
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/features",
        metadata: %{"duration" => 120}
      }),
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/pricing",
        metadata: %{"duration" => 90}
      }),
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "download",
        page_url: "/whitepapers/roi-guide.pdf"
      })
    ]
  end

  defp journey_events(:researcher, session_id) do
    [
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/blog",
        metadata: %{"duration" => 300}
      }),
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/docs",
        metadata: %{"duration" => 450}
      })
    ]
  end

  defp journey_events(_, session_id) do
    [
      visitor_event_factory(%{
        session_id: session_id,
        event_type: "page_view",
        page_url: "/"
      })
    ]
  end

  defp journey_role(:evaluator), do: "Product Manager"
  defp journey_role(:qualified_lead), do: "VP of Engineering"
  defp journey_role(:researcher), do: "Software Engineer"
  defp journey_role(:customer), do: "CTO"
  defp journey_role(_), do: "Visitor"

  defp journey_confidence(:evaluator), do: 0.75
  defp journey_confidence(:qualified_lead), do: 0.85
  defp journey_confidence(:researcher), do: 0.6
  defp journey_confidence(:customer), do: 0.95
  defp journey_confidence(_), do: 0.3

  defp sequence_event_type(0, _), do: "page_view"  # Always start with page view
  defp sequence_event_type(i, total) when i == total - 1, do: "page_view"  # End with page view
  defp sequence_event_type(_, _), do: random_event_type()

  defp sequence_page_url(0, _), do: "/"  # Start at home
  defp sequence_page_url(i, total) when i < total / 2, do: "/products"
  defp sequence_page_url(_, _), do: random_page()

  # Assertion helpers

  @doc """
  Asserts that a datetime is recent (within the last N seconds).
  """
  def assert_recent_datetime(datetime, tolerance_seconds \\ 5) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime)
    assert diff <= tolerance_seconds, "Expected datetime to be within #{tolerance_seconds} seconds, but was #{diff} seconds ago"
  end

  @doc """
  Asserts that a map contains all expected keys with non-nil values.
  """
  def assert_keys_present(map, keys) do
    for key <- keys do
      assert Map.has_key?(map, key), "Expected key #{inspect(key)} to be present"
      assert map[key] != nil, "Expected key #{inspect(key)} to have non-nil value"
    end
  end

  @doc """
  Asserts that a confidence value is within valid range.
  """
  def assert_valid_confidence(confidence) do
    assert is_float(confidence) or is_integer(confidence),
           "Expected confidence to be a number, got #{inspect(confidence)}"
    assert confidence >= 0.0 and confidence <= 1.0,
           "Expected confidence to be between 0.0 and 1.0, got #{confidence}"
  end

  @doc """
  Waits for an async process to complete with timeout.
  """
  def wait_for_async(fun, timeout \\ 5000, interval \\ 100) do
    deadline = System.monotonic_time(:millisecond) + timeout

    Stream.interval(interval)
    |> Enum.reduce_while(nil, fn _, _ ->
      if System.monotonic_time(:millisecond) > deadline do
        {:halt, {:error, :timeout}}
      else
        case fun.() do
          {:ok, result} -> {:halt, {:ok, result}}
          :pending -> {:cont, nil}
          other -> {:halt, other}
        end
      end
    end)
  end

  @doc """
  Creates mock data for external API responses.
  """
  def mock_hunter_response(email \\ nil) do
    %{
      email: email || random_email(),
      first_name: "John",
      last_name: "Doe",
      position: "Software Engineer",
      confidence_score: 85,
      sources: [
        %{domain: "company.com", uri: "https://company.com/team"}
      ]
    }
  end

  def mock_clearbit_response(domain \\ "company.com") do
    %{
      name: "Company Inc.",
      domain: domain,
      industry: "Technology",
      size: "51-200",
      location: %{
        country: "US",
        state: "CA",
        city: "San Francisco"
      }
    }
  end

  def mock_pdl_response(email \\ nil) do
    %{
      emails: [%{address: email || random_email(), type: "professional"}],
      names: [%{full: random_name()}],
      job_title: random_title(),
      job_company: "Company Inc."
    }
  end

  # Benchmark helpers

  @doc """
  Runs a function multiple times and reports timing statistics.
  """
  def benchmark(fun, iterations \\ 100) do
    times = for _ <- 1..iterations do
      {time, _result} = :timer.tc(fun)
      time
    end

    %{
      min: Enum.min(times),
      max: Enum.max(times),
      mean: Enum.sum(times) / length(times),
      median: median(times),
      p95: percentile(times, 0.95),
      p99: percentile(times, 0.99)
    }
  end

  defp median(list) do
    sorted = Enum.sort(list)
    mid = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    k = (length(sorted) - 1) * p
    f = :erlang.floor(k)
    c = :erlang.ceil(k)

    if f == c do
      Enum.at(sorted, trunc(k))
    else
      d0 = Enum.at(sorted, trunc(f)) * (c - k)
      d1 = Enum.at(sorted, trunc(c)) * (k - f)
      d0 + d1
    end
  end
end