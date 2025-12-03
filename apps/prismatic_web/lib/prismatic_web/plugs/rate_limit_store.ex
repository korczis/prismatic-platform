defmodule PrismaticWeb.Plugs.RateLimitStore do
  @moduledoc """
  GenServer that manages the ETS table for rate limiting.

  This ensures the rate limiting table is properly initialized and maintained
  throughout the application lifecycle.
  """

  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Create the ETS table for rate limiting
    table =
      :ets.new(:rate_limit_table, [
        :public,
        :named_table,
        {:write_concurrency, true},
        {:read_concurrency, true}
      ])

    {:ok, %{table: table}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_table, _from, state) do
    {:reply, state.table, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @spec get_table() :: {:ok, term()} | {:error, term()}
  def get_table do
    GenServer.call(__MODULE__, :get_table, 30_000)
  end
end
