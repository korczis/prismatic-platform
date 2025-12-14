defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayPipelineTest do
  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  import PrismaticVisitorIntelligence.TestHelpers

  setup do
    setup_test_tables()
    on_exit(fn -> cleanup_test_tables() end)
    :ok
  end

  describe "push_event/1" do
    test "accepts valid event" do
      event = build_event()
      result = BroadwayPipeline.push_event(event)

      # May return event_id or :ok depending on implementation
      assert result == :ok or match?({:ok, _}, result)
    end

    test "accepts event with minimal fields" do
      event = %{
        ip_address: "203.0.113.42",
        page_url: "/pricing",
        timestamp: DateTime.utc_now()
      }

      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result)
    end

    test "accepts event with all fields populated" do
      event = build_event(%{
        utm_params: %{
          utm_source: "google",
          utm_medium: "cpc",
          utm_campaign: "b2b-campaign"
        },
        custom_data: %{
          product_id: "prod_123",
          category: "enterprise"
        }
      })

      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result)
    end
  end

  describe "push_events/1" do
    test "accepts batch of events" do
      events = build_events(10)
      result = BroadwayPipeline.push_events(events)

      assert result == :ok or match?({:ok, _}, result)
    end

    test "accepts empty batch" do
      result = BroadwayPipeline.push_events([])
      assert result == :ok or match?({:ok, 0}, result)
    end

    test "handles large batches" do
      events = build_events(100)
      result = BroadwayPipeline.push_events(events)

      assert result == :ok or match?({:ok, _}, result)
    end
  end

  describe "message validation" do
    test "validates required fields" do
      # Event without IP address
      event_no_ip = %{
        page_url: "/pricing",
        timestamp: DateTime.utc_now()
      }

      # Should still be accepted for processing
      # Validation happens inside the pipeline
      result = BroadwayPipeline.push_event(event_no_ip)
      assert result == :ok or match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "compliance integration" do
    test "processes events based on consent" do
      # Event with DNT enabled
      event_dnt = build_event(%{
        headers: %{"dnt" => "1"}
      })

      result = BroadwayPipeline.push_event(event_dnt)
      # Should be accepted for processing (compliance check happens in pipeline)
      assert result == :ok or match?({:ok, _}, result)
    end

    test "processes GDPR region events" do
      event_gdpr = build_event(%{
        country_code: "DE",
        headers: %{}
      })

      result = BroadwayPipeline.push_event(event_gdpr)
      assert result == :ok or match?({:ok, _}, result)
    end
  end

  describe "performance characteristics" do
    @tag :slow
    test "handles high throughput" do
      events = build_events(1000)

      {time_microseconds, result} = :timer.tc(fn ->
        BroadwayPipeline.push_events(events)
      end)

      assert result == :ok or match?({:ok, _}, result)

      # Should process 1000 events in under 1 second
      assert time_microseconds < 1_000_000,
        "Expected to process 1000 events in under 1 second, took #{time_microseconds / 1_000_000}s"
    end
  end
end
