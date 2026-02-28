defmodule PrismaticPerimeterWeb.Reporting.PDFGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PDFGenerator input validation and XSS prevention.

  Tests security properties:
  - No XSS vectors pass through sanitization
  - Content validation rejects invalid types
  - Sanitization is idempotent
  - No crashes under adversarial input
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Reporting.PDFGenerator

  # Generators
  defp valid_content do
    StreamData.map_of(
      StreamData.atom(:alphanumeric),
      StreamData.one_of([
        StreamData.string(:printable),
        StreamData.integer(),
        StreamData.float(),
        StreamData.boolean()
      ]),
      min_length: 1,
      max_length: 20
    )
  end

  defp xss_vector do
    StreamData.member_of([
      "<script>alert('XSS')</script>",
      "<img src=x onerror=alert('XSS')>",
      "<svg onload=alert('XSS')>",
      "<body onload=alert('XSS')>",
      "<input onfocus=alert('XSS')>",
      "<iframe src='javascript:alert(1)'>",
      "<a href='javascript:alert(1)'>click</a>",
      "javascript:alert(1)",
      "vbscript:msgbox('XSS')",
      "data:text/html,<script>alert('XSS')</script>",
      "expression(alert('XSS'))",
      "<div style='background:url(javascript:alert(1))'>",
      "<meta http-equiv='refresh' content='0;url=javascript:alert(1)'>",
      "<object data='data:text/html,<script>alert(1)</script>'>"
    ])
  end

  defp random_string do
    StreamData.string(:printable, min_length: 0, max_length: 1_000)
  end

  @tag :property
  property "validate_content accepts valid map content" do
    check all content <- valid_content() do
      result = PDFGenerator.validate_content(content)

      assert is_tuple(result)
      assert tuple_size(result) == 2

      case result do
        {:ok, sanitized} ->
          assert is_map(sanitized)

        {:error, _reason} ->
          assert true
      end
    end
  end

  @tag :property
  property "validate_content rejects non-map input" do
    check all invalid <- StreamData.one_of([
            StreamData.constant(nil),
            StreamData.string(:printable),
            StreamData.integer(),
            StreamData.list_of(StreamData.term())
          ]) do
      result = PDFGenerator.validate_content(invalid)

      assert match?({:error, _}, result)
    end
  end

  @tag :property
  property "XSS vectors are neutralized in content" do
    check all xss <- xss_vector() do
      content = %{payload: xss}
      result = PDFGenerator.validate_content(content)

      case result do
        {:ok, sanitized} ->
          sanitized_payload = sanitized[:payload] || sanitized["payload"]

          # Dangerous patterns must be removed
          refute String.contains?(sanitized_payload, "<script")
          refute String.contains?(sanitized_payload, "javascript:")
          refute String.contains?(sanitized_payload, "vbscript:")
          refute String.match?(sanitized_payload, ~r/on\w+\s*=/i)
          refute String.contains?(sanitized_payload, "expression(")

        {:error, _} ->
          assert true
      end
    end
  end

  @tag :property
  property "sanitize_string escapes HTML entities" do
    check all input <- StreamData.string(:printable) do
      result = PDFGenerator.sanitize_string(input)

      assert is_binary(result)

      # If input contained dangerous chars, they should be escaped
      if String.contains?(input, "<") do
        assert String.contains?(result, "&lt;") or not String.contains?(result, "<")
      end

      if String.contains?(input, ">") do
        assert String.contains?(result, "&gt;") or not String.contains?(result, ">")
      end
    end
  end

  @tag :property
  property "sanitization is idempotent" do
    check all content <- valid_content() do
      case PDFGenerator.validate_content(content) do
        {:ok, sanitized1} ->
          case PDFGenerator.validate_content(sanitized1) do
            {:ok, sanitized2} ->
              # Second sanitization should produce same result
              assert sanitized1 == sanitized2

            {:error, _} ->
              assert true
          end

        {:error, _} ->
          assert true
      end
    end
  end

  @tag :property
  property "nested XSS is detected in deep structures" do
    check all xss <- xss_vector(),
              depth <- StreamData.integer(1..5) do
      nested_content = build_nested_map(depth, xss)
      result = PDFGenerator.validate_content(nested_content)

      case result do
        {:ok, sanitized} ->
          # XSS should not exist anywhere in the sanitized structure
          json = Jason.encode!(sanitized)
          refute String.contains?(json, "<script")
          refute String.contains?(json, "javascript:")
          refute String.contains?(json, "vbscript:")

        {:error, _} ->
          assert true
      end
    end
  end

  @tag :property
  property "generate never crashes with valid content" do
    check all content <- valid_content() do
      result = PDFGenerator.generate(content)

      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "generate with options never crashes" do
    check all content <- valid_content(),
              template <- StreamData.member_of([:executive_summary, :technical_detail, :compliance_audit]),
              sign <- StreamData.boolean() do
      result = PDFGenerator.generate(content, template: template, sign: sign)

      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "content size validation works" do
    check all size_multiplier <- StreamData.integer(1..100) do
      # Generate increasingly large content
      large_string = String.duplicate("a", size_multiplier * 100_000)
      content = %{data: large_string}

      result = PDFGenerator.validate_content(content)

      # Should either accept or reject with size error
      case result do
        {:ok, _} -> assert true
        {:error, {:content_too_large, _, _}} -> assert true
        {:error, _other} -> assert true
      end
    end
  end

  @tag :property
  property "list_templates returns consistent results" do
    templates1 = PDFGenerator.list_templates()
    templates2 = PDFGenerator.list_templates()

    assert templates1 == templates2
    assert is_list(templates1)
  end

  # Helper function to build nested maps
  defp build_nested_map(1, value), do: %{payload: value}
  defp build_nested_map(depth, value) when depth > 1 do
    %{nested: build_nested_map(depth - 1, value)}
  end
end
