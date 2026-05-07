# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: PrismaticWeb factory — synthetic test data.
defmodule PrismaticWeb.Factory do
  @moduledoc """
  Factory module for generating test data for PrismaticWeb tests.
  Uses ExMachina for test data generation.
  """

  use ExMachina.Ecto, repo: Prismatic.Repo

  alias Prismatic.Accounts.WorkspaceTrackingKey
  alias Prismatic.VisitorIntelligence.Schemas.SessionEvent
  alias Prismatic.VisitorIntelligence.Schemas.VisitorSession

  # Common user agents for test data generation (Faker doesn't include user_agent/0)
  @user_agents [
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:121.0) Gecko/20100101 Firefox/121.0",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15",
    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Mobile/15E148 Safari/604.1",
    "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
  ]

  @doc """
  Factory for workspace tracking keys.
  """
  def workspace_tracking_key_factory do
    %WorkspaceTrackingKey{
      workspace_id: sequence(:workspace_id, &"workspace-#{&1}"),
      tracking_key: WorkspaceTrackingKey.generate_tracking_key(),
      name: sequence(:key_name, &"Test Key #{&1}"),
      active: true,
      last_used_at: nil
    }
  end

  @doc """
  Factory for visitor sessions.
  """
  def visitor_session_factory do
    session_id = Ecto.UUID.generate()

    %VisitorSession{
      session_id: session_id,
      fingerprint:
        sequence(:fingerprint, &"fp_#{&1}_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"),
      ip_address: Faker.Internet.ip_v4_address(),
      user_agent: Enum.random(@user_agents),
      device_type: Enum.random(["desktop", "mobile", "tablet"]),
      first_seen_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second),
      last_activity_at: DateTime.truncate(DateTime.utc_now(), :second),
      page_views: Enum.random(1..20),
      total_duration_ms: Enum.random(10_000..300_000),
      engagement_score: Enum.random(0..100) / 100.0,
      intent_score: Enum.random(0..100) / 100.0,
      intent_classification: Enum.random(["low", "medium", "high"]),
      is_active: true,
      referrer_domain: Enum.random([nil, "google.com", "facebook.com", "twitter.com", "linkedin.com"]),
      visitor_id: sequence(:visitor_id, &"v_#{System.system_time(:microsecond)}_#{&1}"),
      started_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second),
      metadata: %{
        "test" => true,
        "factory" => "visitor_session"
      }
    }
  end

  @doc """
  Factory for visitor sessions with workspace.
  """
  def visitor_session_with_workspace_factory do
    session = build(:visitor_session)

    Map.put(session, :metadata, Map.put(session.metadata, "workspace_id", sequence(:workspace_id, &"workspace-#{&1}")))
  end

  @doc """
  Factory for session events.
  """
  def session_event_factory do
    %SessionEvent{
      session_id: Ecto.UUID.generate(),
      event_type: Enum.random(["pageview", "click", "scroll", "form", "conversion", "heartbeat"]),
      event_name: "test_event",
      page_url: Faker.Internet.url(),
      page_title: Faker.Lorem.sentence(3),
      referrer_url: nil,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      scroll_depth: Enum.random(0..100),
      time_on_page_ms: Enum.random(1000..60_000),
      event_data: %{
        "element_id" => sequence(:element_id, &"btn-#{&1}"),
        "element_class" => "btn btn-primary",
        "element_tag" => Enum.random(["button", "a", "div", "span"]),
        "element_text" => Faker.Lorem.word()
      },
      metadata: %{
        "test" => true
      }
    }
  end

  @doc """
  Factory for complete beacon request params.
  """
  def beacon_params_factory do
    %{
      "visitor_id" => sequence(:visitor_id, &"v_test_#{&1}"),
      "session_id" => Ecto.UUID.generate(),
      "event_type" => Enum.random(["pageview", "click", "scroll"]),
      "url" => Faker.Internet.url(),
      "path" => "/" <> Faker.Internet.slug(),
      "title" => Faker.Lorem.sentence(3),
      "referrer" => Enum.random([nil, Faker.Internet.url()]),
      "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
    }
  end

  @doc """
  Factory for batch events request.
  """
  def batch_events_params_factory do
    %{
      "visitor_id" => sequence(:visitor_id, &"v_batch_#{&1}"),
      "session_id" => Ecto.UUID.generate(),
      "fingerprint_hash" => 16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower),
      "events" => build_list(5, :single_event)
    }
  end

  @doc """
  Factory for single event in batch.
  """
  def single_event_factory do
    %{
      "type" => Enum.random(["pageview", "click", "scroll", "heartbeat"]),
      "data" => %{
        "url" => Faker.Internet.url(),
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "element" => sequence(:element, &"element_#{&1}")
      }
    }
  end

  @doc """
  Factory for fingerprint request params.
  """
  def fingerprint_params_factory do
    %{
      "visitor_id" => sequence(:visitor_id, &"v_fp_#{&1}"),
      "session_id" => Ecto.UUID.generate(),
      "hash" => 16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower),
      "components" => %{
        "screenResolution" => "1920x1080",
        "timezone" => "UTC",
        "language" => "en-US",
        "platform" => Enum.random(["Win32", "MacIntel", "Linux x86_64"]),
        "hardwareConcurrency" => Enum.random(2..16),
        "deviceMemory" => Enum.random([2, 4, 8, 16]),
        "colorDepth" => 24,
        "plugins" => []
      },
      "entropy" => Enum.random(10..50) / 1.0
    }
  end

  @doc """
  Factory for authenticated user context.
  """
  def authenticated_user_factory do
    %{
      id: sequence(:user_id, &"user-#{&1}"),
      email: Faker.Internet.email(),
      workspace_id: sequence(:workspace_id, &"workspace-#{&1}"),
      role: "admin"
    }
  end

  @doc """
  Factory for visitor retrieval API response.
  """
  def visitor_api_response_factory do
    %{
      "session_id" => Ecto.UUID.generate(),
      "visitor_id" => sequence(:visitor_id, &"v_#{&1}"),
      "first_seen_at" => DateTime.utc_now() |> DateTime.add(-7200, :second) |> DateTime.to_iso8601(),
      "last_activity_at" => DateTime.to_iso8601(DateTime.utc_now()),
      "page_views" => Enum.random(1..50),
      "engagement_score" => Enum.random(0..100) / 100.0,
      "device_info" => %{
        "type" => Enum.random(["desktop", "mobile", "tablet"]),
        "os" => Enum.random(["Windows", "macOS", "iOS", "Android", "Linux"]),
        "browser" => Enum.random(["Chrome", "Firefox", "Safari", "Edge"])
      },
      "events_count" => Enum.random(5..100)
    }
  end

  @doc """
  Helper to create a workspace with tracking key.
  """
  def create_workspace_with_key(attrs \\ %{}) do
    workspace_id = Map.get(attrs, :workspace_id, "test-workspace-#{System.unique_integer([:positive])}")

    key =
      insert(:workspace_tracking_key, %{
        workspace_id: workspace_id,
        active: Map.get(attrs, :active, true),
        name: Map.get(attrs, :name, "Test API Key")
      })

    {workspace_id, key}
  end

  @doc """
  Helper to create a session with events.
  """
  def create_session_with_events(num_events \\ 5, session_attrs \\ %{}) do
    session = insert(:visitor_session, session_attrs)

    events =
      Enum.map(1..num_events, fn _ ->
        insert(:session_event, session_id: session.session_id)
      end)

    {session, events}
  end

  @doc """
  Helper to create test data for workspace isolation testing.
  """
  def create_workspace_isolation_test_data do
    # Create two workspaces with keys
    {workspace_a_id, key_a} = create_workspace_with_key(%{workspace_id: "workspace-a"})
    {workspace_b_id, key_b} = create_workspace_with_key(%{workspace_id: "workspace-b"})

    # Create sessions for workspace A
    session_a1 = insert(:visitor_session, metadata: %{"workspace_id" => workspace_a_id})
    session_a2 = insert(:visitor_session, metadata: %{"workspace_id" => workspace_a_id})

    # Create sessions for workspace B
    session_b1 = insert(:visitor_session, metadata: %{"workspace_id" => workspace_b_id})
    session_b2 = insert(:visitor_session, metadata: %{"workspace_id" => workspace_b_id})

    %{
      workspace_a: %{
        id: workspace_a_id,
        key: key_a,
        sessions: [session_a1, session_a2]
      },
      workspace_b: %{
        id: workspace_b_id,
        key: key_b,
        sessions: [session_b1, session_b2]
      }
    }
  end
end
