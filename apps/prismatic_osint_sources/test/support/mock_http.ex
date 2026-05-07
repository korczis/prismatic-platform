defmodule PrismaticOsintSources.MockHTTP do
  @moduledoc """
  Mock HTTP client for testing OSINT adapters without live API calls.

  ## Usage

      setup do
        MockHTTP.start()
        :ok
      end

      test "adapter handles success response" do
        MockHTTP.expect(:get, "https://api.example.com/search", fn _opts ->
          {:ok, %{status: 200, body: %{"results" => []}}}
        end)

        result = MyAdapter.search("test")
        assert {:ok, []} = result
      end

  ## Features

  - Request expectation setting
  - Response stubbing
  - Request verification
  - Pattern matching on URL and options
  - Automatic cleanup between tests

  """

  use GenServer

  @table :mock_http_expectations

  # Client API

  @doc """
  Start the mock HTTP server.
  """
  @spec start() :: :ok
  def start do
    case GenServer.start(__MODULE__, [], name: __MODULE__) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    :ok
  end

  @doc """
  Stop the mock HTTP server.
  """
  @spec stop() :: :ok
  def stop do
    if Process.whereis(__MODULE__) do
      GenServer.stop(__MODULE__)
    end

    :ok
  end

  @doc """
  Set an expectation for an HTTP request.
  """
  @spec expect(atom(), String.t() | Regex.t(), function()) :: :ok
  def expect(method, url_pattern, response_fn) when is_function(response_fn, 1) do
    GenServer.call(__MODULE__, {:expect, method, url_pattern, response_fn}, 5_000)
  end

  @doc """
  Stub a response for a URL pattern.
  """
  @spec stub(atom(), String.t() | Regex.t(), map()) :: :ok
  def stub(method, url_pattern, response) when is_map(response) do
    expect(method, url_pattern, fn _opts -> {:ok, response} end)
  end

  @doc """
  Clear all expectations.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 5_000)
  end

  @doc """
  Verify all expectations were met.
  """
  @spec verify!() :: :ok
  def verify! do
    GenServer.call(__MODULE__, :verify, 5_000)
  end

  @doc """
  Make a mocked HTTP request.
  """
  @spec request(atom(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def request(method, url, opts \\ []) do
    GenServer.call(__MODULE__, {:request, method, url, opts}, 5_000)
  end

  @doc """
  Make a mocked GET request.
  """
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get(url, opts \\ []) do
    request(:get, url, opts)
  end

  @doc """
  Make a mocked POST request.
  """
  @spec post(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def post(url, opts \\ []) do
    request(:post, url, opts)
  end

  # Server callbacks

  @impl GenServer
  def init(_opts) do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:set, :public, :named_table])
    end

    {:ok, %{expectations: [], calls: []}}
  end

  @impl GenServer
  def handle_call({:expect, method, url_pattern, response_fn}, _from, state) do
    expectation = %{
      method: method,
      url_pattern: url_pattern,
      response_fn: response_fn,
      called: false
    }

    {:reply, :ok, %{state | expectations: state.expectations ++ [expectation]}}
  end

  @impl GenServer
  def handle_call(:clear, _from, _state) do
    {:reply, :ok, %{expectations: [], calls: []}}
  end

  @impl GenServer
  def handle_call(:verify, _from, state) do
    unmet =
      state.expectations
      |> Enum.filter(fn exp -> not exp.called end)

    if Enum.empty?(unmet) do
      {:reply, :ok, state}
    else
      unmet_descriptions =
        Enum.map(unmet, fn exp ->
          "#{exp.method} #{inspect(exp.url_pattern)}"
        end)

      {:reply, {:error, {:unmet_expectations, unmet_descriptions}}, state}
    end
  end

  @impl GenServer
  def handle_call({:request, method, url, opts}, _from, state) do
    case find_matching_expectation(state.expectations, method, url) do
      {:ok, expectation, index} ->
        response = expectation.response_fn.(Keyword.put(opts, :url, url))

        # Mark as called
        expectations =
          List.update_at(state.expectations, index, fn exp ->
            %{exp | called: true}
          end)

        call = %{method: method, url: url, opts: opts, response: response}

        {:reply, response, %{state | expectations: expectations, calls: [call | state.calls]}}

      :not_found ->
        # Return a default error for unexpected requests
        {:reply, {:error, {:unexpected_request, method, url}}, state}
    end
  end

  defp find_matching_expectation(expectations, method, url) do
    expectations
    |> Enum.with_index()
    |> Enum.find_value(:not_found, fn {exp, index} ->
      if matches?(exp, method, url) do
        {:ok, exp, index}
      end
    end)
  end

  defp matches?(%{method: exp_method, url_pattern: pattern}, method, url) do
    method_matches = exp_method == method or exp_method == :any

    url_matches =
      case pattern do
        %Regex{} = regex -> Regex.match?(regex, url)
        pattern when is_binary(pattern) -> url == pattern or String.starts_with?(url, pattern)
        :any -> true
      end

    method_matches and url_matches
  end
end

defmodule PrismaticOsintSources.MockHTTP.Helpers do
  @moduledoc """
  Helper functions for creating mock HTTP responses.
  """

  @doc """
  Create a success response.
  """
  def success(body, headers \\ []) do
    %{
      status: 200,
      body: body,
      headers: headers
    }
  end

  @doc """
  Create an error response.
  """
  def error(status, body \\ "", headers \\ []) do
    %{
      status: status,
      body: body,
      headers: headers
    }
  end

  @doc """
  Create a not found response.
  """
  def not_found(body \\ "Not found") do
    error(404, body)
  end

  @doc """
  Create a rate limited response.
  """
  def rate_limited(retry_after \\ 60) do
    error(429, "Rate limited", [{"Retry-After", to_string(retry_after)}])
  end

  @doc """
  Create an unauthorized response.
  """
  def unauthorized do
    error(401, "Unauthorized")
  end

  @doc """
  Create a server error response.
  """
  def server_error(message \\ "Internal server error") do
    error(500, message)
  end

  @doc """
  Create a timeout error.
  """
  def timeout do
    {:error, %Req.TransportError{reason: :timeout}}
  end

  @doc """
  Create a connection error.
  """
  def connection_error do
    {:error, %Req.TransportError{reason: :econnrefused}}
  end
end
