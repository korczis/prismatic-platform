defmodule Prismatic.ML.Core.FeatureExtractor do
  @moduledoc """
  Feature extraction service for machine learning operations.

  This module provides feature extraction capabilities for various ML workflows
  including visitor intelligence, risk assessment, and pattern recognition.
  """

  use GenServer

  require Logger

  @type feature_map :: %{atom() => any()}
  @type extraction_options :: keyword()

  # Client API

  @doc """
  Starts the FeatureExtractor GenServer.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Extracts features from input data.
  """
  @spec extract_features(map(), extraction_options()) :: {:ok, feature_map()} | {:error, term()}
  def extract_features(input_data, opts \\ []) do
    GenServer.call(__MODULE__, {:extract_features, input_data, opts}, 5_000)
  end

  @doc """
  Gets the current status of the feature extractor.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting FeatureExtractor with options: #{inspect(opts)}")

    state = %{
      status: :ready,
      extracted_count: 0,
      last_extraction: nil,
      options: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:extract_features, input_data, opts}, _from, state) do
    try do
      # Basic feature extraction - stub implementation
      features = extract_basic_features(input_data, opts)

      new_state = %{state |
        extracted_count: state.extracted_count + 1,
        last_extraction: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:reply, {:ok, features}, new_state}
    rescue
      error ->
        Logger.error("Feature extraction failed: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      extracted_count: state.extracted_count,
      last_extraction: state.last_extraction,
      uptime: :erlang.monotonic_time() - :erlang.system_info(:start_time)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(unknown, _from, state) do
    Logger.warning("Unknown call: #{inspect(unknown)}")
    {:reply, {:error, :unknown_call}, state}
  end

  # Private Functions

  @spec extract_basic_features(map(), extraction_options()) :: feature_map()
  defp extract_basic_features(input_data, opts) do
    # Stub implementation - extract basic features
    base_features = %{
      data_size: map_size(input_data),
      has_timestamp: Map.has_key?(input_data, :timestamp),
      feature_count: length(Map.keys(input_data)),
      extraction_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Add configurable features based on options
    configured_features = case Keyword.get(opts, :feature_types, [:basic]) do
      types when is_list(types) ->
        Enum.reduce(types, %{}, &add_feature_type(&1, &2, input_data))
      _ ->
        %{}
    end

    Map.merge(base_features, configured_features)
  end

  @spec add_feature_type(atom(), feature_map(), map()) :: feature_map()
  defp add_feature_type(:basic, features, _data), do: features

  defp add_feature_type(:statistical, features, data) do
    Map.put(features, :statistical_summary, %{
      numeric_fields: count_numeric_fields(data),
      text_fields: count_text_fields(data)
    })
  end

  defp add_feature_type(:temporal, features, data) do
    Map.put(features, :temporal_info, %{
      has_datetime: has_datetime_fields?(data),
      temporal_resolution: get_temporal_resolution(data)
    })
  end

  defp add_feature_type(_unknown, features, _data), do: features

  @spec count_numeric_fields(map()) :: integer()
  defp count_numeric_fields(data) do
    Enum.count(data, fn {_k, v} -> is_number(v) end)
  end

  @spec count_text_fields(map()) :: integer()
  defp count_text_fields(data) do
    Enum.count(data, fn {_k, v} -> is_binary(v) end)
  end

  @spec has_datetime_fields?(map()) :: boolean()
  defp has_datetime_fields?(data) do
    Enum.any?(data, fn {_k, v} -> match?(%DateTime{}, v) end)
  end

  @spec get_temporal_resolution(map()) :: atom()
  defp get_temporal_resolution(_data) do
    # Stub: return default resolution
    :second
  end
end
