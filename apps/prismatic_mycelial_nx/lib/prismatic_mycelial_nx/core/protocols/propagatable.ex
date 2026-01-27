defprotocol PrismaticMycelialNx.Core.Protocols.Propagatable do
  @moduledoc """
  Protocol for signal propagation through mycelial networks.

  Defines the contract for entities that can propagate signals
  across the mycelial network with domain adaptation.

  ## Signal Propagation Model

  ```
  Source Node
       |
       v
  [Signal with strength]
       |
       +---> Domain A (adapted signal)
       |
       +---> Domain B (adapted signal)
       |
       +---> Domain C (adapted signal)
  ```

  ## Usage

      defimpl PrismaticMycelialNx.Core.Protocols.Propagatable, for: MyApp.Alert do
        def signal_type(_alert), do: :warning
        def signal_strength(alert), do: alert.severity / 10.0
        def propagation_domains(_alert), do: [:osint, :nabla]
        def adapt_for_domain(alert, :osint), do: %{alert | format: :osint_format}
        def adapt_for_domain(alert, :nabla), do: %{alert | format: :nabla_format}
      end

  ## Flow Integration

      signals
      |> Flow.from_enumerable()
      |> Flow.flat_map(fn signal ->
           domains = Propagatable.propagation_domains(signal)
           Enum.map(domains, &{&1, Propagatable.adapt_for_domain(signal, &1)})
         end)
      |> Flow.partition(key: fn {domain, _} -> domain end)
  """

  @doc """
  Returns the type of signal being propagated.

  ## Returns

  Atom representing the signal type (e.g., `:growth_opportunity`,
  `:contamination_warning`, `:pattern_emergence`).

  ## Examples

      iex> Propagatable.signal_type(%Alert{type: :security})
      :security
  """
  @spec signal_type(t()) :: atom()
  def signal_type(entity)

  @doc """
  Returns the signal strength (0.0 to 1.0).

  Higher strength signals propagate further and with more priority.

  ## Returns

  Float between 0.0 and 1.0.

  ## Examples

      iex> Propagatable.signal_strength(%Alert{severity: 8})
      0.8
  """
  @spec signal_strength(t()) :: float()
  def signal_strength(entity)

  @doc """
  Returns the list of domains this signal should propagate to.

  ## Returns

  List of domain atoms.

  ## Examples

      iex> Propagatable.propagation_domains(%Alert{})
      [:osint, :nabla, :catch]
  """
  @spec propagation_domains(t()) :: [atom()]
  def propagation_domains(entity)

  @doc """
  Adapts the signal for a specific domain.

  Different domains may require different signal formats or
  additional metadata.

  ## Parameters

  - `entity` - The signal to adapt
  - `domain` - Target domain

  ## Returns

  Adapted signal for the target domain.

  ## Examples

      iex> Propagatable.adapt_for_domain(%Alert{}, :osint)
      %Alert{format: :osint_format}
  """
  @spec adapt_for_domain(t(), atom()) :: t()
  def adapt_for_domain(entity, domain)
end

# Default implementation for Map
defimpl PrismaticMycelialNx.Core.Protocols.Propagatable, for: Map do
  def signal_type(entity) do
    Map.get(entity, :signal_type, :generic)
  end

  def signal_strength(entity) do
    Map.get(entity, :strength, 1.0)
  end

  def propagation_domains(entity) do
    Map.get(entity, :domains, [:default])
  end

  def adapt_for_domain(entity, domain) do
    Map.put(entity, :adapted_for, domain)
  end
end
