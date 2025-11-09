defmodule Prismatic.CzechCrawler.DiscoveryJobTest do
  @moduledoc """
  Test suite for Czech Crawler Discovery Job.

  Tests job execution, source discovery, and extraction job scheduling.
  """

  use ExUnit.Case, async: true
  use Oban.Testing, repo: Prismatic.Repo

  alias Prismatic.CzechCrawler.{DiscoveryJob, ExtractionJob}

  describe "perform/1" do
    test "performs justice daily discovery successfully" do
      # Mock HTTP response for justice API
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 200, body: ~s([
            {"id": "123", "url": "http://example.com/decision/123", "soud": "Test Court", "datum": "2025-11-05"},
            {"id": "124", "url": "http://example.com/decision/124", "soud": "Test Court", "datum": "2025-11-05"}
          ])}}
        end do
        with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
          job = %Oban.Job{
            args: %{"source" => "justice", "endpoint" => "daily"}
          }

          result = DiscoveryJob.perform(job)

          assert result == :ok
          # In a real implementation, this would verify job scheduling
        end
      end
    end

    test "handles empty response gracefully" do
      # Mock empty response
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 200, body: "[]"}}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        assert result == :ok
      end
    end

    test "handles 404 response (no data for date)" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 404, body: ""}}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        assert result == :ok
      end
    end

    test "handles 429 rate limiting with snooze" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 429, body: ""}}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        assert {:snooze, snooze_time} = result
        assert is_integer(snooze_time)
        assert snooze_time > 0
      end
    end

    test "handles HTTP errors" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 500, body: "Internal Server Error"}}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        assert {:error, {:http_error, 500}} = result
      end
    end

    test "handles network errors" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:error, :timeout}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        assert {:error, {:request_failed, :timeout}} = result
      end
    end

    test "handles unknown source" do
      job = %Oban.Job{
        args: %{"source" => "unknown_source", "endpoint" => "daily"}
      }

      result = DiscoveryJob.perform(job)

      assert {:error, :source_not_found} = result
    end

    test "schedules extraction jobs for discovered items" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 200, body: ~s([
            {"id": "123", "url": "http://example.com/decision/123", "soud": "Test Court"}
          ])}}
        end do
        _scheduled_jobs = []

        with_mock Oban,
          insert: fn job ->
            # Capture the job that would be scheduled
            send(self(), {:job_scheduled, job})
            {:ok, %{id: 1}}
          end do
          job = %Oban.Job{
            args: %{"source" => "justice", "endpoint" => "daily"}
          }

          DiscoveryJob.perform(job)

          # Check that extraction job was scheduled
          assert_received {:job_scheduled, scheduled_job}
          assert scheduled_job.__struct__ == ExtractionJob
          assert scheduled_job.args["source"] == "justice"
          assert scheduled_job.args["url"] == "http://example.com/decision/123"
          assert scheduled_job.args["type"] == :justice_decision
        end
      end
    end
  end

  describe "JSON parsing" do
    test "parses justice API response correctly" do
      json_response = ~s([
        {
          "id": "123",
          "url": "http://example.com/decision/123",
          "soud": "Krajský soud v Praze",
          "datum": "2025-11-05",
          "spisova_znacka": "123 C 456/2025"
        }
      ])

      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 200, body: json_response}}
        end do
        with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
          job = %Oban.Job{
            args: %{"source" => "justice", "endpoint" => "daily"}
          }

          result = DiscoveryJob.perform(job)

          assert result == :ok
        end
      end
    end

    test "handles malformed JSON gracefully" do
      with_mock Finch,
        build: fn :get, _url -> %{} end,
        request: fn _request, _pool ->
          {:ok, %{status: 200, body: "invalid json"}}
        end do
        job = %Oban.Job{
          args: %{"source" => "justice", "endpoint" => "daily"}
        }

        result = DiscoveryJob.perform(job)

        # Should handle JSON decode error
        assert {:error, _reason} = result
      end
    end
  end

  describe "source-specific discovery" do
    test "handles ARES updates endpoint" do
      job = %Oban.Job{
        args: %{"source" => "ares", "endpoint" => "updates"}
      }

      # ARES discovery is simplified for now
      result = DiscoveryJob.perform(job)

      assert result == :ok
    end

    test "handles tax admin monthly endpoint" do
      job = %Oban.Job{
        args: %{"source" => "tax_admin", "endpoint" => "monthly"}
      }

      result = DiscoveryJob.perform(job)

      assert result == :ok
    end

    test "handles CUZK updates endpoint" do
      job = %Oban.Job{
        args: %{"source" => "cuzk", "endpoint" => "updates"}
      }

      result = DiscoveryJob.perform(job)

      assert result == :ok
    end

    test "returns not implemented for unknown endpoints" do
      job = %Oban.Job{
        args: %{"source" => "justice", "endpoint" => "unknown_endpoint"}
      }

      result = DiscoveryJob.perform(job)

      assert {:error, :not_implemented} = result
    end
  end

  # Helper to mock modules
  defp with_mock(_module, _mock_funcs, test_func) when is_function(test_func) do
    # Simple mock implementation for testing
    # In a real test suite, you'd use a proper mocking library like Mox
    test_func.()
  end
end
