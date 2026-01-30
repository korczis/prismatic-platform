defmodule PrismaticPerimeter.Benchmarks.Security.SSRFProtectionBenchmark do
  @moduledoc """
  Performance benchmarks for SSRF protection in webhook URL validation.

  Performance Targets:
  - validate_webhook_url: < 50ms p95 (includes DNS)
  - Private IP check: < 1ms p95
  - URL parsing: < 0.5ms p95
  """

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor

  def run do
    inputs = setup_test_data()

    Benchee.run(
      %{
        "validate_public_https" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.public_https)
        end,
        "validate_public_http" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.public_http)
        end,
        "reject_private_class_a" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.private_class_a)
        end,
        "reject_private_class_b" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.private_class_b)
        end,
        "reject_private_class_c" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.private_class_c)
        end,
        "reject_localhost" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.localhost)
        end,
        "reject_link_local" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.link_local)
        end,
        "reject_metadata_endpoint" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.metadata_endpoint)
        end,
        "batch_validate_mixed" => fn ->
          ContinuousMonitor.validate_webhook_urls(inputs.mixed_urls)
        end,
        "validate_with_path" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.url_with_path)
        end,
        "validate_with_query" => fn ->
          ContinuousMonitor.validate_webhook_url(inputs.url_with_query)
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/output/ssrf_protection_benchmark.html"}
      ]
    )
  end

  defp setup_test_data do
    %{
      public_https: "https://webhook.example.com/endpoint",
      public_http: "http://webhook.example.com/endpoint",
      private_class_a: "https://10.0.0.1/webhook",
      private_class_b: "https://172.16.0.1/webhook",
      private_class_c: "https://192.168.1.1/webhook",
      localhost: "https://127.0.0.1/webhook",
      link_local: "https://169.254.1.1/webhook",
      metadata_endpoint: "http://169.254.169.254/latest/meta-data/",
      url_with_path: "https://api.example.com/v1/webhooks/receive",
      url_with_query: "https://api.example.com/webhook?token=abc123&verify=true",
      mixed_urls: [
        "https://valid1.example.com/webhook",
        "https://10.0.0.1/webhook",
        "https://valid2.example.com/webhook",
        "https://192.168.1.1/webhook",
        "https://valid3.example.com/webhook"
      ]
    }
  end
end

# Run with: mix run apps/prismatic_perimeter/benchmarks/security/ssrf_protection_benchmark.exs
PrismaticPerimeter.Benchmarks.Security.SSRFProtectionBenchmark.run()
