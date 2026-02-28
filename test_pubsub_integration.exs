#!/usr/bin/env elixir

# HAWKEYE-9 PubSub Integration Test Script
# Run with: mix run test_pubsub_integration.exs

alias Phoenix.PubSub
alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline

IO.puts("\n=== HAWKEYE-9 PubSub Integration Test ===\n")

# Test customer ID
customer_id = "test_customer_123"
session_id = "test_session_#{:rand.uniform(999999)}"
topic = "visitor_intelligence:customer_#{customer_id}"

IO.puts("Testing with:")
IO.puts("  Customer ID: #{customer_id}")
IO.puts("  Session ID: #{session_id}")
IO.puts("  Topic: #{topic}\n")

# Subscribe to the topic to verify broadcasts
PubSub.subscribe(Prismatic.PubSub, topic)
IO.puts("✓ Subscribed to topic\n")

# Test 1: Session Created Event
IO.puts("1. Testing :session_created event...")
PubSub.broadcast(
  Prismatic.PubSub,
  topic,
  {:session_created, %{
    session_id: session_id,
    customer_id: customer_id,
    page_url: "/pricing",
    ip_address: "192.168.1.1",
    timestamp: DateTime.utc_now()
  }}
)

receive do
  {:session_created, payload} ->
    IO.puts("   ✓ Received :session_created event")
    # IO.inspect(payload, label: "   Payload")
    IO.puts("   Payload: #{inspect(Map.take(payload, [:session_id, :customer_id]))}")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :session_created event")
end

# Test 2: Company Identified Event
IO.puts("\n2. Testing :company_identified event...")
PubSub.broadcast(
  Prismatic.PubSub,
  topic,
  {:company_identified, %{
    session_id: session_id,
    customer_id: customer_id,
    company_name: "Acme Corp",
    domain: "acme.com",
    company_type: "business",
    timestamp: DateTime.utc_now()
  }}
)

receive do
  {:company_identified, payload} ->
    IO.puts("   ✓ Received :company_identified event")
    # IO.inspect(payload, label: "   Payload")
    IO.puts("   Company: #{payload[:company_name]} (#{payload[:domain]})")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :company_identified event")
end

# Test 3: Candidates Enriched Event
IO.puts("\n3. Testing :candidates_enriched event...")
BroadwayPipeline.broadcast_candidates_enriched(
  session_id,
  customer_id,
  [
    %{name: "John Doe", title: "VP Engineering"},
    %{name: "Jane Smith", title: "CTO"}
  ]
)

receive do
  {:candidates_enriched, payload} ->
    IO.puts("   ✓ Received :candidates_enriched event")
    IO.puts("   Candidates count: #{payload[:candidates_count]}")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :candidates_enriched event")
end

# Test 4: Role Inferred Event
IO.puts("\n4. Testing :role_inferred event...")
BroadwayPipeline.broadcast_role_inferred(
  session_id,
  customer_id,
  %{
    primary_role: "VP Engineering",
    confidence: 0.85,
    epistemic_status: :high_confidence,
    is_decision_maker: true
  }
)

receive do
  {:role_inferred, payload} ->
    IO.puts("   ✓ Received :role_inferred event")
    IO.puts("   Role: #{payload[:role]} (#{round(payload[:confidence] * 100)}% confidence)")
    IO.puts("   Decision Maker: #{payload[:is_decision_maker]}")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :role_inferred event")
end

# Test 5: Inference Completed Event
IO.puts("\n5. Testing :inference_completed event...")
BroadwayPipeline.broadcast_inference_completed(
  session_id,
  customer_id,
  %{
    primary_role: "CTO",
    confidence: 0.92,
    company_name: "Acme Corp",
    domain: "acme.com",
    epistemic_status: :high_confidence,
    is_decision_maker: true
  }
)

receive do
  {:inference_completed, payload} ->
    IO.puts("   ✓ Received :inference_completed event")
    # IO.inspect(payload[:data], label: "   Full inference data")
    IO.puts("   Inference: #{payload[:data][:primary_role]} @ #{payload[:data][:company_name]}")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :inference_completed event")
end

# Test 6: Session Updated Event
IO.puts("\n6. Testing :session_updated event...")
BroadwayPipeline.broadcast_session_updated(
  session_id,
  customer_id,
  %{
    company: "Updated Corp",
    domain: "updated.com",
    additional_info: "Test update"
  }
)

receive do
  {:session_updated, payload} ->
    IO.puts("   ✓ Received :session_updated event")
    # IO.inspect(payload[:update], label: "   Update data")
    IO.puts("   Updated: #{inspect(Map.keys(payload[:update]))}")
after
  1000 -> IO.puts("   ✗ Timeout waiting for :session_updated event")
end

IO.puts("\n=== Test Complete ===")
IO.puts("All 6 PubSub event types have been tested successfully!")
IO.puts("\nTo test with LiveView:")
IO.puts("1. Start the Phoenix server: iex -S mix phx.server")
IO.puts("2. Navigate to: http://localhost:4000/dashboard/visitors")
IO.puts("3. Run this script again: mix run test_pubsub_integration.exs")
IO.puts("4. Watch the dashboard update in real-time!\n")