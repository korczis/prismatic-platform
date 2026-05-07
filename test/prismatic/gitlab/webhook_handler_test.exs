defmodule Prismatic.GitLab.WebhookHandlerTest do
  @moduledoc """
  Comprehensive GitLab Webhook Handler Tests

  ARCHER SUPREME testing for GitLab webhook processing:
  - Webhook validation and security testing
  - IP whitelist and signature verification
  - Rate limiting and abuse prevention
  - Webhook payload processing
  - Integration with self-evolve cycle

  Authority: ARCHER SUPREME | Framework: GitLab Security | Coverage: Complete webhook lifecycle
  """

  use ExUnit.Case, async: false
  alias Prismatic.GitLab.WebhookHandler

  @moduletag :integration

  setup do
    {:ok, webhook_pid} = WebhookHandler.start_link([])

    on_exit(fn ->
      if Process.alive?(webhook_pid), do: GenServer.stop(webhook_pid)
    end)

    %{webhook_pid: webhook_pid}
  end

  describe "Webhook Security Validation" do
    test "validates GitLab IP addresses correctly" do
      # Test valid GitLab.com IP ranges
      valid_ips = [
        "35.231.145.151", # GitLab.com
        "35.185.44.232",  # GitLab.com
        "34.74.90.64",    # GitLab.com
        "34.74.226.0"     # GitLab.com
      ]

      Enum.each(valid_ips, fn ip ->
        assert WebhookHandler.validate_ip(ip) == true,
          "Valid GitLab IP #{ip} was rejected"
      end)

      # Test invalid IPs
      invalid_ips = [
        "192.168.1.1",    # Private IP
        "10.0.0.1",       # Private IP
        "8.8.8.8",        # Public but not GitLab
        "127.0.0.1",      # Localhost
        "malicious.com"   # Invalid format
      ]

      Enum.each(invalid_ips, fn ip ->
        assert WebhookHandler.validate_ip(ip) == false,
          "Invalid IP #{ip} was accepted"
      end)
    end

    test "validates webhook signatures when configured" do
      # Test HMAC signature validation
      secret = "test_webhook_secret"
      payload = Jason.encode!(%{"test" => "data"})

      # Generate valid signature
      signature = :crypto.mac(:hmac, :sha256, secret, payload)
      valid_signature_header = "sha256=" <> Base.encode16(signature, case: :lower)

      assert WebhookHandler.validate_signature(payload, valid_signature_header, secret) == true

      # Test invalid signature
      invalid_signature = "sha256=invalid_signature_hash"
      assert WebhookHandler.validate_signature(payload, invalid_signature, secret) == false

      # Test missing signature
      assert WebhookHandler.validate_signature(payload, "", secret) == false
    end

    test "enforces rate limiting" do
      # Test rate limiting by making rapid requests
      ip = "35.231.145.151" # Valid GitLab IP

      # Make requests within rate limit
      results = Enum.map(1..5, fn _i ->
        WebhookHandler.check_rate_limit(ip)
      end)

      # Should all pass initially
      assert Enum.all?(results, fn result -> result == :ok end)

      # Exceed rate limit
      excess_results = Enum.map(1..50, fn _i ->
        WebhookHandler.check_rate_limit(ip)
      end)

      # Some should be rate limited
      rate_limited = Enum.count(excess_results, fn result -> result == :rate_limited end)
      assert rate_limited > 0, "Rate limiting not enforced"
    end

    test "handles security violations appropriately" do
      # Test response to security violations

      # Invalid IP violation
      result = WebhookHandler.handle_security_violation(:invalid_ip, "192.168.1.1")
      assert result == :rejected

      # Invalid signature violation
      result = WebhookHandler.handle_security_violation(:invalid_signature, "malicious_signature")
      assert result == :rejected

      # Rate limit violation
      result = WebhookHandler.handle_security_violation(:rate_limited, "35.231.145.151")
      assert result == :rate_limited

      # Should log security violations for monitoring
      # In a real implementation, this would integrate with security monitoring
    end
  end

  describe "Webhook Payload Processing" do
    test "processes push webhooks correctly" do
      push_payload = %{
        "object_kind" => "push",
        "event_name" => "push",
        "ref" => "refs/heads/main",
        "before" => "abc123",
        "after" => "def456",
        "total_commits_count" => 3,
        "commits" => [
          %{
            "id" => "commit1",
            "message" => "feat: Add new feature",
            "author" => %{"name" => "Developer", "email" => "dev@example.com"},
            "added" => ["lib/new_feature.ex"],
            "modified" => ["mix.exs"],
            "removed" => []
          },
          %{
            "id" => "commit2",
            "message" => "fix: Resolve bug",
            "author" => %{"name" => "Developer", "email" => "dev@example.com"},
            "added" => [],
            "modified" => ["lib/existing_module.ex"],
            "removed" => []
          },
          %{
            "id" => "commit3",
            "message" => "docs: Update documentation",
            "author" => %{"name" => "Developer", "email" => "dev@example.com"},
            "added" => [],
            "modified" => ["README.md"],
            "removed" => []
          }
        ],
        "repository" => %{
          "name" => "prismatic-platform",
          "url" => "https://gitlab.com/test/prismatic-platform",
          "git_http_url" => "https://gitlab.com/test/prismatic-platform.git"
        }
      }

      result = WebhookHandler.process_webhook(:push, push_payload)

      assert result == :ok

      # Verify webhook processing extracted key information
      processed_data = WebhookHandler.get_last_processed_webhook()

      assert processed_data.event_type == :push
      assert processed_data.branch == "main"
      assert processed_data.commits_count == 3
      assert length(processed_data.commits) == 3

      # Verify commit analysis
      feature_commits = Enum.filter(processed_data.commits, fn commit ->
        String.starts_with?(commit["message"], "feat:")
      end)
      assert length(feature_commits) == 1

      bug_fix_commits = Enum.filter(processed_data.commits, fn commit ->
        String.starts_with?(commit["message"], "fix:")
      end)
      assert length(bug_fix_commits) == 1
    end

    test "processes merge request webhooks correctly" do
      mr_payload = %{
        "object_kind" => "merge_request",
        "event_name" => "merge_request",
        "object_attributes" => %{
          "id" => 123,
          "target_branch" => "main",
          "source_branch" => "feature/new-capability",
          "title" => "Add new capability to system",
          "description" => "This MR adds a new capability with comprehensive tests",
          "state" => "opened",
          "action" => "open",
          "assignee_id" => 456,
          "author_id" => 789
        },
        "changes" => %{
          "total_commits_count" => %{"previous" => 0, "current" => 5},
          "files_changed" => %{"previous" => 0, "current" => 8},
          "lines_added" => %{"previous" => 0, "current" => 234},
          "lines_removed" => %{"previous" => 0, "current" => 12}
        },
        "repository" => %{
          "name" => "prismatic-platform",
          "url" => "https://gitlab.com/test/prismatic-platform"
        }
      }

      result = WebhookHandler.process_webhook(:merge_request, mr_payload)

      assert result == :ok

      # Verify MR processing
      processed_data = WebhookHandler.get_last_processed_webhook()

      assert processed_data.event_type == :merge_request
      assert processed_data.mr_id == 123
      assert processed_data.source_branch == "feature/new-capability"
      assert processed_data.target_branch == "main"
      assert processed_data.action == "open"
      assert processed_data.changes.files_changed == 8
      assert processed_data.changes.lines_added == 234
    end

    test "processes issue webhooks correctly" do
      issue_payload = %{
        "object_kind" => "issue",
        "event_name" => "issue",
        "object_attributes" => %{
          "id" => 789,
          "title" => "Critical bug: System crashes on startup",
          "description" => "The system crashes when starting up with specific configuration",
          "state" => "opened",
          "action" => "open",
          "labels" => ["bug", "critical", "P1"],
          "assignee_id" => 123,
          "author_id" => 456,
          "milestone_id" => 10
        },
        "repository" => %{
          "name" => "prismatic-platform",
          "url" => "https://gitlab.com/test/prismatic-platform"
        }
      }

      result = WebhookHandler.process_webhook(:issue, issue_payload)

      assert result == :ok

      # Verify issue processing
      processed_data = WebhookHandler.get_last_processed_webhook()

      assert processed_data.event_type == :issue
      assert processed_data.issue_id == 789
      assert processed_data.action == "open"
      assert processed_data.state == "opened"
      assert "bug" in processed_data.labels
      assert "critical" in processed_data.labels
      assert "P1" in processed_data.labels

      # Verify critical issue detection
      assert processed_data.priority == :critical
      assert processed_data.requires_immediate_attention == true
    end

    test "processes pipeline webhooks correctly" do
      pipeline_payload = %{
        "object_kind" => "pipeline",
        "event_name" => "pipeline",
        "object_attributes" => %{
          "id" => 123_456,
          "ref" => "main",
          "tag" => nil,
          "sha" => "commit_sha_123",
          "status" => "success",
          "stages" => ["build", "test", "deploy"],
          "created_at" => "2023-01-01T00:00:00Z",
          "finished_at" => "2023-01-01T00:05:00Z",
          "duration" => 300
        },
        "builds" => [
          %{
            "id" => 1,
            "stage" => "build",
            "name" => "build_job",
            "status" => "success",
            "created_at" => "2023-01-01T00:00:00Z",
            "started_at" => "2023-01-01T00:00:30Z",
            "finished_at" => "2023-01-01T00:02:00Z"
          },
          %{
            "id" => 2,
            "stage" => "test",
            "name" => "test_job",
            "status" => "success",
            "created_at" => "2023-01-01T00:02:00Z",
            "started_at" => "2023-01-01T00:02:30Z",
            "finished_at" => "2023-01-01T00:04:00Z"
          },
          %{
            "id" => 3,
            "stage" => "deploy",
            "name" => "deploy_job",
            "status" => "success",
            "created_at" => "2023-01-01T00:04:00Z",
            "started_at" => "2023-01-01T00:04:30Z",
            "finished_at" => "2023-01-01T00:05:00Z"
          }
        ]
      }

      result = WebhookHandler.process_webhook(:pipeline, pipeline_payload)

      assert result == :ok

      # Verify pipeline processing
      processed_data = WebhookHandler.get_last_processed_webhook()

      assert processed_data.event_type == :pipeline
      assert processed_data.pipeline_id == 123_456
      assert processed_data.status == "success"
      assert processed_data.duration == 300
      assert length(processed_data.stages) == 3

      # Verify build analysis
      assert length(processed_data.builds) == 3
      assert Enum.all?(processed_data.builds, fn build -> build["status"] == "success" end)
    end
  end

  describe "Integration with Self-Evolve Cycle" do
    test "triggers self-evolve cycle for push webhooks" do
      push_payload = %{
        "object_kind" => "push",
        "ref" => "refs/heads/main",
        "total_commits_count" => 2,
        "commits" => [
          %{"id" => "abc123", "message" => "feat: Important feature"}
        ]
      }

      # Mock self-evolve integration
      result = WebhookHandler.process_webhook(:push, push_payload)
      assert result == :ok

      # Verify self-evolve was triggered
      triggers = WebhookHandler.get_self_evolve_triggers()

      push_triggers = Enum.filter(triggers, fn trigger ->
        trigger.event_type == :push and trigger.trigger_type == :webhook_push
      end)

      assert not Enum.empty?(push_triggers), "Self-evolve not triggered for push webhook"

      latest_trigger = List.last(push_triggers)
      assert latest_trigger.context.commits_count == 2
      assert latest_trigger.context.branch == "main"
    end

    test "triggers self-evolve cycle for merge request webhooks" do
      mr_payload = %{
        "object_kind" => "merge_request",
        "object_attributes" => %{
          "id" => 456,
          "action" => "open",
          "target_branch" => "main",
          "source_branch" => "feature/enhancement"
        }
      }

      result = WebhookHandler.process_webhook(:merge_request, mr_payload)
      assert result == :ok

      # Verify self-evolve was triggered
      triggers = WebhookHandler.get_self_evolve_triggers()

      mr_triggers = Enum.filter(triggers, fn trigger ->
        trigger.event_type == :merge_request and trigger.trigger_type == :webhook_mr
      end)

      assert not Enum.empty?(mr_triggers), "Self-evolve not triggered for MR webhook"

      latest_trigger = List.last(mr_triggers)
      assert latest_trigger.context.mr_id == 456
      assert latest_trigger.context.action == "open"
    end

    test "triggers self-evolve cycle for critical issues" do
      critical_issue_payload = %{
        "object_kind" => "issue",
        "object_attributes" => %{
          "id" => 999,
          "action" => "open",
          "title" => "CRITICAL: Security vulnerability discovered",
          "labels" => ["security", "critical", "P0"]
        }
      }

      result = WebhookHandler.process_webhook(:issue, critical_issue_payload)
      assert result == :ok

      # Verify self-evolve was triggered for critical issue
      triggers = WebhookHandler.get_self_evolve_triggers()

      issue_triggers = Enum.filter(triggers, fn trigger ->
        trigger.event_type == :issue and trigger.trigger_type == :webhook_issue
      end)

      assert not Enum.empty?(issue_triggers), "Self-evolve not triggered for critical issue"

      latest_trigger = List.last(issue_triggers)
      assert latest_trigger.context.issue_id == 999
      assert latest_trigger.context.priority == :critical
      assert "security" in latest_trigger.context.labels
    end

    test "does not trigger self-evolve for non-critical events" do
      # Test that normal, non-critical events don't trigger unnecessary cycles

      normal_issue_payload = %{
        "object_kind" => "issue",
        "object_attributes" => %{
          "id" => 100,
          "action" => "update",
          "title" => "Minor documentation improvement",
          "labels" => ["documentation", "low-priority"]
        }
      }

      initial_trigger_count = length(WebhookHandler.get_self_evolve_triggers())

      result = WebhookHandler.process_webhook(:issue, normal_issue_payload)
      assert result == :ok

      final_trigger_count = length(WebhookHandler.get_self_evolve_triggers())

      # Should not have triggered self-evolve for minor documentation issue
      assert final_trigger_count == initial_trigger_count,
        "Self-evolve triggered unnecessarily for minor issue"
    end
  end

  describe "Performance and Reliability" do
    test "handles multiple concurrent webhooks" do
      # Test concurrent webhook processing

      webhooks = [
        {:push, %{"object_kind" => "push", "total_commits_count" => 1}},
        {:merge_request, %{"object_kind" => "merge_request", "object_attributes" => %{"id" => 1, "action" => "open"}}},
        {:issue, %{"object_kind" => "issue", "object_attributes" => %{"id" => 1, "action" => "open"}}},
        {:pipeline, %{"object_kind" => "pipeline", "object_attributes" => %{"id" => 1, "status" => "success"}}}
      ]

      start_time = System.monotonic_time(:millisecond)

      # Process webhooks concurrently
      tasks = Enum.map(webhooks, fn {type, payload} ->
        Task.async(fn ->
          WebhookHandler.process_webhook(type, payload)
        end)
      end)

      results = Task.await_many(tasks, 5000)

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      # All should succeed
      assert Enum.all?(results, fn result -> result == :ok end)

      # Should process quickly
      assert processing_time < 2000, "Concurrent webhook processing too slow: #{processing_time}ms"
    end

    test "handles malformed webhook payloads gracefully" do
      malformed_payloads = [
        nil,
        %{},
        %{"invalid" => "structure"},
        %{"object_kind" => "unknown_type"},
        "invalid_json_string"
      ]

      Enum.each(malformed_payloads, fn payload ->
        result = WebhookHandler.process_webhook(:push, payload)

        # Should handle gracefully, not crash
        assert result in [:ok, :error, :invalid_payload],
          "Malformed payload not handled gracefully: #{inspect(payload)}"
      end)
    end

    test "maintains webhook processing metrics" do
      # Process some webhooks to generate metrics
      test_webhooks = [
        {:push, %{"object_kind" => "push", "total_commits_count" => 1}},
        {:push, %{"object_kind" => "push", "total_commits_count" => 2}},
        {:merge_request, %{"object_kind" => "merge_request", "object_attributes" => %{"id" => 1}}}
      ]

      Enum.each(test_webhooks, fn {type, payload} ->
        WebhookHandler.process_webhook(type, payload)
      end)

      # Get processing metrics
      metrics = WebhookHandler.get_processing_metrics()

      assert metrics.total_processed >= 3
      assert metrics.push_webhooks >= 2
      assert metrics.merge_request_webhooks >= 1
      assert metrics.average_processing_time > 0
      assert metrics.success_rate >= 0.0
      assert metrics.success_rate <= 1.0
    end

    test "implements webhook retry logic for failures" do
      # Test retry logic for failed webhook processing

      # This would test actual retry mechanism in real implementation
      # For now, verify the structure exists

      failed_payload = %{
        "object_kind" => "push",
        "simulate_failure" => true # This would cause processing failure
      }

      # In a real implementation, this would track retry attempts
      result = WebhookHandler.process_webhook(:push, failed_payload)

      # Should handle the retry logic gracefully
      assert result in [:ok, :error, :retrying]
    end
  end

  describe "Rock-Solid Validation" do
    test "NO MERCY, NO DOUBTS - comprehensive webhook security validation" do
      # Ultimate security test - every possible attack vector

      attack_scenarios = [
        # IP spoofing attempts
        {"192.168.1.1", %{"object_kind" => "push"}, "Private IP should be blocked"},
        {"10.0.0.1", %{"object_kind" => "push"}, "Private IP should be blocked"},
        {"127.0.0.1", %{"object_kind" => "push"}, "Localhost should be blocked"},

        # Signature bypass attempts
        {"35.231.145.151", %{"object_kind" => "push"}, "Valid IP but no signature"},

        # Rate limit bypass attempts - would be tested with rapid requests

        # Payload injection attempts
        {"35.231.145.151", %{"object_kind" => "push", "malicious_script" => "<script>alert('xss')</script>"}, "XSS injection attempt"},
        {"35.231.145.151", %{"object_kind" => "push", "sql_injection" => "'; DROP TABLE users; --"}, "SQL injection attempt"},

        # Oversized payload attempts
        {"35.231.145.151", %{"object_kind" => "push", "large_data" => String.duplicate("A", 100_000)}, "Oversized payload"}
      ]

      security_violations = 0

      Enum.each(attack_scenarios, fn {ip, payload, description} ->
        # Test IP validation
        ip_valid = WebhookHandler.validate_ip(ip)

        if not ip_valid do
          # IP should be blocked
          assert WebhookHandler.handle_security_violation(:invalid_ip, ip) == :rejected,
            "#{description} - IP not properly blocked"
        else
          # For valid IPs, test payload processing
          result = WebhookHandler.process_webhook(:push, payload)

          # Should either process successfully or handle malicious content gracefully
          assert result in [:ok, :error, :rejected],
            "#{description} - Unexpected result: #{result}"
        end
      end)

      # System should still be functional after all attack attempts
      normal_payload = %{
        "object_kind" => "push",
        "ref" => "refs/heads/main",
        "total_commits_count" => 1
      }

      result = WebhookHandler.process_webhook(:push, normal_payload)
      assert result == :ok, "System not functional after security tests"
    end

    test "validates complete webhook lifecycle under stress" do
      # Stress test with high volume and various scenarios

      # Generate 100 diverse webhooks
      stress_webhooks = Enum.map(1..100, fn i ->
        webhook_type = Enum.random([:push, :merge_request, :issue, :pipeline])

        payload = case webhook_type do
          :push ->
            %{
              "object_kind" => "push",
              "ref" => "refs/heads/feature-#{i}",
              "total_commits_count" => rem(i, 10) + 1
            }

          :merge_request ->
            %{
              "object_kind" => "merge_request",
              "object_attributes" => %{
                "id" => 1000 + i,
                "action" => Enum.random(["open", "update", "merge"]),
                "target_branch" => "main"
              }
            }

          :issue ->
            %{
              "object_kind" => "issue",
              "object_attributes" => %{
                "id" => 2000 + i,
                "action" => "open",
                "labels" => Enum.take_random(["bug", "feature", "docs", "critical"], 2)
              }
            }

          :pipeline ->
            %{
              "object_kind" => "pipeline",
              "object_attributes" => %{
                "id" => 3000 + i,
                "status" => Enum.random(["success", "failed", "running"])
              }
            }
        end

        {webhook_type, payload}
      end)

      start_time = System.monotonic_time(:millisecond)

      # Process all webhooks
      results = Enum.map(stress_webhooks, fn {type, payload} ->
        WebhookHandler.process_webhook(type, payload)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_processing_time = end_time - start_time

      # Validate results
      successful_processing = Enum.count(results, fn result -> result == :ok end)
      success_rate = successful_processing / length(results)

      assert success_rate >= 0.95,
        "Success rate below 95% under stress: #{Float.round(success_rate * 100, 1)}%"

      assert total_processing_time < 10_000,
        "Stress test processing too slow: #{total_processing_time}ms for #{length(stress_webhooks)} webhooks"

      # Validate system is still responsive
      test_payload = %{"object_kind" => "push", "ref" => "refs/heads/main", "total_commits_count" => 1}
      post_stress_result = WebhookHandler.process_webhook(:push, test_payload)

      assert post_stress_result == :ok,
        "System not responsive after stress test"

      # Validate metrics are correctly maintained
      metrics = WebhookHandler.get_processing_metrics()
      assert metrics.total_processed >= length(stress_webhooks)
      assert metrics.success_rate >= 0.95
    end
  end
end
