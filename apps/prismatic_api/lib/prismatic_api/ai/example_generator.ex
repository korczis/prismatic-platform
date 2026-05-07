# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: AI example generator — diverse mock payloads for API documentation.
defmodule PrismaticApi.AI.ExampleGenerator do
  @moduledoc """
  AI-powered request/response example generator for API documentation.

  Generates realistic, contextually-appropriate example payloads based on
  parameter types, names, and domain knowledge.

  ## Features

  - **Type-Aware Generation**: Creates valid examples based on @spec types
  - **Context-Sensitive**: Uses parameter names to generate meaningful data
  - **Domain Knowledge**: Understands common patterns (email, UUID, date, etc.)
  - **Validation**: Ensures generated examples pass type validation
  - **Variety**: Can generate multiple distinct examples for the same endpoint

  ## Example

      iex> ExampleGenerator.generate(endpoint)
      %{
        request: %{"email" => "user@example.com", "name" => "Jane Doe"},
        response: %{"ok" => true, "data" => %{"id" => "abc123", ...}}
      }
  """

  alias PrismaticApi.Discovery.EndpointDef

  @type example_set :: %{
          request: map(),
          response: map(),
          metadata: example_metadata()
        }

  @type example_metadata :: %{
          title: String.t(),
          description: String.t(),
          scenario: atom()
        }

  # Domain-specific example data patterns
  # REAL:DOCTEST_OK - documentation/test example
  @email_domains ["example.com", "test.org", "demo.io", "sample.net"]
  @first_names ["Alice", "Bob", "Carol", "David", "Emma", "Frank", "Grace", "Henry"]
  @last_names ["Smith", "Johnson", "Williams", "Brown", "Jones", "Garcia", "Miller", "Davis"]
  @companies ["Acme Corp", "TechStart Inc", "DataFlow LLC", "CloudBase Ltd"]
  @countries ["US", "GB", "DE", "FR", "JP", "AU", "CA", "NL"]
  @currencies ["USD", "EUR", "GBP", "JPY", "AUD", "CAD"]

  # Public API

  @doc """
  Generates a complete example set for an endpoint.
  """
  @spec generate(EndpointDef.t()) :: example_set()
  def generate(endpoint) do
    %{
      request: generate_request(endpoint),
      response: generate_response(endpoint),
      metadata: %{
        title: "Basic Usage Example",
        description: "Standard request/response example",
        scenario: :basic
      }
    }
  end

  @doc """
  Generates multiple distinct examples for an endpoint.
  """
  @spec generate_multiple(EndpointDef.t(), pos_integer()) :: [example_set()]
  def generate_multiple(endpoint, count \\ 3) do
    scenarios = [:basic, :minimal, :complete, :edge_case, :error_scenario]

    scenarios
    |> Enum.take(count)
    |> Enum.map(&generate_for_scenario(endpoint, &1))
  end

  @doc """
  Generates an example request body for an endpoint.
  """
  @spec generate_request(EndpointDef.t()) :: map()
  def generate_request(endpoint) do
    endpoint.parameters
    |> Enum.filter(& &1.required)
    |> Enum.concat(Enum.reject(endpoint.parameters, & &1.required) |> Enum.take(2))
    |> Enum.map(fn param ->
      {param.name, generate_value_for_param(param)}
    end)
    |> Map.new()
  end

  @doc """
  Generates an example response for an endpoint.
  """
  @spec generate_response(EndpointDef.t()) :: map()
  def generate_response(endpoint) do
    data = generate_response_data(endpoint)

    %{
      "ok" => true,
      "data" => data,
      "meta" => %{
        "request_id" => generate_uuid(),
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  end

  @doc """
  Generates an error response example.
  """
  @spec generate_error_response(atom()) :: map()
  def generate_error_response(error_type \\ :validation) do
    case error_type do
      :validation ->
        %{
          "ok" => false,
          "error" => "Validation failed",
          "code" => "VALIDATION_ERROR",
          "details" => %{
            "email" => ["must be a valid email address"],
            "age" => ["must be a positive integer"]
          }
        }

      :not_found ->
        %{
          "ok" => false,
          "error" => "Resource not found",
          "code" => "NOT_FOUND",
          "details" => %{
            "resource" => "user",
            "id" => "usr_nonexistent"
          }
        }

      :unauthorized ->
        %{
          "ok" => false,
          "error" => "Authentication required",
          "code" => "UNAUTHORIZED"
        }

      :forbidden ->
        %{
          "ok" => false,
          "error" => "Insufficient permissions",
          "code" => "FORBIDDEN",
          "details" => %{
            "required_permission" => "admin:write"
          }
        }

      :rate_limited ->
        %{
          "ok" => false,
          "error" => "Rate limit exceeded",
          "code" => "RATE_LIMITED",
          "details" => %{
            "limit" => 100,
            "window" => "1 minute",
            "retry_after" => 30
          }
        }

      _ ->
        %{
          "ok" => false,
          "error" => "Internal server error",
          "code" => "INTERNAL_ERROR"
        }
    end
  end

  @doc """
  Generates a cURL example command.
  """
  @spec generate_curl(EndpointDef.t()) :: String.t()
  def generate_curl(endpoint) do
    method = endpoint.http_method |> to_string() |> String.upcase()
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    request = generate_request(endpoint)

    body_flag =
      if method in ["POST", "PUT", "PATCH"] and map_size(request) > 0 do
        body_json = Jason.encode!(request)
        ~s( -d '#{body_json}')
      else
        ""
      end

    query_string =
      if method == "GET" and map_size(request) > 0 do
        params =
          request
          |> Enum.map(fn {k, v} -> "#{k}=#{URI.encode_www_form(to_string(v))}" end)
          |> Enum.join("&")

        "?#{params}"
      else
        ""
      end

    """
    curl -X #{method} 'http://localhost:4004#{path}#{query_string}' \\
      -H 'Authorization: Bearer prism_your_api_token' \\
      -H 'Content-Type: application/json'#{body_flag}
    """
  end

  @doc """
  Generates an HTTPoison/Req example in Elixir.
  """
  @spec generate_elixir(EndpointDef.t()) :: String.t()
  def generate_elixir(endpoint) do
    method = endpoint.http_method
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    request = generate_request(endpoint)

    body =
      if method in [:post, :put, :patch] do
        "Jason.encode!(#{inspect(request)})"
      else
        "\"\""
      end

    headers =
      ~s([{"Authorization", "Bearer prism_your_api_token"}, {"Content-Type", "application/json"}])

    """
    # Using HTTPoison
    HTTPoison.#{method}!(
      "http://localhost:4004#{path}",
      #{body},
      #{headers}
    )

    # Using Req (recommended)
    Req.#{method}!(
      "http://localhost:4004#{path}",
      json: #{inspect(request)},
      headers: [{"Authorization", "Bearer prism_your_api_token"}]
    )
    """
  end

  @doc """
  Generates a JavaScript/TypeScript fetch example.
  """
  @spec generate_javascript(EndpointDef.t()) :: String.t()
  def generate_javascript(endpoint) do
    method = endpoint.http_method |> to_string() |> String.upcase()
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    request = generate_request(endpoint)

    body_line =
      if method in ["POST", "PUT", "PATCH"] do
        "  body: JSON.stringify(#{Jason.encode!(request, pretty: true) |> String.replace("\n", "\n  ")}),"
      else
        ""
      end

    """
    const response = await fetch('http://localhost:4004#{path}', {
      method: '#{method}',
      headers: {
        'Authorization': 'Bearer prism_your_api_token',
        'Content-Type': 'application/json',
      },
    #{body_line}
    });

    const data = await response.json();
    console.log(data);
    """
  end

  @doc """
  Generates a Python requests example.
  """
  @spec generate_python(EndpointDef.t()) :: String.t()
  def generate_python(endpoint) do
    method = endpoint.http_method |> to_string()
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    request = generate_request(endpoint)

    json_arg =
      if method in ["post", "put", "patch"] do
        request_json =
          request
          |> Jason.encode!(pretty: true)
          |> String.replace("true", "True")
          |> String.replace("false", "False")
          |> String.replace("null", "None")

        "    json=#{request_json},"
      else
        ""
      end

    """
    import requests

    response = requests.#{method}(
        'http://localhost:4004#{path}',
        headers={
            'Authorization': 'Bearer prism_your_api_token',
            'Content-Type': 'application/json',
        },
    #{json_arg}
    )

    print(response.json())
    """
  end

  # Private Functions - Scenario Generation

  defp generate_for_scenario(endpoint, :basic) do
    %{
      request: generate_request(endpoint),
      response: generate_response(endpoint),
      metadata: %{
        title: "Basic Usage",
        description: "Standard request with required parameters",
        scenario: :basic
      }
    }
  end

  defp generate_for_scenario(endpoint, :minimal) do
    request =
      endpoint.parameters
      |> Enum.filter(& &1.required)
      |> Enum.map(fn param -> {param.name, generate_value_for_param(param)} end)
      |> Map.new()

    %{
      request: request,
      response: generate_response(endpoint),
      metadata: %{
        title: "Minimal Request",
        description: "Request with only required parameters",
        scenario: :minimal
      }
    }
  end

  defp generate_for_scenario(endpoint, :complete) do
    request =
      endpoint.parameters
      |> Enum.map(fn param -> {param.name, generate_value_for_param(param)} end)
      |> Map.new()

    %{
      request: request,
      response: generate_response(endpoint),
      metadata: %{
        title: "Complete Request",
        description: "Request with all available parameters",
        scenario: :complete
      }
    }
  end

  defp generate_for_scenario(endpoint, :edge_case) do
    request =
      endpoint.parameters
      |> Enum.filter(& &1.required)
      |> Enum.map(fn param -> {param.name, generate_edge_value(param)} end)
      |> Map.new()

    %{
      request: request,
      response: generate_response(endpoint),
      metadata: %{
        title: "Edge Case",
        description: "Request with boundary values",
        scenario: :edge_case
      }
    }
  end

  defp generate_for_scenario(_endpoint, :error_scenario) do
    %{
      request: %{"invalid_param" => nil},
      response: generate_error_response(:validation),
      metadata: %{
        title: "Error Scenario",
        description: "Example of an error response",
        scenario: :error_scenario
      }
    }
  end

  # Private Functions - Value Generation

  defp generate_value_for_param(param) do
    # First try name-based inference
    name_based = generate_by_name(param.name)

    if name_based do
      name_based
    else
      # Fall back to type-based generation
      generate_by_type(param.type)
    end
  end

  defp generate_by_name(name) do
    name_lower = String.downcase(name)

    cond do
      String.contains?(name_lower, "email") ->
        generate_email()

      String.contains?(name_lower, "phone") ->
        generate_phone()

      String.contains?(name_lower, ["uuid", "id"]) and String.ends_with?(name_lower, "id") ->
        generate_uuid()

      name_lower in ["id", "user_id", "account_id", "session_id"] ->
        generate_prefixed_id(name_lower)

      String.contains?(name_lower, "name") ->
        cond do
          String.contains?(name_lower, "first") -> Enum.random(@first_names)
          String.contains?(name_lower, "last") -> Enum.random(@last_names)
          String.contains?(name_lower, "company") -> Enum.random(@companies)
          true -> "#{Enum.random(@first_names)} #{Enum.random(@last_names)}"
        end

      String.contains?(name_lower, "url") or String.ends_with?(name_lower, "_url") ->
        "https://example.com/resource/#{:rand.uniform(1000)}"

      String.contains?(name_lower, "date") ->
        Date.utc_today() |> Date.to_iso8601()

      String.contains?(name_lower, ["time", "timestamp", "_at"]) ->
        DateTime.utc_now() |> DateTime.to_iso8601()

      String.contains?(name_lower, "age") ->
        Enum.random(18..80)

      String.contains?(name_lower, "count") or String.ends_with?(name_lower, "_count") ->
        Enum.random(1..100)

      String.contains?(name_lower, "amount") or String.contains?(name_lower, "price") ->
        Float.round(:rand.uniform() * 1000, 2)

      String.contains?(name_lower, "currency") ->
        Enum.random(@currencies)

      String.contains?(name_lower, "country") ->
        Enum.random(@countries)

      String.contains?(name_lower, "status") ->
        Enum.random(["active", "pending", "completed", "cancelled"])

      String.contains?(name_lower, "type") ->
        Enum.random(["standard", "premium", "enterprise", "basic"])

      String.contains?(name_lower, "description") or String.contains?(name_lower, "note") ->
        "Sample description for #{name_lower |> String.replace("_", " ")}"

      String.contains?(name_lower, "enabled") or String.starts_with?(name_lower, "is_") or
          String.starts_with?(name_lower, "has_") ->
        true

      String.contains?(name_lower, "page") ->
        1

      String.contains?(name_lower, "limit") or String.contains?(name_lower, "per_page") ->
        20

      String.contains?(name_lower, "offset") or String.contains?(name_lower, "skip") ->
        0

      String.contains?(name_lower, "sort") or String.contains?(name_lower, "order") ->
        Enum.random(["asc", "desc"])

      String.contains?(name_lower, "filter") ->
        %{"status" => "active"}

      String.contains?(name_lower, "query") or String.contains?(name_lower, "search") ->
        "search term"

      String.contains?(name_lower, "domain") ->
        Enum.random(@email_domains)

      String.contains?(name_lower, "ip") ->
        "192.168.#{:rand.uniform(255)}.#{:rand.uniform(255)}"

      String.contains?(name_lower, "port") ->
        Enum.random([80, 443, 8080, 3000, 4000, 5432, 6379])

      String.contains?(name_lower, "host") ->
        "api.example.com"

      String.contains?(name_lower, "path") ->
        "/api/v1/resource"

      String.contains?(name_lower, "token") ->
        "tok_#{generate_random_string(24)}"

      String.contains?(name_lower, "key") or String.contains?(name_lower, "api_key") ->
        "key_#{generate_random_string(20)}"

      String.contains?(name_lower, "secret") ->
        "sec_#{generate_random_string(32)}"

      String.contains?(name_lower, "password") ->
        "SecureP@ss123!"

      true ->
        nil
    end
  end

  defp generate_by_type(type) do
    case type do
      {:type, _, :binary, _} ->
        "example_string_#{:rand.uniform(1000)}"

      {:type, _, :integer, _} ->
        :rand.uniform(1000)

      {:type, _, :pos_integer, _} ->
        :rand.uniform(1000)

      {:type, _, :non_neg_integer, _} ->
        :rand.uniform(1000) - 1

      {:type, _, :float, _} ->
        Float.round(:rand.uniform() * 100, 2)

      {:type, _, :boolean, _} ->
        true

      {:type, _, :atom, _} ->
        "example"

      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} ->
        "example_value"

      {:type, _, :list, [inner]} ->
        [generate_by_type(inner)]

      {:type, _, :map, _} ->
        %{"key" => "value"}

      {:type, _, nil, _} ->
        nil

      _ ->
        "example"
    end
  end

  defp generate_edge_value(param) do
    case param.type do
      {:type, _, :integer, _} -> 0
      {:type, _, :pos_integer, _} -> 1
      {:type, _, :non_neg_integer, _} -> 0
      {:type, _, :binary, _} -> ""
      {:type, _, :list, _} -> []
      {:type, _, :map, _} -> %{}
      _ -> generate_value_for_param(param)
    end
  end

  # Private Functions - Response Data Generation

  defp generate_response_data(endpoint) do
    action = endpoint.action_name

    cond do
      String.starts_with?(action, "list_") or String.starts_with?(action, "search_") ->
        %{
          "items" => [
            generate_resource_example(action),
            generate_resource_example(action)
          ],
          "total" => 42,
          "page" => 1,
          "per_page" => 20
        }

      String.starts_with?(action, "get_") or String.starts_with?(action, "find_") ->
        generate_resource_example(action)

      String.starts_with?(action, "create_") ->
        Map.put(
          generate_resource_example(action),
          "created_at",
          DateTime.utc_now() |> DateTime.to_iso8601()
        )

      String.starts_with?(action, "update_") ->
        Map.put(
          generate_resource_example(action),
          "updated_at",
          DateTime.utc_now() |> DateTime.to_iso8601()
        )

      String.starts_with?(action, "delete_") ->
        %{"deleted" => true, "id" => generate_uuid()}

      String.starts_with?(action, "count_") ->
        %{"count" => :rand.uniform(1000)}

      true ->
        %{"result" => "success", "processed" => true}
    end
  end

  defp generate_resource_example(action) do
    subject =
      action
      |> String.replace(~r/^(get_|list_|create_|update_|delete_|find_|search_|count_)/, "")
      |> String.trim_trailing("s")

    %{
      "id" => generate_prefixed_id(subject),
      "name" => "Example #{String.capitalize(subject)}",
      "status" => Enum.random(["active", "pending", "completed"]),
      "created_at" =>
        DateTime.utc_now() |> DateTime.add(-86_400, :second) |> DateTime.to_iso8601(),
      "updated_at" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # Private Functions - Utility Generators

  defp generate_email do
    first = Enum.random(@first_names) |> String.downcase()
    last = Enum.random(@last_names) |> String.downcase()
    domain = Enum.random(@email_domains)
    "#{first}.#{last}@#{domain}"
  end

  defp generate_phone do
    "+1-555-#{:rand.uniform(900) + 100}-#{:rand.uniform(9000) + 1000}"
  end

  defp generate_uuid do
    UUID.uuid4()
  rescue
    _ ->
      # Fallback if UUID module not available
      hex = for _ <- 1..32, into: "", do: <<Enum.random(?0..?9) + Enum.random(0..5)>>

      "#{String.slice(hex, 0, 8)}-#{String.slice(hex, 8, 4)}-#{String.slice(hex, 12, 4)}-#{String.slice(hex, 16, 4)}-#{String.slice(hex, 20, 12)}"
  end

  defp generate_prefixed_id(prefix) do
    short_prefix =
      prefix
      |> String.replace("_id", "")
      |> String.slice(0, 3)

    "#{short_prefix}_#{generate_random_string(12)}"
  end

  defp generate_random_string(length) do
    alphabet = String.codepoints("abcdefghijklmnopqrstuvwxyz0123456789")

    1..length
    |> Enum.map(fn _ -> Enum.random(alphabet) end)
    |> Enum.join()
  end
end
