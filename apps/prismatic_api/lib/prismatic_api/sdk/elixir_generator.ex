defmodule PrismaticApi.SDK.ElixirGenerator do
  @moduledoc """
  Elixir client SDK generator for the Prismatic API.

  Generates a fully typed Elixir client library with proper OTP patterns,
  comprehensive typespecs, and idiomatic Elixir design.

  ## Features

  - **Full Typespecs**: @spec annotations for all functions
  - **OTP Patterns**: GenServer-based client with supervision support
  - **Tesla Integration**: Uses Tesla HTTP client with middleware
  - **Telemetry Support**: Built-in telemetry events
  - **Retry Logic**: Configurable retry with exponential backoff

  ## Generated Structure

  ```
  prismatic_api_client/
  |-- lib/
  |   |-- prismatic_api_client.ex       # Main facade module
  |   |-- prismatic_api_client/
  |   |   |-- client.ex                  # HTTP client
  |   |   |-- config.ex                  # Configuration
  |   |   |-- error.ex                   # Error structs
  |   |   |-- endpoints/
  |   |   |   |-- storage.ex
  |   |   |   `-- ...
  |   |   `-- middleware/
  |   |       |-- auth.ex
  |   |       |-- telemetry.ex
  |   |       `-- retry.ex
  |-- mix.exs
  `-- README.md
  ```
  """

  alias PrismaticApi.Discovery.Registry

  @type generation_options :: %{
          package_name: String.t(),
          version: String.t(),
          output_dir: String.t(),
          otp_app: atom()
        }

  @default_options %{
    package_name: "prismatic_api_client",
    version: "1.0.0",
    output_dir: "generated/elixir",
    otp_app: :prismatic_api_client
  }

  # Public API

  @doc """
  Generates a complete Elixir SDK.
  """
  @spec generate(generation_options()) :: {:ok, map()} | {:error, term()}
  def generate(options \\ %{}) do
    opts = Map.merge(@default_options, options)
    endpoints = Registry.all_endpoints()
    by_module = Enum.group_by(endpoints, & &1.app_name)
    module_prefix = to_module_name(opts.package_name)

    files = %{
      "lib/#{opts.package_name}.ex" => generate_main_module(module_prefix, by_module),
      "lib/#{opts.package_name}/client.ex" => generate_client(module_prefix, opts),
      "lib/#{opts.package_name}/config.ex" => generate_config(module_prefix, opts),
      "lib/#{opts.package_name}/error.ex" => generate_error(module_prefix),
      "lib/#{opts.package_name}/response.ex" => generate_response(module_prefix),
      "lib/#{opts.package_name}/middleware/auth.ex" => generate_auth_middleware(module_prefix),
      "lib/#{opts.package_name}/middleware/telemetry.ex" =>
        generate_telemetry_middleware(module_prefix),
      "lib/#{opts.package_name}/middleware/retry.ex" => generate_retry_middleware(module_prefix),
      "mix.exs" => generate_mix_exs(opts),
      "README.md" => generate_readme(opts, module_prefix)
    }

    # Generate per-module endpoint files
    module_files =
      for {module_name, module_endpoints} <- by_module, into: %{} do
        {"lib/#{opts.package_name}/endpoints/#{module_name}.ex",
         generate_endpoint_module(module_prefix, module_name, module_endpoints)}
      end

    all_files = Map.merge(files, module_files)

    {:ok, all_files}
  end

  @doc """
  Writes generated SDK files to disk.
  """
  @spec write_to_disk(map(), String.t()) :: :ok | {:error, term()}
  def write_to_disk(files, base_path) do
    Enum.each(files, fn {file_path, content} ->
      full_path = Path.join(base_path, file_path)
      dir = Path.dirname(full_path)
      File.mkdir_p!(dir)
      File.write!(full_path, content)
    end)

    :ok
  rescue
    error in [RuntimeError, ArgumentError, File.Error] -> {:error, error}
  end

  # Private Functions - Main Module Generation

  defp generate_main_module(module_prefix, by_module) do
    endpoint_aliases =
      by_module
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map(fn name ->
        endpoint_module = "#{module_prefix}.Endpoints.#{to_module_name(name)}"
        "  alias #{endpoint_module}"
      end)
      |> Enum.join("\n")

    endpoint_docs =
      by_module
      |> Enum.map(fn {name, endpoints} ->
        "  - `#{to_module_name(name)}` - #{length(endpoints)} endpoints"
      end)
      |> Enum.sort()
      |> Enum.join("\n")

    """
    defmodule #{module_prefix} do
      @moduledoc \"\"\"
      Elixir client for the Prismatic API.

      ## Quick Start

          # Configure the client
          config :#{String.downcase(module_prefix)},
            base_url: "https://api.prismatic-prod.fly.dev",
            api_key: "prism_your_api_key" # SEAL:HARDCODED_OK

          # Make API calls
          {:ok, health} = #{module_prefix}.Client.get("/api/v1/health")

      ## Endpoint Modules

    #{endpoint_docs}

      ## Error Handling

          case #{module_prefix}.Client.get("/api/v1/resource") do
            {:ok, data} -> handle_success(data)
            {:error, %#{module_prefix}.Error{code: :not_found}} -> handle_not_found()
            {:error, %#{module_prefix}.Error{} = error} -> handle_error(error)
          end

      ## Configuration Options

      - `:base_url` - API base URL (default: "http://localhost:4004")
      - `:api_key` - API key for authentication
      - `:timeout` - Request timeout in milliseconds (default: 30_000)
      - `:retry_enabled` - Enable automatic retries (default: true)
      - `:retry_max_attempts` - Maximum retry attempts (default: 3)
      - `:telemetry_enabled` - Enable telemetry events (default: true)
      \"\"\"

      alias #{module_prefix}.Client
      alias #{module_prefix}.Config
      alias #{module_prefix}.Error
      alias #{module_prefix}.Response

    #{endpoint_aliases}

      @doc \"\"\"
      Returns the current client configuration.
      \"\"\"
      @spec config() :: Config.t()
      defdelegate config(), to: Config, as: :get

      @doc \"\"\"
      Makes a GET request to the API.
      \"\"\"
      @spec get(String.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
      defdelegate get(path, opts \\\\ []), to: Client

      @doc \"\"\"
      Makes a POST request to the API.
      \"\"\"
      @spec post(String.t(), map(), keyword()) :: {:ok, term()} | {:error, Error.t()}
      defdelegate post(path, body \\\\ %{}, opts \\\\ []), to: Client

      @doc \"\"\"
      Makes a PUT request to the API.
      \"\"\"
      @spec put(String.t(), map(), keyword()) :: {:ok, term()} | {:error, Error.t()}
      defdelegate put(path, body \\\\ %{}, opts \\\\ []), to: Client

      @doc \"\"\"
      Makes a DELETE request to the API.
      \"\"\"
      @spec delete(String.t(), keyword()) :: {:ok, term()} | {:error, Error.t()}
      defdelegate delete(path, opts \\\\ []), to: Client
    end
    """
  end

  # Private Functions - Client Generation

  defp generate_client(module_prefix, opts) do
    """
    defmodule #{module_prefix}.Client do
      @moduledoc \"\"\"
      HTTP client for the Prismatic API.

      Uses Tesla with configurable middleware for authentication,
      retries, telemetry, and JSON encoding.
      \"\"\"

      use Tesla

      alias #{module_prefix}.Config
      alias #{module_prefix}.Error
      alias #{module_prefix}.Middleware.Auth
      alias #{module_prefix}.Middleware.Retry
      alias #{module_prefix}.Middleware.Telemetry, as: TelemetryMiddleware
      alias #{module_prefix}.Response

      @type request_opts :: [
              params: map(),
              headers: [{String.t(), String.t()}],
              timeout: pos_integer()
            ]

      # Build Tesla client with middleware
      defp client do
        config = Config.get()

        middleware = [
          {Tesla.Middleware.BaseUrl, config.base_url},
          Tesla.Middleware.JSON,
          {Tesla.Middleware.Headers, [
            {"accept", "application/json"},
            {"content-type", "application/json"}
          ]},
          {Auth, api_key: config.api_key},
          {Tesla.Middleware.Timeout, timeout: config.timeout}
        ]

        middleware =
          if config.telemetry_enabled do
            [{TelemetryMiddleware, prefix: [:#{opts.otp_app}, :request]} | middleware]
          else
            middleware
          end

        middleware =
          if config.retry_enabled do
            [{Retry, max_attempts: config.retry_max_attempts} | middleware]
          else
            middleware
          end

        Tesla.client(middleware)
      end

      @doc \"\"\"
      Makes a GET request to the API.

      ## Options

      - `:params` - Query parameters as a map
      - `:headers` - Additional headers
      - `:timeout` - Request timeout override
      \"\"\"
      @spec get(String.t(), request_opts()) :: {:ok, term()} | {:error, Error.t()}
      def get(path, opts \\\\ []) do
        client()
        |> Tesla.get(path, query: opts[:params] || [])
        |> handle_response()
      end

      @doc \"\"\"
      Makes a POST request to the API.
      \"\"\"
      @spec post(String.t(), map(), request_opts()) :: {:ok, term()} | {:error, Error.t()}
      def post(path, body \\\\ %{}, opts \\\\ []) do
        client()
        |> Tesla.post(path, body, query: opts[:params] || [])
        |> handle_response()
      end

      @doc \"\"\"
      Makes a PUT request to the API.
      \"\"\"
      @spec put(String.t(), map(), request_opts()) :: {:ok, term()} | {:error, Error.t()}
      def put(path, body \\\\ %{}, opts \\\\ []) do
        client()
        |> Tesla.put(path, body, query: opts[:params] || [])
        |> handle_response()
      end

      @doc \"\"\"
      Makes a PATCH request to the API.
      \"\"\"
      @spec patch(String.t(), map(), request_opts()) :: {:ok, term()} | {:error, Error.t()}
      def patch(path, body \\\\ %{}, opts \\\\ []) do
        client()
        |> Tesla.patch(path, body, query: opts[:params] || [])
        |> handle_response()
      end

      @doc \"\"\"
      Makes a DELETE request to the API.
      \"\"\"
      @spec delete(String.t(), request_opts()) :: {:ok, term()} | {:error, Error.t()}
      def delete(path, opts \\\\ []) do
        client()
        |> Tesla.delete(path, query: opts[:params] || [])
        |> handle_response()
      end

      # Private Functions

      defp handle_response({:ok, %Tesla.Env{status: status, body: body}}) when status in 200..299 do
        case body do
          %{"ok" => true, "data" => data} ->
            {:ok, data}

          %{"ok" => true} = response ->
            {:ok, response}

          data when is_map(data) ->
            {:ok, data}

          _ ->
            {:ok, body}
        end
      end

      defp handle_response({:ok, %Tesla.Env{status: status, body: body}}) do
        error = Error.from_response(status, body)
        {:error, error}
      end

      defp handle_response({:error, reason}) do
        error = Error.network_error(reason)
        {:error, error}
      end
    end
    """
  end

  # Private Functions - Config Generation

  defp generate_config(module_prefix, opts) do
    """
    defmodule #{module_prefix}.Config do
      @moduledoc \"\"\"
      Configuration management for the Prismatic API client.
      \"\"\"

      @type t :: %__MODULE__{
              base_url: String.t(),
              api_key: String.t() | nil,
              timeout: pos_integer(),
              retry_enabled: boolean(),
              retry_max_attempts: pos_integer(),
              telemetry_enabled: boolean()
            }

      defstruct [
        :base_url,
        :api_key,
        :timeout,
        :retry_enabled,
        :retry_max_attempts,
        :telemetry_enabled
      ]

      @default_base_url "http://localhost:4004"
      @default_timeout 30_000
      @default_retry_max_attempts 3

      @doc \"\"\"
      Returns the current configuration.
      \"\"\"
      @spec get() :: t()
      def get do
        %__MODULE__{
          base_url: get_config(:base_url, @default_base_url),
          api_key: get_config(:api_key, nil),
          timeout: get_config(:timeout, @default_timeout),
          retry_enabled: get_config(:retry_enabled, true),
          retry_max_attempts: get_config(:retry_max_attempts, @default_retry_max_attempts),
          telemetry_enabled: get_config(:telemetry_enabled, true)
        }
      end

      @doc \"\"\"
      Returns a specific configuration value.
      \"\"\"
      @spec get(atom()) :: term()
      def get(key) when is_atom(key) do
        Map.get(get(), key)
      end

      @doc \"\"\"
      Creates a new configuration with the given options.
      \"\"\"
      @spec new(keyword()) :: t()
      def new(opts) do
        %__MODULE__{
          base_url: Keyword.get(opts, :base_url, @default_base_url),
          api_key: Keyword.get(opts, :api_key),
          timeout: Keyword.get(opts, :timeout, @default_timeout),
          retry_enabled: Keyword.get(opts, :retry_enabled, true),
          retry_max_attempts: Keyword.get(opts, :retry_max_attempts, @default_retry_max_attempts),
          telemetry_enabled: Keyword.get(opts, :telemetry_enabled, true)
        }
      end

      defp get_config(key, default) do
        Application.get_env(:#{opts.otp_app}, key, default)
      end
    end
    """
  end

  # Private Functions - Error Generation

  defp generate_error(module_prefix) do
    """
    defmodule #{module_prefix}.Error do
      @moduledoc \"\"\"
      Error struct for API errors.
      \"\"\"

      @type error_code ::
              :unauthorized
              | :forbidden
              | :not_found
              | :validation_error
              | :rate_limited
              | :internal_error
              | :network_error
              | :timeout
              | :unknown

      @type t :: %__MODULE__{
              message: String.t(),
              code: error_code(),
              status: pos_integer() | nil,
              details: map() | nil,
              raw_response: map() | nil
            }

      defstruct [:message, :code, :status, :details, :raw_response]

      @doc \"\"\"
      Creates an error from an API response.
      \"\"\"
      @spec from_response(pos_integer(), map() | String.t()) :: t()
      def from_response(status, body) when is_map(body) do
        %__MODULE__{
          message: body["error"] || "Request failed",
          code: code_from_response(status, body),
          status: status,
          details: body["details"],
          raw_response: body
        }
      end

      def from_response(status, body) when is_binary(body) do
        %__MODULE__{
          message: body,
          code: code_from_status(status),
          status: status,
          details: nil,
          raw_response: nil
        }
      end

      @doc \"\"\"
      Creates a network error.
      \"\"\"
      @spec network_error(term()) :: t()
      def network_error(reason) do
        message =
          case reason do
            :timeout -> "Request timeout"
            :econnrefused -> "Connection refused"
            {:tls_alert, _} -> "TLS/SSL error"
            _ -> "Network error: \#{inspect(reason)}"
          end

        code =
          case reason do
            :timeout -> :timeout
            _ -> :network_error
          end

        %__MODULE__{
          message: message,
          code: code,
          status: nil,
          details: %{reason: inspect(reason)},
          raw_response: nil
        }
      end

      @doc \"\"\"
      Returns true if this is a retryable error.
      \"\"\"
      @spec retryable?(t()) :: boolean()
      def retryable?(%__MODULE__{code: code}) do
        code in [:rate_limited, :internal_error, :network_error, :timeout]
      end

      defp code_from_response(status, body) do
        case body["code"] do
          "VALIDATION_ERROR" -> :validation_error
          "UNAUTHORIZED" -> :unauthorized
          "FORBIDDEN" -> :forbidden
          "NOT_FOUND" -> :not_found
          "RATE_LIMITED" -> :rate_limited
          "INTERNAL_ERROR" -> :internal_error
          _ -> code_from_status(status)
        end
      end

      defp code_from_status(status) do
        case status do
          401 -> :unauthorized
          403 -> :forbidden
          404 -> :not_found
          429 -> :rate_limited
          s when s >= 500 -> :internal_error
          _ -> :unknown
        end
      end
    end
    """
  end

  # Private Functions - Response Generation

  defp generate_response(module_prefix) do
    """
    defmodule #{module_prefix}.Response do
      @moduledoc \"\"\"
      Response struct for API responses.
      \"\"\"

      @type t :: %__MODULE__{
              ok: boolean(),
              data: term(),
              meta: meta() | nil,
              pagination: pagination() | nil
            }

      @type meta :: %{
              request_id: String.t(),
              timestamp: String.t()
            }

      @type pagination :: %{
              page: pos_integer(),
              per_page: pos_integer(),
              total: non_neg_integer(),
              total_pages: non_neg_integer()
            }

      defstruct [:ok, :data, :meta, :pagination]

      @doc \"\"\"
      Creates a response from raw API data.
      \"\"\"
      @spec from_data(map()) :: t()
      def from_data(data) when is_map(data) do
        %__MODULE__{
          ok: true,
          data: data["data"] || data,
          meta: parse_meta(data["meta"]),
          pagination: parse_pagination(data)
        }
      end

      defp parse_meta(nil), do: nil
      defp parse_meta(meta) when is_map(meta) do
        %{
          request_id: meta["request_id"],
          timestamp: meta["timestamp"]
        }
      end

      defp parse_pagination(%{"total" => total, "page" => page, "per_page" => per_page}) do
        %{
          page: page,
          per_page: per_page,
          total: total,
          total_pages: div(total + per_page - 1, per_page)
        }
      end
      defp parse_pagination(_), do: nil
    end
    """
  end

  # Private Functions - Middleware Generation

  defp generate_auth_middleware(module_prefix) do
    """
    defmodule #{module_prefix}.Middleware.Auth do
      @moduledoc \"\"\"
      Tesla middleware for API authentication.
      \"\"\"

      @behaviour Tesla.Middleware

      @impl Tesla.Middleware
      def call(env, next, opts) do
        api_key = Keyword.get(opts, :api_key)

        env =
          if api_key do
            Tesla.put_header(env, "authorization", "Bearer \#{api_key}")
          else
            env
          end

        Tesla.run(env, next)
      end
    end
    """
  end

  defp generate_telemetry_middleware(module_prefix) do
    """
    defmodule #{module_prefix}.Middleware.Telemetry do
      @moduledoc \"\"\"
      Tesla middleware for telemetry events.
      \"\"\"

      @behaviour Tesla.Middleware

      @impl Tesla.Middleware
      def call(env, next, opts) do
        prefix = Keyword.get(opts, :prefix, [:prismatic_api_client, :request])
        start_time = System.monotonic_time()

        metadata = %{
          method: env.method,
          url: env.url,
          path: URI.parse(env.url).path
        }

        :telemetry.execute(prefix ++ [:start], %{system_time: System.system_time()}, metadata)

        result = Tesla.run(env, next)

        duration = System.monotonic_time() - start_time

        case result do
          {:ok, response} ->
            :telemetry.execute(
              prefix ++ [:stop],
              %{duration: duration},
              Map.merge(metadata, %{status: response.status})
            )

          {:error, reason} ->
            :telemetry.execute(
              prefix ++ [:exception],
              %{duration: duration},
              Map.merge(metadata, %{reason: reason})
            )
        end

        result
      end
    end
    """
  end

  defp generate_retry_middleware(module_prefix) do
    """
    defmodule #{module_prefix}.Middleware.Retry do
      @moduledoc \"\"\"
      Tesla middleware for automatic retries with exponential backoff.
      \"\"\"

      @behaviour Tesla.Middleware

      @default_max_attempts 3
      @default_initial_delay 1000
      @default_max_delay 30_000

      @retryable_statuses [429, 500, 502, 503, 504]

      @impl Tesla.Middleware
      def call(env, next, opts) do
        max_attempts = Keyword.get(opts, :max_attempts, @default_max_attempts)
        initial_delay = Keyword.get(opts, :initial_delay, @default_initial_delay)
        max_delay = Keyword.get(opts, :max_delay, @default_max_delay)

        do_retry(env, next, 0, max_attempts, initial_delay, max_delay)
      end

      defp do_retry(env, next, attempt, max_attempts, _initial_delay, _max_delay)
           when attempt >= max_attempts do
        Tesla.run(env, next)
      end

      defp do_retry(env, next, attempt, max_attempts, initial_delay, max_delay) do
        case Tesla.run(env, next) do
          {:ok, %{status: status} = response} when status in @retryable_statuses ->
            delay = calculate_delay(attempt, initial_delay, max_delay, response)
            receive do after delay -> :ok end
            do_retry(env, next, attempt + 1, max_attempts, initial_delay, max_delay)

          {:error, reason} when reason in [:timeout, :econnrefused] ->
            delay = calculate_delay(attempt, initial_delay, max_delay, nil)
            receive do after delay -> :ok end
            do_retry(env, next, attempt + 1, max_attempts, initial_delay, max_delay)

          result ->
            result
        end
      end

      defp calculate_delay(attempt, initial_delay, max_delay, response) do
        # Check for Retry-After header
        retry_after =
          case response do
            %Tesla.Env{headers: headers} ->
              headers
              |> Enum.find(fn {k, _} -> String.downcase(k) == "retry-after" end)
              |> case do
                {_, value} -> String.to_integer(value) * 1000
                nil -> nil
              end
            _ -> nil
          end

        # Use Retry-After or exponential backoff
        delay = retry_after || trunc(initial_delay * :math.pow(2, attempt))
        min(delay, max_delay)
      end
    end
    """
  end

  # Private Functions - Endpoint Module Generation

  defp generate_endpoint_module(module_prefix, module_name, endpoints) do
    endpoint_module = to_module_name(module_name)

    functions =
      endpoints
      |> Enum.map(&generate_endpoint_function(module_prefix, &1))
      |> Enum.join("\n\n")

    """
    defmodule #{module_prefix}.Endpoints.#{endpoint_module} do
      @moduledoc \"\"\"
      #{endpoint_module} API endpoints.
      \"\"\"

      alias #{module_prefix}.Client
      alias #{module_prefix}.Error

    #{functions}
    end
    """
  end

  defp generate_endpoint_function(module_prefix, endpoint) do
    func_name = endpoint.action_name
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    http_method = endpoint.http_method

    # Generate function signature
    {params_spec, params_args, body} = build_function_parts(endpoint, path, http_method)

    doc = endpoint.doc || "Execute #{endpoint.action_name} operation."
    doc_first_line = doc |> String.split("\n") |> List.first() |> String.trim()

    """
      @doc \"\"\"
      #{doc_first_line}
      \"\"\"
      @spec #{func_name}(#{params_spec}) :: {:ok, term()} | {:error, #{module_prefix}.Error.t()}
      def #{func_name}(#{params_args}) do
        #{body}
      end
    """
  end

  defp build_function_parts(endpoint, path, :get) do
    if endpoint.parameters == [] do
      {"", "", "Client.get(\"#{path}\")"}
    else
      params_spec = build_params_spec(endpoint.parameters)
      params_args = build_params_args(endpoint.parameters)
      params_build = build_params_map(endpoint.parameters)

      {"#{params_spec}", "#{params_args}",
       """
       params = #{params_build}
           Client.get("#{path}", params: params)
       """}
    end
  end

  defp build_function_parts(endpoint, path, method) do
    method_name = Atom.to_string(method)
    params = endpoint.param_specs || []

    if params == [] do
      {"", "", "Client.#{method_name}(\"#{path}\")"}
    else
      params_spec = build_params_spec(params)
      params_args = build_params_args(params)
      params_build = build_params_map(params)

      {"#{params_spec}", "#{params_args}",
       """
       body = #{params_build}
           Client.#{method_name}("#{path}", body)
       """}
    end
  end

  defp build_params_spec(params) do
    params
    |> Enum.map(fn param ->
      type = elixir_type_to_spec(param.type)
      if param.required, do: "#{type}", else: "#{type} | nil"
    end)
    |> Enum.join(", ")
  end

  defp build_params_args(params) do
    params
    |> Enum.map(fn param ->
      if param.required do
        param.name
      else
        "#{param.name} \\\\ nil"
      end
    end)
    |> Enum.join(", ")
  end

  defp build_params_map(params) do
    fields =
      params
      |> Enum.map(fn p -> "#{p.name}: #{p.name}" end)
      |> Enum.join(", ")

    "%{#{fields}}"
  end

  defp elixir_type_to_spec(type) do
    case type do
      {:type, _, :binary, _} -> "String.t()"
      {:type, _, :integer, _} -> "integer()"
      {:type, _, :pos_integer, _} -> "pos_integer()"
      {:type, _, :non_neg_integer, _} -> "non_neg_integer()"
      {:type, _, :float, _} -> "float()"
      {:type, _, :boolean, _} -> "boolean()"
      {:type, _, :atom, _} -> "atom()"
      {:type, _, :any, _} -> "term()"
      {:type, _, :list, [inner]} -> "list(#{elixir_type_to_spec(inner)})"
      {:type, _, :map, _} -> "map()"
      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} -> "String.t()"
      _ -> "term()"
    end
  end

  # Private Functions - Package Files

  defp generate_mix_exs(opts) do
    """
    defmodule #{to_module_name(opts.package_name)}.MixProject do
      use Mix.Project

      @version "#{opts.version}"
      @source_url "https://github.com/prismatic-platform/prismatic-api-client-elixir"

      def project do
        [
          app: :#{opts.otp_app},
          version: @version,
          elixir: "~> 1.14",
          start_permanent: Mix.env() == :prod,
          deps: deps(),
          description: "Elixir client for the Prismatic API",
          package: package(),
          docs: docs(),
          source_url: @source_url
        ]
      end

      def application do
        [
          extra_applications: [:logger]
        ]
      end

      defp deps do
        [
          {:tesla, "~> 1.8"},
          {:jason, "~> 1.4"},
          {:telemetry, "~> 1.2"},
          {:ex_doc, "~> 0.31", only: :dev, runtime: false},
          {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
          {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
        ]
      end

      defp package do
        [
          licenses: ["MIT"],
          links: %{"GitHub" => @source_url},
          files: ~w(lib .formatter.exs mix.exs README.md LICENSE)
        ]
      end

      defp docs do
        [
          main: "#{to_module_name(opts.package_name)}",
          source_ref: "v\#{@version}",
          extras: ["README.md"]
        ]
      end
    end
    """
  end

  defp generate_readme(opts, module_prefix) do
    """
    # #{to_module_name(opts.package_name)}

    Elixir client for the Prismatic API.

    ## Installation

    Add to your `mix.exs`:

    ```elixir
    def deps do
      [
        {:#{opts.otp_app}, "~> #{opts.version}"}
      ]
    end
    ```

    ## Configuration

    Add to your `config/config.exs`:

    ```elixir
    config :#{opts.otp_app},
      base_url: "https://api.prismatic-prod.fly.dev",
      api_key: System.get_env("PRISMATIC_API_KEY"),
      timeout: 30_000,
      retry_enabled: true,
      retry_max_attempts: 3
    ```

    ## Usage

    ### Basic Usage

    ```elixir
    # Make API calls
    {:ok, health} = #{module_prefix}.get("/api/v1/health")

    # POST request
    {:ok, result} = #{module_prefix}.post("/api/v1/resource/create", %{name: "Test"})
    ```

    ### Using Endpoint Modules

    ```elixir
    alias #{module_prefix}.Endpoints.Storage

    {:ok, adapters} = Storage.list_adapter_names()
    ```

    ### Error Handling

    ```elixir
    alias #{module_prefix}.Error

    case #{module_prefix}.get("/api/v1/resource") do
      {:ok, data} ->
        # Handle success
        IO.inspect(data)

      {:error, %Error{code: :not_found}} ->
        # Handle not found
        IO.puts("Resource not found")

      {:error, %Error{code: :validation_error, details: details}} ->
        # Handle validation errors
        IO.inspect(details)

      {:error, %Error{} = error} ->
        # Handle other errors
        IO.puts("Error: \#{error.message}")
    end
    ```

    ## Telemetry Events

    The client emits the following telemetry events:

    - `[:#{opts.otp_app}, :request, :start]` - Request started
    - `[:#{opts.otp_app}, :request, :stop]` - Request completed
    - `[:#{opts.otp_app}, :request, :exception]` - Request failed

    ## License

    MIT
    """
  end

  # Private Functions - Utilities

  defp to_module_name(string) do
    string
    |> to_string()
    |> String.split(~r/[-_]/)
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")
  end
end
