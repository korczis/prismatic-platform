#!/usr/bin/env elixir

# Test script to check OpenAPI structure
Mix.start()
Mix.Task.run("app.start")

# Get the OpenAPI spec
spec = SparklineWeb.ApiSpec.spec()

IO.puts("=== OpenAPI Spec Analysis ===\n")

# Check billing paths
billing_paths =
  spec.paths
  |> Enum.filter(fn {path, _} -> String.contains?(path, "billing") end)
  |> Enum.map(fn {path, ops} ->
    methods = Map.keys(ops) |> Enum.reject(&(&1 == :__struct__))
    {path, methods}
  end)

IO.puts("Billing Endpoints Found:")

Enum.each(billing_paths, fn {path, methods} ->
  IO.puts("  #{path}: #{inspect(methods)}")
end)

IO.puts("\n=== Checking Target Endpoints ===")

# Target endpoints we need
targets = [
  {"/api/v1/billing/checkout", :post},
  {"/api/v1/billing/portal", :post},
  {"/api/v1/billing/subscription", :get},
  {"/api/v1/billing/usage", :get},
  {"/api/v1/billing/quota/{event_type}", :get}
]

Enum.each(targets, fn {path, method} ->
  case Map.get(spec.paths, path) do
    nil ->
      IO.puts("✗ #{String.upcase(to_string(method))} #{path} - NOT FOUND")

    ops ->
      if Map.has_key?(ops, method) do
        operation = Map.get(ops, method)

        # Check for request body
        request_info =
          case operation.request_body do
            nil -> "no request body"
            rb -> "request: #{inspect(rb.content["application/json"].schema)}"
          end

        # Check for responses
        response_info =
          case operation.responses do
            %{ok: resp} -> "response: #{inspect(resp.content["application/json"].schema)}"
            _ -> "response structure varies"
          end

        IO.puts("✓ #{String.upcase(to_string(method))} #{path}")
        IO.puts("    └─ #{request_info}")
        IO.puts("    └─ #{response_info}")
      else
        IO.puts("✗ #{String.upcase(to_string(method))} #{path} - Method not found")
      end
  end
end)

IO.puts("\n=== Checking Schemas ===")

# Check if schemas are defined
required_schemas = [
  "CheckoutSessionRequest",
  "CheckoutSessionResponse",
  "PortalSessionRequest",
  "PortalSessionResponse",
  "SubscriptionResponse",
  "UsageResponse",
  "QuotaResponse"
]

schemas = Map.keys(spec.components.schemas || %{})
IO.puts("Total schemas defined: #{length(schemas)}")

Enum.each(required_schemas, fn schema_name ->
  if schema_name in schemas do
    IO.puts("✓ #{schema_name}")
  else
    IO.puts("✗ #{schema_name} - NOT FOUND")
  end
end)
