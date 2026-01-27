defmodule PrismaticPerimeter.Benchmarks.Security.PDFGeneratorBenchmark do
  @moduledoc """
  Performance benchmarks for PDFGenerator security features.

  Performance Targets:
  - validate_content: < 1ms p95 for small, < 10ms p95 for large
  - sanitize_string: < 0.1ms p95
  - XSS detection: < 5ms p95
  """

  alias PrismaticPerimeter.Reporting.PDFGenerator

  def run do
    inputs = setup_test_data()

    Benchee.run(
      %{
        "validate_content_small" => fn ->
          PDFGenerator.validate_content(inputs.small_content)
        end,
        "validate_content_medium" => fn ->
          PDFGenerator.validate_content(inputs.medium_content)
        end,
        "validate_content_large" => fn ->
          PDFGenerator.validate_content(inputs.large_content)
        end,
        "validate_content_nested" => fn ->
          PDFGenerator.validate_content(inputs.nested_content)
        end,
        "sanitize_string_clean" => fn ->
          PDFGenerator.sanitize_string(inputs.clean_string)
        end,
        "sanitize_string_html" => fn ->
          PDFGenerator.sanitize_string(inputs.html_string)
        end,
        "sanitize_string_xss" => fn ->
          PDFGenerator.sanitize_string(inputs.xss_string)
        end,
        "sanitize_string_long" => fn ->
          PDFGenerator.sanitize_string(inputs.long_string)
        end,
        "validate_xss_vectors" => fn ->
          Enum.each(inputs.xss_vectors, fn vector ->
            PDFGenerator.validate_content(%{payload: vector})
          end)
        end,
        "list_templates" => fn ->
          PDFGenerator.list_templates()
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/output/pdf_generator_benchmark.html"}
      ]
    )
  end

  defp setup_test_data do
    %{
      small_content: %{title: "Report", score: 85},
      medium_content: generate_content(50),
      large_content: generate_content(500),
      nested_content: generate_nested_content(5),
      clean_string: "This is a clean string with no special characters",
      html_string: "<div class='test'>Some <b>HTML</b> content &amp; entities</div>",
      xss_string: "<script>alert('XSS')</script><img src=x onerror=alert(1)>",
      long_string: String.duplicate("Lorem ipsum dolor sit amet. ", 1000),
      xss_vectors: [
        "<script>alert('XSS')</script>",
        "<img src=x onerror=alert('XSS')>",
        "<svg onload=alert('XSS')>",
        "javascript:alert(1)",
        "vbscript:msgbox('XSS')",
        "data:text/html,<script>alert('XSS')</script>",
        "expression(alert('XSS'))",
        "<iframe src='javascript:alert(1)'>"
      ]
    }
  end

  defp generate_content(field_count) do
    1..field_count
    |> Enum.map(fn i -> {String.to_atom("field_#{i}"), "value_#{i}"} end)
    |> Map.new()
  end

  defp generate_nested_content(depth) when depth <= 1 do
    %{value: "leaf", xss: "<script>test</script>"}
  end

  defp generate_nested_content(depth) do
    %{
      level: depth,
      nested: generate_nested_content(depth - 1),
      data: %{score: depth * 10, label: "Level #{depth}"}
    }
  end
end

# Run with: mix run apps/prismatic_perimeter/benchmarks/security/pdf_generator_benchmark.exs
PrismaticPerimeter.Benchmarks.Security.PDFGeneratorBenchmark.run()
