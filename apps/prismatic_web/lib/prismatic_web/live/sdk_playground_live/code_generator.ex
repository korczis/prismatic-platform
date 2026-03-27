# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.SdkPlaygroundLive.CodeGenerator do
  @moduledoc """
  Multi-language code generation for SDK examples.

  Generates type-safe, idiomatic code examples in TypeScript, Python, Elixir, and Go
  based on API endpoint definitions and request parameters.
  """

  alias PrismaticWeb.SdkPlaygroundLive.ApiClient

  @type endpoint :: ApiClient.endpoint()
  @type auth_config :: ApiClient.auth_config()

  @doc """
  Generates code example for the specified language.
  """
  @spec generate(String.t(), endpoint(), map(), auth_config()) :: String.t()
  def generate(language, endpoint, params, auth_config) do
    case language do
      "typescript" -> generate_typescript(endpoint, params, auth_config)
      "javascript" -> generate_javascript(endpoint, params, auth_config)
      "python" -> generate_python(endpoint, params, auth_config)
      "elixir" -> generate_elixir(endpoint, params, auth_config)
      "go" -> generate_go(endpoint, params, auth_config)
      "curl" -> generate_curl(endpoint, params, auth_config)
      _ -> "// Unsupported language: #{language}"
    end
  end

  # TypeScript Code Generation

  @spec generate_typescript(endpoint(), map(), auth_config()) :: String.t()
  defp generate_typescript(endpoint, params, auth_config) do
    """
    import { PrismaticClient } from '@prismatic/sdk';

    // Initialize client with configuration
    const client = new PrismaticClient({
    #{generate_typescript_auth_config(auth_config)}
      baseURL: 'http://localhost:4004/api/v1',
      timeout: 30000,
      retries: 3
    });

    #{generate_typescript_types(endpoint, params)}

    async function main() {
      try {
    #{generate_typescript_request(endpoint, params)}

        console.log('Response:', result);

        // Type-safe access to response data
        if (result.ok) {
          console.log('Success:', result.data);
        } else {
          console.error('Error:', result.error);
        }
      } catch (error) {
        console.error('Request failed:', error);

        // Handle specific error types
        if (error instanceof PrismaticSDKError) {
          console.error('SDK Error:', error.message);
          console.error('Status Code:', error.statusCode);
        }
      }
    }

    main().catch(console.error);
    """
  end

  @spec generate_typescript_auth_config(auth_config()) :: String.t()
  defp generate_typescript_auth_config(%{method: :bearer, token: token}) when token != "" do
    "  auth: {\n    type: 'bearer',\n    token: '#{token}'\n  },\n"
  end

  defp generate_typescript_auth_config(%{method: :api_key, api_key: api_key}) when api_key != "" do
    "  auth: {\n    type: 'apiKey',\n    apiKey: '#{api_key}'\n  },\n"
  end

  defp generate_typescript_auth_config(_), do: "  // No authentication configured\n"

  @spec generate_typescript_types(endpoint(), map()) :: String.t()
  defp generate_typescript_types(endpoint, _params) do
    param_types = generate_typescript_param_types(endpoint.parameters)
    response_type = generate_typescript_response_type(endpoint)

    """
    // Request parameters interface
    interface #{capitalize_path_name(endpoint.path)}Params {
    #{param_types}
    }

    // Response type definition
    #{response_type}
    """
  end

  @spec generate_typescript_param_types(list()) :: String.t()
  defp generate_typescript_param_types(parameters) do
    Enum.map_join(parameters, "\n", fn param ->
      required_marker = if Map.get(param, "required", false), do: "", else: "?"
      type = typescript_type_mapping(Map.get(param, "type", "string"))
      description = Map.get(param, "description", "")

      comment = if description == "", do: "", else: "  /** #{description} */\n"

      "#{comment}  #{param["name"]}#{required_marker}: #{type};"
    end)
  end

  @spec generate_typescript_response_type(endpoint()) :: String.t()
  defp generate_typescript_response_type(endpoint) do
    success_response = Map.get(endpoint.responses, "200", %{})
    description = Map.get(success_response, "description", "")

    """
    type #{capitalize_path_name(endpoint.path)}Response = {
      ok: true;
      data: unknown; // #{description}
    } | {
      ok: false;
      error: string;
    };
    """
  end

  @spec generate_typescript_request(endpoint(), map()) :: String.t()
  defp generate_typescript_request(endpoint, params) do
    method_name = String.downcase(endpoint.method)
    params_obj = format_typescript_params(params)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        "        const result = await client.#{method_name}(\n          '#{endpoint.path}',\n          #{params_obj}\n        );"

      method when method in ["POST", "PUT", "PATCH"] ->
        "        const result = await client.#{method_name}(\n          '#{endpoint.path}',\n          #{params_obj}\n        );"

      _ ->
        "        // Unsupported HTTP method: #{endpoint.method}"
    end
  end

  @spec format_typescript_params(map()) :: String.t()
  defp format_typescript_params(params) when params == %{}, do: "{}"

  defp format_typescript_params(params) do
    formatted_params =
      Enum.map_join(params, ",\n", fn {key, value} -> "            #{key}: #{format_typescript_value(value)}" end)

    "{\n#{formatted_params}\n          }"
  end

  @spec format_typescript_value(term()) :: String.t()
  defp format_typescript_value(value) when is_binary(value), do: "\"#{value}\""
  defp format_typescript_value(value) when is_number(value), do: to_string(value)
  defp format_typescript_value(value) when is_boolean(value), do: to_string(value)
  defp format_typescript_value(value) when is_list(value), do: Jason.encode!(value)
  defp format_typescript_value(value) when is_map(value), do: Jason.encode!(value)
  defp format_typescript_value(_), do: "null"

  @spec typescript_type_mapping(String.t()) :: String.t()
  defp typescript_type_mapping("string"), do: "string"
  defp typescript_type_mapping("integer"), do: "number"
  defp typescript_type_mapping("number"), do: "number"
  defp typescript_type_mapping("boolean"), do: "boolean"
  defp typescript_type_mapping("array"), do: "unknown[]"
  defp typescript_type_mapping("object"), do: "Record<string, unknown>"
  defp typescript_type_mapping(_), do: "unknown"

  # JavaScript Code Generation (simplified TypeScript without types)

  @spec generate_javascript(endpoint(), map(), auth_config()) :: String.t()
  defp generate_javascript(endpoint, params, auth_config) do
    """
    const { PrismaticClient } = require('@prismatic/sdk');

    // Initialize client with configuration
    const client = new PrismaticClient({
    #{generate_javascript_auth_config(auth_config)}
      baseURL: 'http://localhost:4004/api/v1',
      timeout: 30000,
      retries: 3
    });

    async function main() {
      try {
    #{generate_javascript_request(endpoint, params)}

        console.log('Response:', result);

        if (result.ok) {
          console.log('Success:', result.data);
        } else {
          console.error('Error:', result.error);
        }
      } catch (error) {
        console.error('Request failed:', error);
      }
    }

    main().catch(console.error);
    """
  end

  @spec generate_javascript_auth_config(auth_config()) :: String.t()
  defp generate_javascript_auth_config(auth_config) do
    generate_typescript_auth_config(auth_config)
  end

  @spec generate_javascript_request(endpoint(), map()) :: String.t()
  defp generate_javascript_request(endpoint, params) do
    generate_typescript_request(endpoint, params)
  end

  # Python Code Generation

  @spec generate_python(endpoint(), map(), auth_config()) :: String.t()
  defp generate_python(endpoint, params, auth_config) do
    """
    import asyncio
    from typing import Dict, Any, Optional, Union
    from prismatic_sdk import PrismaticClient, PrismaticSDKError

    async def main() -> None:
        \"\"\"Main function demonstrating Prismatic API usage.\"\"\"

        # Initialize client with configuration
        client = PrismaticClient(
    #{generate_python_auth_config(auth_config)}
            base_url='http://localhost:4004/api/v1',
            timeout=30.0,
            max_retries=3
        )

        try:
    #{generate_python_request(endpoint, params)}

            print(f"Response: {result}")

            # Type-safe response handling
            if result.get('ok'):
                print(f"Success: {result['data']}")
            else:
                print(f"Error: {result['error']}")

        except PrismaticSDKError as e:
            print(f"SDK Error: {e.message}")
            print(f"Status Code: {e.status_code}")

        except Exception as e:
            print(f"Unexpected error: {e}")

        finally:
            await client.close()

    if __name__ == "__main__":
        asyncio.run(main())
    """
  end

  @spec generate_python_auth_config(auth_config()) :: String.t()
  defp generate_python_auth_config(%{method: :bearer, token: token}) when token != "" do
    "        auth_token='#{token}',\n"
  end

  defp generate_python_auth_config(%{method: :api_key, api_key: api_key}) when api_key != "" do
    "        api_key='#{api_key}',\n"
  end

  defp generate_python_auth_config(_), do: "        # No authentication configured\n"

  @spec generate_python_request(endpoint(), map()) :: String.t()
  defp generate_python_request(endpoint, params) do
    method_name = String.downcase(endpoint.method)
    params_dict = format_python_params(params)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        "            result = await client.#{method_name}(\n                '#{endpoint.path}',\n                params=#{params_dict}\n            )"

      method when method in ["POST", "PUT", "PATCH"] ->
        "            result = await client.#{method_name}(\n                '#{endpoint.path}',\n                data=#{params_dict}\n            )"

      _ ->
        "            # Unsupported HTTP method: #{endpoint.method}"
    end
  end

  @spec format_python_params(map()) :: String.t()
  defp format_python_params(params) when params == %{}, do: "{}"

  defp format_python_params(params) do
    formatted_params =
      Enum.map_join(params, ",\n", fn {key, value} -> "                '#{key}': #{format_python_value(value)}" end)

    "{\n#{formatted_params}\n            }"
  end

  @spec format_python_value(term()) :: String.t()
  defp format_python_value(value) when is_binary(value), do: "'#{value}'"
  defp format_python_value(value) when is_number(value), do: to_string(value)

  defp format_python_value(value) when is_boolean(value) do
    if value, do: "True", else: "False"
  end

  defp format_python_value(value) when is_list(value), do: Jason.encode!(value)
  defp format_python_value(value) when is_map(value), do: Jason.encode!(value)
  defp format_python_value(nil), do: "None"
  defp format_python_value(_), do: "None"

  # Elixir Code Generation

  @spec generate_elixir(endpoint(), map(), auth_config()) :: String.t()
  defp generate_elixir(endpoint, params, auth_config) do
    """
    defmodule PrismaticApiExample do
      @moduledoc \"\"\"
      Example usage of the Prismatic SDK for Elixir.
      \"\"\"

      require Logger
      alias PrismaticSDK.Client

      @doc \"\"\"
      Main function demonstrating API usage.
      \"\"\"
      @spec run() :: {:ok, term()} | {:error, term()}
      def run do
        # Start the SDK client GenServer
        client_config = [
    #{generate_elixir_auth_config(auth_config)}
          base_url: "http://localhost:4004/api/v1",
          timeout: 30_000,
          max_retries: 3,
          name: __MODULE__.Client
        ]

        case Client.start_link(client_config) do
          {:ok, pid} ->
            try do
    #{generate_elixir_request(endpoint, params)}
            after
              GenServer.stop(pid)
            end

          {:error, reason} ->
            Logger.error("Failed to start Prismatic SDK client", reason: reason)
            {:error, reason}
        end
      end

      @doc \"\"\"
      Handle successful responses.
      \"\"\"
      @spec handle_response({:ok, map()} | {:error, term()}) :: :ok
      defp handle_response({:ok, %{"ok" => true, "data" => data}}) do
        Logger.info("Request successful", data: data)
        IO.inspect(data, label: "Response Data")
      end

      defp handle_response({:ok, %{"ok" => false, "error" => error}}) do
        Logger.error("API returned error", error: error)
        IO.puts("Error: " <> inspect(error))
      end

      defp handle_response({:error, reason}) do
        Logger.error("Request failed", reason: reason)
        IO.puts("Request failed: " <> inspect(reason))
      end
    end

    # Run the example
    PrismaticApiExample.run()
    """
  end

  @spec generate_elixir_auth_config(auth_config()) :: String.t()
  defp generate_elixir_auth_config(%{method: :bearer, token: token}) when token != "" do
    "      auth_token: \"#{token}\",\n"
  end

  defp generate_elixir_auth_config(%{method: :api_key, api_key: api_key}) when api_key != "" do
    "      api_key: \"#{api_key}\",\n"
  end

  defp generate_elixir_auth_config(_), do: "      # No authentication configured\n"

  @spec generate_elixir_request(endpoint(), map()) :: String.t()
  defp generate_elixir_request(endpoint, params) do
    method_atom =
      case String.downcase(endpoint.method) do
        "get" -> :get
        "post" -> :post
        "put" -> :put
        "patch" -> :patch
        "delete" -> :delete
        other -> String.to_existing_atom(other)
      end

    params_map = format_elixir_params(params)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        """
              result = Client.request(pid, :#{method_atom}, "#{endpoint.path}", #{params_map})
              handle_response(result)
        """

      method when method in ["POST", "PUT", "PATCH"] ->
        """
              result = Client.request(pid, :#{method_atom}, "#{endpoint.path}", #{params_map})
              handle_response(result)
        """

      _ ->
        "              # Unsupported HTTP method: #{endpoint.method}"
    end
  end

  @spec format_elixir_params(map()) :: String.t()
  defp format_elixir_params(params) when params == %{}, do: "%{}"

  defp format_elixir_params(params) do
    formatted_params =
      Enum.map_join(params, ",\n", fn {key, value} -> "        #{inspect(key)} => #{inspect(value)}" end)

    "%{\n#{formatted_params}\n      }"
  end

  # Go Code Generation

  @spec generate_go(endpoint(), map(), auth_config()) :: String.t()
  defp generate_go(endpoint, params, auth_config) do
    """
    package main

    import (
    	"context"
    	"fmt"
    	"log"
    	"time"

    	"github.com/prismatic/go-sdk"
    )

    func main() {
    	// Initialize client with configuration
    	client := prismatic.NewClient(&prismatic.Config{
    #{generate_go_auth_config(auth_config)}
    		BaseURL:    "http://localhost:4004/api/v1",
    		Timeout:    30 * time.Second,
    		MaxRetries: 3,
    	})

    	// Create context with timeout
    	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
    	defer cancel()

    	// Execute request
    #{generate_go_request(endpoint, params)}

    	if err != nil {
    		log.Printf("Request failed: %v", err)
    		return
    	}

    	// Handle response
    	fmt.Printf("Response: %+v\\n", result)

    	if result.OK {
    		fmt.Printf("Success: %+v\\n", result.Data)
    	} else {
    		fmt.Printf("Error: %s\\n", result.Error)
    	}
    }
    """
  end

  @spec generate_go_auth_config(auth_config()) :: String.t()
  defp generate_go_auth_config(%{method: :bearer, token: token}) when token != "" do
    "		AuthToken:  \"#{token}\",\n"
  end

  defp generate_go_auth_config(%{method: :api_key, api_key: api_key}) when api_key != "" do
    "		APIKey:     \"#{api_key}\",\n"
  end

  defp generate_go_auth_config(_), do: "		// No authentication configured\n"

  @spec generate_go_request(endpoint(), map()) :: String.t()
  defp generate_go_request(endpoint, params) do
    method_func =
      case endpoint.method do
        "GET" -> "Get"
        "POST" -> "Post"
        "PUT" -> "Put"
        "PATCH" -> "Patch"
        "DELETE" -> "Delete"
        _ -> "Request"
      end

    params_struct = format_go_params(params)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        "	result, err := client.#{method_func}(ctx, \"#{endpoint.path}\", #{params_struct})"

      method when method in ["POST", "PUT", "PATCH"] ->
        "	result, err := client.#{method_func}(ctx, \"#{endpoint.path}\", #{params_struct})"

      _ ->
        "	// Unsupported HTTP method: #{endpoint.method}"
    end
  end

  @spec format_go_params(map()) :: String.t()
  defp format_go_params(params) when params == %{}, do: "nil"

  defp format_go_params(params) do
    formatted_params =
      Enum.map_join(params, "\n", fn {key, value} -> "\t\t\"#{key}\": #{format_go_value(value)}," end)

    "map[string]interface{}{\n#{formatted_params}\n\t}"
  end

  @spec format_go_value(term()) :: String.t()
  defp format_go_value(value) when is_binary(value), do: "\"#{value}\""
  defp format_go_value(value) when is_number(value), do: to_string(value)
  defp format_go_value(value) when is_boolean(value), do: to_string(value)
  defp format_go_value(value) when is_list(value), do: Jason.encode!(value)
  defp format_go_value(value) when is_map(value), do: Jason.encode!(value)
  defp format_go_value(nil), do: "nil"
  defp format_go_value(_), do: "nil"

  # cURL Code Generation

  @spec generate_curl(endpoint(), map(), auth_config()) :: String.t()
  defp generate_curl(endpoint, params, auth_config) do
    auth_header = generate_curl_auth_header(auth_config)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        query_params = format_curl_query_params(params)
        url = if query_params == "", do: "#{endpoint.path}", else: "#{endpoint.path}?#{query_params}"

        """
        #!/bin/bash

        # #{endpoint.description}
        curl -X #{endpoint.method} \\
          "http://localhost:4004/api/v1#{url}" \\#{auth_header}
          -H "Content-Type: application/json" \\
          -H "Accept: application/json" \\
          -H "User-Agent: Prismatic-SDK-Playground/1.0" \\
          --max-time 30 \\
          --retry 3 \\
          --retry-delay 1 \\
          --retry-max-time 60
        """

      method when method in ["POST", "PUT", "PATCH"] ->
        json_data = if params == %{}, do: "{}", else: Jason.encode!(params, pretty: true)

        """
        #!/bin/bash

        # #{endpoint.description}
        curl -X #{endpoint.method} \\
          "http://localhost:4004/api/v1#{endpoint.path}" \\#{auth_header}
          -H "Content-Type: application/json" \\
          -H "Accept: application/json" \\
          -H "User-Agent: Prismatic-SDK-Playground/1.0" \\
          -d '#{json_data}' \\
          --max-time 30 \\
          --retry 3 \\
          --retry-delay 1 \\
          --retry-max-time 60
        """

      _ ->
        "# Unsupported HTTP method: #{endpoint.method}"
    end
  end

  @spec generate_curl_auth_header(auth_config()) :: String.t()
  defp generate_curl_auth_header(%{method: :bearer, token: token}) when token != "" do
    "\n  -H \"Authorization: Bearer #{token}\" \\"
  end

  defp generate_curl_auth_header(%{method: :api_key, api_key: api_key}) when api_key != "" do
    "\n  -H \"X-API-Key: #{api_key}\" \\"
  end

  defp generate_curl_auth_header(_), do: ""

  @spec format_curl_query_params(map()) :: String.t()
  defp format_curl_query_params(params) when params == %{}, do: ""

  defp format_curl_query_params(params) do
    Enum.map_join(params, "&", fn {key, value} -> "#{key}=#{URI.encode_www_form(to_string(value))}" end)
  end

  # Utility Functions

  @spec capitalize_path_name(String.t()) :: String.t()
  defp capitalize_path_name(path) do
    path
    |> String.replace(~r/^\//, "")
    |> String.replace(~r/\//, "_")
    |> String.replace(~r/-/, "_")
    |> Macro.camelize()
  end
end
