Mix.install([{:jason, "~> 1.4"}])

# Create sample directory
File.mkdir_p!("docs/reports/samples")

# Text-only sample
text_sample = %{
  "meta" => %{
    "deterministic" => true,
    "timestamp" => "2026-01-16T12:15:30.123456Z",
    "request_id" => "text-sample-001",
    "input_type" => "text",
    "processing_time_ms" => 8,
    "vision_analyzed" => false,
    "vision" => %{
      "status" => "skipped",
      "confidence" => nil,
      "provider" => nil,
      "duration_ms" => nil
    }
  },
  "analysis" => %{
    "decision" => "analyze_further",
    "confidence" => 0.75
  }
}

# Image sample
image_sample = %{
  "meta" => %{
    "deterministic" => true,
    "timestamp" => "2026-01-16T12:16:30.123456Z",
    "request_id" => "image-sample-001",
    "input_type" => "image",
    "processing_time_ms" => 250,
    "vision_analyzed" => true,
    "vision" => %{
      "status" => "completed",
      "confidence" => 0.95,
      "provider" => "anthropic",
      "duration_ms" => 240
    }
  },
  "analysis" => %{
    "decision" => "post",
    "confidence" => 0.85
  }
}

# Rejected image sample
rejected_sample = %{
  "meta" => %{
    "deterministic" => true,
    "timestamp" => "2026-01-16T12:17:30.123456Z",
    "request_id" => "rejected-sample-001",
    "input_type" => "text_with_rejected_image",
    "processing_time_ms" => 15,
    "vision_analyzed" => false,
    "vision" => %{
      "status" => "failed",
      "confidence" => nil,
      "provider" => "anthropic",
      "duration_ms" => 5
    },
    "warnings" => [
      %{
        "code" => "vision_failed",
        "message" => "Image processing failed - invalid URL"
      }
    ]
  },
  "analysis" => %{
    "decision" => "analyze_further",
    "confidence" => 0.65
  }
}

# Save samples
File.write!("docs/reports/samples/text_only_sample.json", Jason.encode!(text_sample, pretty: true))
File.write!("docs/reports/samples/image_sample.json", Jason.encode!(image_sample, pretty: true))
File.write!("docs/reports/samples/rejected_image_sample.json", Jason.encode!(rejected_sample, pretty: true))

IO.puts("✅ Sample files created in docs/reports/samples/")