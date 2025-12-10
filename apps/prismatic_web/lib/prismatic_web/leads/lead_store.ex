defmodule PrismaticWeb.Leads.LeadStore do
  @moduledoc """
  Lead storage and management for product landing pages.

  Stores leads captured from:
  - OSINT Deep Dossier (/osint-dossier)
  - Corporate DD Engine (/corporate-dd)
  - CER-lite HR Screening (/hr-screening)

  Uses ETS for fast storage with optional PostgreSQL persistence.
  Provides lead analytics and export capabilities.
  """

  use GenServer

  require Logger

  @table_name :prismatic_leads

  # Client API

  @doc """
  Starts the lead store GenServer.
  """
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Captures a new lead from a product landing page.

  ## Parameters
  - lead_data: Map containing lead information
    - :product - Product identifier (osint_dossier, corporate_dd, hr_screening)
    - :name - Lead name
    - :email - Lead email
    - :company - Company name
    - :phone - Phone number (optional)
    - :use_case - Use case category
    - :submitted_at - Timestamp

  ## Returns
  - {:ok, lead_id} on success
  - {:error, reason} on failure
  """
  @spec capture_lead(map()) :: {:ok, String.t()} | {:error, term()}
  def capture_lead(lead_data) do
    GenServer.call(__MODULE__, {:capture_lead, lead_data}, 5_000)
  end

  @doc """
  Lists all leads, optionally filtered by product.

  ## Parameters
  - opts: Keyword list of options
    - :product - Filter by product (optional)
    - :limit - Maximum number of leads (default: 100)
    - :offset - Offset for pagination (default: 0)

  ## Returns
  - List of lead maps
  """
  @spec list_leads(keyword()) :: [map()]
  def list_leads(opts \\ []) do
    GenServer.call(__MODULE__, {:list_leads, opts}, 5_000)
  end

  @doc """
  Gets lead counts by product.

  ## Returns
  - Map of product => count
  """
  @spec lead_counts() :: map()
  def lead_counts do
    GenServer.call(__MODULE__, :lead_counts, 5_000)
  end

  @doc """
  Exports leads to CSV format.

  ## Parameters
  - opts: Filter options (same as list_leads)

  ## Returns
  - CSV string
  """
  @spec export_csv(keyword()) :: String.t()
  def export_csv(opts \\ []) do
    leads = list_leads(opts)

    headers = ["ID", "Product", "Name", "Email", "Company", "Phone", "Use Case", "Submitted At"]

    rows =
      Enum.map(leads, fn lead ->
        Enum.map_join(
          [
            lead.id,
            lead.product,
            lead.name,
            lead.email,
            lead.company,
            lead.phone || "",
            lead.use_case || "",
            DateTime.to_iso8601(lead.submitted_at)
          ],
          ",",
          &escape_csv_field/1
        )
      end)

    Enum.join([Enum.join(headers, ",") | rows], "\n")
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for lead storage
    :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("[LeadStore] Initialized with ETS table #{@table_name}")

    {:ok, %{lead_count: 0}}
  end

  @impl true
  def handle_call({:capture_lead, lead_data}, _from, state) do
    lead_id = generate_lead_id()

    lead = %{
      id: lead_id,
      product: Map.get(lead_data, :product, "unknown"),
      name: Map.get(lead_data, :name, ""),
      email: Map.get(lead_data, :email, ""),
      company: Map.get(lead_data, :company, ""),
      phone: Map.get(lead_data, :phone),
      use_case: Map.get(lead_data, :use_case),
      submitted_at: Map.get(lead_data, :submitted_at) || DateTime.truncate(DateTime.utc_now(), :second),
      source: Map.get(lead_data, :source, "landing_page"),
      metadata: Map.get(lead_data, :metadata, %{})
    }

    :ets.insert(@table_name, {lead_id, lead})

    Logger.info("[LeadStore] Captured lead #{lead_id} for product #{lead.product}",
      lead_id: lead_id,
      product: lead.product,
      email: lead.email
    )

    # Broadcast to PubSub for real-time dashboard updates
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "leads:new",
      {:new_lead, lead}
    )

    {:reply, {:ok, lead_id}, %{state | lead_count: state.lead_count + 1}}
  end

  @impl true
  def handle_call({:list_leads, opts}, _from, state) do
    product_filter = Keyword.get(opts, :product)
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    leads =
      @table_name
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lead} -> lead end)
      |> filter_by_product(product_filter)
      |> Enum.sort_by(& &1.submitted_at, {:desc, DateTime})
      |> Enum.drop(offset)
      |> Enum.take(limit)

    {:reply, leads, state}
  end

  @impl true
  def handle_call(:lead_counts, _from, state) do
    counts =
      @table_name
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lead} -> lead.product end)
      |> Enum.reduce(%{}, fn product, acc ->
        Map.update(acc, product, 1, &(&1 + 1))
      end)

    {:reply, counts, state}
  end

  # Private Functions

  defp generate_lead_id do
    "lead_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp filter_by_product(leads, nil), do: leads

  defp filter_by_product(leads, product) do
    product_str = to_string(product)
    Enum.filter(leads, fn lead -> to_string(lead.product) == product_str end)
  end

  defp escape_csv_field(field) when is_binary(field) do
    if String.contains?(field, [",", "\"", "\n"]) do
      "\"" <> String.replace(field, "\"", "\"\"") <> "\""
    else
      field
    end
  end

  defp escape_csv_field(field), do: to_string(field)
end
