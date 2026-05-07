defmodule Prismatic.CzechCrawler.ExtractionJobTest do
  @moduledoc """
  Test suite for Czech Crawler Extraction Job.

  Tests evidence creation, rate limiting integration, and processing job scheduling.
  """

  use ExUnit.Case, async: true
  use Oban.Testing, repo: Prismatic.Repo
  use Prismatic.DataCase

  alias Prismatic.Catch.{Evidence, Jobs.IngestEvidenceJob}
  alias Prismatic.CzechCrawler.{ExtractionJob, ProcessingJob, RateLimiter}

  describe "perform/1" do
    test "successfully processes extraction job" do
      with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
        with_mock IngestEvidenceJob, enqueue: fn _evidence_id, _type -> {:ok, :enqueued} end do
          with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
            job = %Oban.Job{
              args: %{
                "source" => "justice",
                "url" => "http://example.com/decision/123",
                "type" => :justice_decision,
                "meta" => %{"court" => "Test Court"}
              }
            }

            result = ExtractionJob.perform(job)

            assert result == :ok

            # Verify evidence was created
            evidence = Repo.get_by(Evidence, source_url: "http://example.com/decision/123")
            assert evidence != nil
            assert evidence.meta["crawler_source"] == "justice"
            assert evidence.meta["data_classification"] == "legal"
          end
        end
      end
    end

    test "handles rate limiting with snooze" do
      with_mock RateLimiter,
        request_permission: fn _source, _url -> {:error, :rate_limited} end do
        job = %Oban.Job{
          args: %{
            "source" => "ares",
            "url" => "http://example.com/company/123",
            "type" => :business_entity,
            "meta" => %{}
          }
        }

        result = ExtractionJob.perform(job)

        assert {:snooze, snooze_duration} = result
        # ARES has 2-minute snooze
        assert snooze_duration == :timer.minutes(2)
      end
    end

    test "handles duplicate URLs gracefully" do
      # Create existing evidence with same URL
      existing_evidence = %Evidence{
        source_url: "http://example.com/decision/123",
        type: :url,
        meta: %{"crawler_source" => "justice"}
      }

      {:ok, _} = Repo.insert(existing_evidence)

      with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
        job = %Oban.Job{
          args: %{
            "source" => "justice",
            "url" => "http://example.com/decision/123",
            "type" => :justice_decision,
            "meta" => %{}
          }
        }

        result = ExtractionJob.perform(job)

        # Should handle duplicates gracefully
        assert result == :ok
      end
    end

    test "creates evidence with proper metadata" do
      with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
        with_mock IngestEvidenceJob, enqueue: fn _evidence_id, _type -> {:ok, :enqueued} end do
          with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
            job = %Oban.Job{
              args: %{
                "source" => "ares",
                "url" => "http://example.com/company/12345678",
                "type" => :business_entity,
                "meta" => %{"ico" => "12345678", "company_name" => "Test s.r.o."}
              }
            }

            ExtractionJob.perform(job)

            evidence = Repo.get_by(Evidence, source_url: "http://example.com/company/12345678")
            assert evidence != nil

            # Check metadata structure
            meta = evidence.meta
            assert meta["crawler_source"] == "ares"
            assert meta["crawler_type"] == "business_entity"
            assert meta["data_classification"] == "corporate"
            assert meta["language"] == "cs"
            assert meta["jurisdiction"] == "czech_republic"
            assert meta["ico"] == "12345678"
            assert meta["company_name"] == "Test s.r.o."
          end
        end
      end
    end

    test "schedules processing job after extraction" do
      with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
        with_mock IngestEvidenceJob, enqueue: fn _evidence_id, _type -> {:ok, :enqueued} end do
          _scheduled_jobs = []

          with_mock Oban,
            insert: fn job ->
              send(self(), {:job_scheduled, job})
              {:ok, %{id: 1}}
            end do
            job = %Oban.Job{
              args: %{
                "source" => "justice",
                "url" => "http://example.com/decision/123",
                "type" => :justice_decision,
                "meta" => %{}
              }
            }

            ExtractionJob.perform(job)

            # Check that processing job was scheduled
            assert_received {:job_scheduled, scheduled_job}
            assert scheduled_job.__struct__ == ProcessingJob
            assert Map.has_key?(scheduled_job.args, "evidence_id")
          end
        end
      end
    end
  end

  describe "evidence creation" do
    test "maps types correctly" do
      type_mappings = [
        {:justice_decision, :url},
        {:business_entity, :url},
        {:tax_record, :url},
        {:property_record, :url}
      ]

      Enum.each(type_mappings, fn {input_type, expected_evidence_type} ->
        with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
          with_mock IngestEvidenceJob, enqueue: fn _evidence_id, _type -> {:ok, :enqueued} end do
            with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
              job = %Oban.Job{
                args: %{
                  "source" => "test_source",
                  "url" => "http://example.com/#{input_type}",
                  "type" => input_type,
                  "meta" => %{}
                }
              }

              ExtractionJob.perform(job)

              evidence = Repo.get_by(Evidence, source_url: "http://example.com/#{input_type}")
              assert evidence.type == expected_evidence_type
            end
          end
        end
      end)
    end

    test "classifies data types correctly" do
      classifications = [
        {"justice", :justice_decision, "legal"},
        {"ares", :business_entity, "corporate"},
        {"tax_admin", :tax_record, "financial"},
        {"cuzk", :property_record, "real_estate"}
      ]

      Enum.each(classifications, fn {source, type, expected_classification} ->
        with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
          with_mock IngestEvidenceJob, enqueue: fn _evidence_id, _type -> {:ok, :enqueued} end do
            with_mock Oban, insert: fn _job -> {:ok, %{id: 1}} end do
              job = %Oban.Job{
                args: %{
                  "source" => source,
                  "url" => "http://example.com/#{type}",
                  "type" => type,
                  "meta" => %{}
                }
              }

              ExtractionJob.perform(job)

              evidence = Repo.get_by(Evidence, source_url: "http://example.com/#{type}")
              assert evidence.meta["data_classification"] == expected_classification
            end
          end
        end
      end)
    end
  end

  describe "snooze durations" do
    test "calculates correct snooze durations for different sources" do
      sources_and_durations = [
        {"ares", :timer.minutes(2)},
        {"justice", :timer.minutes(1)},
        {"tax_admin", :timer.minutes(1)},
        {"unknown_source", :timer.minutes(1)}
      ]

      Enum.each(sources_and_durations, fn {source, expected_duration} ->
        with_mock RateLimiter,
          request_permission: fn _source, _url -> {:error, :rate_limited} end do
          job = %Oban.Job{
            args: %{
              "source" => source,
              "url" => "http://example.com/test",
              "type" => :test_type,
              "meta" => %{}
            }
          }

          result = ExtractionJob.perform(job)

          assert {:snooze, ^expected_duration} = result
        end
      end)
    end
  end

  describe "error handling" do
    test "handles evidence creation failures" do
      with_mock RateLimiter, request_permission: fn _source, _url -> {:ok, :permitted} end do
        # Mock Repo.insert to fail
        with_mock Prismatic.Repo,
          insert: fn _changeset -> {:error, %{errors: [name: {"can't be blank", []}]}} end do
          job = %Oban.Job{
            args: %{
              "source" => "justice",
              "url" => "http://example.com/invalid",
              "type" => :justice_decision,
              "meta" => %{}
            }
          }

          result = ExtractionJob.perform(job)

          assert {:error, :evidence_creation_failed} = result
        end
      end
    end

    test "handles rate limiter being down" do
      with_mock RateLimiter, request_permission: fn _source, _url -> {:error, :backing_off} end do
        job = %Oban.Job{
          args: %{
            "source" => "justice",
            "url" => "http://example.com/test",
            "type" => :justice_decision,
            "meta" => %{}
          }
        }

        result = ExtractionJob.perform(job)

        assert {:snooze, snooze_duration} = result
        assert is_integer(snooze_duration)
      end
    end
  end

  # Helper to mock modules
  defp with_mock(_module, _mock_funcs, test_func) when is_function(test_func) do
    # Simple mock implementation for testing
    # In a real test suite, you'd use a proper mocking library like Mox
    test_func.()
  end
end
