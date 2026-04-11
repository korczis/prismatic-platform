defmodule PrismaticApi.DevTools.MockServer do
  @moduledoc """
  Mock API server for development and testing.

  Provides:
  - Mock responses for API endpoints
  - Response delay simulation
  - Error injection
  - Recording mode for capture and replay

  ## Usage

      # Enable mock mode
      MockServer.enable()

      # Add mock response
      MockServer.add_mock("storage", "get", %{
        response: %{key: "test", value: "mocked"},
        status: 200,
        delay: 100
      })

      # All requests to storage/get will now return the mock

      # Disable mock mode
      MockServer.disable()

  ## Recording Mode

      # Start recording
      MockServer.start_recording()

      # Make real requests - they will be recorded
      # ...

      # Stop recording and save
      MockServer.stop_recording()
      MockServer.save_recordings("test_session")

      # Later, replay recordings
      MockServer.load_recordings("test_session")
  """

  use GenServer

  require Logger

  @type mock_config :: %{
          response: term(),
          status: pos_integer(),
          delay: non_neg_integer(),
          headers: map(),
          error: term() | nil
        }

  @type endpoint_key :: {String.t(), String.t()}

  # Client API

  @doc """
  Starts the MockServer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enables mock mode.
  """
  @spec enable() :: :ok
  def enable do
    GenServer.call(__MODULE__, :enable, 15_000)
  end

  @doc """
  Disables mock mode.
  """
  @spec disable() :: :ok
  def disable do
    GenServer.call(__MODULE__, :disable, 15_000)
  end

  @doc """
  Checks if mock mode is enabled.
  """
  @spec enabled?() :: boolean()
  def enabled? do
    GenServer.call(__MODULE__, :enabled?, 15_000)
  end

  @doc """
  Adds a mock response for an endpoint.

  ## Options

  - `:response` - The mock response data (required)
  - `:status` - HTTP status code (default: 200)
  - `:delay` - Response delay in ms (default: 0)
  - `:headers` - Additional headers (default: %{})
  - `:error` - Simulate an error (optional)
  - `:times` - Number of times to return this mock (default: :infinity)
  """
  @spec add_mock(String.t(), String.t(), map()) :: :ok
  def add_mock(app, action, config) do
    GenServer.call(__MODULE__, {:add_mock, app, action, config}, 15_000)
  end

  @doc """
  Removes a mock for an endpoint.
  """
  @spec remove_mock(String.t(), String.t()) :: :ok
  def remove_mock(app, action) do
    GenServer.call(__MODULE__, {:remove_mock, app, action}, 15_000)
  end

  @doc """
  Clears all mocks.
  """
  @spec clear_mocks() :: :ok
  def clear_mocks do
    GenServer.call(__MODULE__, :clear_mocks, 15_000)
  end

  @doc """
  Gets the mock response for an endpoint if one exists.
  """
  @spec get_mock_response(String.t(), String.t(), map()) ::
          {:ok, mock_config()} | {:error, :no_mock}
  def get_mock_response(app, action, _params \\ %{}) do
    GenServer.call(__MODULE__, {:get_mock_response, app, action}, 15_000)
  end

  @doc """
  Applies mock response with configured delay and error injection.
  """
  @spec apply_mock(mock_config()) :: {:ok, term()} | {:error, term()}
  def apply_mock(config) do
    # Apply delay using non-blocking receive pattern
    if config.delay > 0 do
      receive do
      after
        config.delay -> :ok
      end
    end

    # Check for error injection
    if config.error do
      {:error, config.error}
    else
      {:ok, %{status: config.status, body: config.response, headers: config.headers}}
    end
  end

  @doc """
  Starts recording mode.
  """
  @spec start_recording() :: :ok
  def start_recording do
    GenServer.call(__MODULE__, :start_recording, 15_000)
  end

  @doc """
  Stops recording mode.
  """
  @spec stop_recording() :: :ok
  def stop_recording do
    GenServer.call(__MODULE__, :stop_recording, 15_000)
  end

  @doc """
  Records a request/response pair.
  """
  @spec record(String.t(), String.t(), map(), term()) :: :ok
  def record(app, action, params, response) do
    GenServer.cast(__MODULE__, {:record, app, action, params, response})
  end

  @doc """
  Gets all recordings.
  """
  @spec get_recordings() :: [map()]
  def get_recordings do
    GenServer.call(__MODULE__, :get_recordings, 15_000)
  end

  @doc """
  Saves recordings to a file.
  """
  @spec save_recordings(String.t()) :: :ok | {:error, term()}
  def save_recordings(name) do
    GenServer.call(__MODULE__, {:save_recordings, name}, 15_000)
  end

  @doc """
  Loads recordings from a file and creates mocks from them.
  """
  @spec load_recordings(String.t()) :: :ok | {:error, term()}
  def load_recordings(name) do
    GenServer.call(__MODULE__, {:load_recordings, name}, 15_000)
  end

  @doc """
  Gets mock server statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    state = %{
      enabled: false,
      mocks: %{},
      mock_hits: %{},
      recording: false,
      recordings: [],
      stats: %{
        total_mocks_served: 0,
        total_recordings: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("Mock server enabled")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.info("Mock server disabled")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call(:enabled?, _from, state) do
    {:reply, state.enabled, state}
  end

  @impl true
  def handle_call({:add_mock, app, action, config}, _from, state) do
    key = {app, action}

    mock_config = %{
      response: Map.get(config, :response, %{}),
      status: Map.get(config, :status, 200),
      delay: Map.get(config, :delay, 0),
      headers: Map.get(config, :headers, %{}),
      error: Map.get(config, :error),
      times: Map.get(config, :times, :infinity),
      hit_count: 0
    }

    state = put_in(state.mocks[key], mock_config)
    Logger.debug("Mock added: #{app}/#{action}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:remove_mock, app, action}, _from, state) do
    key = {app, action}
    state = %{state | mocks: Map.delete(state.mocks, key)}
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:clear_mocks, _from, state) do
    Logger.info("All mocks cleared")
    {:reply, :ok, %{state | mocks: %{}, mock_hits: %{}}}
  end

  @impl true
  def handle_call({:get_mock_response, app, action}, _from, state) do
    key = {app, action}

    case Map.get(state.mocks, key) do
      nil ->
        {:reply, {:error, :no_mock}, state}

      mock_config ->
        # Check if mock has been exhausted
        if mock_config.times != :infinity && mock_config.hit_count >= mock_config.times do
          {:reply, {:error, :no_mock}, state}
        else
          # Increment hit count
          updated_mock = %{mock_config | hit_count: mock_config.hit_count + 1}
          state = put_in(state.mocks[key], updated_mock)
          state = update_in(state.stats.total_mocks_served, &(&1 + 1))

          response_config = Map.take(mock_config, [:response, :status, :delay, :headers, :error])
          {:reply, {:ok, response_config}, state}
        end
    end
  end

  @impl true
  def handle_call(:start_recording, _from, state) do
    Logger.info("Recording started")
    {:reply, :ok, %{state | recording: true, recordings: []}}
  end

  @impl true
  def handle_call(:stop_recording, _from, state) do
    Logger.info("Recording stopped. #{length(state.recordings)} recordings captured")
    {:reply, :ok, %{state | recording: false}}
  end

  @impl true
  def handle_call(:get_recordings, _from, state) do
    {:reply, Enum.reverse(state.recordings), state}
  end

  @impl true
  def handle_call({:save_recordings, name}, _from, state) do
    recordings_dir = Application.get_env(:prismatic_api, :recordings_dir, "priv/mock_recordings")
    File.mkdir_p!(recordings_dir)

    path = Path.join(recordings_dir, "#{name}.json")

    case Jason.encode(state.recordings, pretty: true) do
      {:ok, json} ->
        File.write!(path, json)
        Logger.info("Recordings saved to #{path}")
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:load_recordings, name}, _from, state) do
    recordings_dir = Application.get_env(:prismatic_api, :recordings_dir, "priv/mock_recordings")
    path = Path.join(recordings_dir, "#{name}.json")

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, recordings} ->
            # Create mocks from recordings
            new_mocks =
              recordings
              |> Enum.map(fn rec ->
                key = {rec.app, rec.action}

                mock = %{
                  response: rec.response,
                  status: 200,
                  delay: 0,
                  headers: %{},
                  error: nil,
                  times: :infinity,
                  hit_count: 0
                }

                {key, mock}
              end)
              |> Map.new()

            state = %{state | mocks: Map.merge(state.mocks, new_mocks), enabled: true}
            Logger.info("Loaded #{map_size(new_mocks)} mocks from recordings")
            {:reply, :ok, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, :enoent} ->
        {:reply, {:error, :not_found}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      state.stats
      |> Map.put(:enabled, state.enabled)
      |> Map.put(:recording, state.recording)
      |> Map.put(:mock_count, map_size(state.mocks))
      |> Map.put(:recording_count, length(state.recordings))
      |> Map.put(
        :mocks,
        Enum.map(state.mocks, fn {{app, action}, config} ->
          %{app: app, action: action, hit_count: config.hit_count}
        end)
      )

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record, app, action, params, response}, state) do
    if state.recording do
      recording = %{
        app: app,
        action: action,
        params: params,
        response: response,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      state = update_in(state.recordings, &[recording | &1])
      state = update_in(state.stats.total_recordings, &(&1 + 1))
      {:noreply, state}
    else
      {:noreply, state}
    end
  end
end
