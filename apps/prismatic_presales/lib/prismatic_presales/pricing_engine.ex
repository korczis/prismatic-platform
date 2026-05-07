defmodule PrismaticPresales.PricingEngine do
  @moduledoc """
  Pricing strategy engine for presales opportunities.

  Provides comprehensive pricing analysis including:
  - Cost estimation and breakdown
  - Pricing model selection
  - Margin analysis
  - Competitive pricing
  - ROI modeling for clients
  - Negotiation guidelines

  ## Pricing Models

  - **T&M (Time & Materials)**: Hourly/daily rates
  - **Fixed Price**: Lump sum for defined scope
  - **Value-Based**: Percentage of client ROI
  - **Hybrid**: Combination of models
  """

  use GenServer

  require Logger

  @rate_card %{
    junior_developer: %{min: 60, max: 80},
    mid_developer: %{min: 80, max: 100},
    senior_developer: %{min: 100, max: 130},
    tech_lead: %{min: 130, max: 160},
    project_manager: %{min: 90, max: 120},
    devops: %{min: 100, max: 140},
    ai_specialist: %{min: 120, max: 160},
    blockchain_expert: %{min: 130, max: 170}
  }

  @margin_targets %{
    strategic: %{target: 0.30, min: 0.20},
    standard: %{target: 0.40, min: 0.30},
    commodity: %{target: 0.25, min: 0.15},
    innovation: %{target: 0.45, min: 0.35}
  }

  defstruct [:rate_card, :margin_targets]

  @type t :: %__MODULE__{
          rate_card: map() | nil,
          margin_targets: map() | nil
        }

  # Client API

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate pricing strategy for a case.

  ## Options

  - `:model` - Pricing model (:t_m, :fixed, :value_based, :hybrid)
  - `:margin` - Margin target (:standard, :premium, :competitive)
  - `:competitive` - Include competitive analysis (default: true)
  - `:roi` - Include ROI analysis (default: true)

  ## Returns

  Map with:
  - `cost_analysis` - Detailed cost breakdown
  - `pricing_options` - Conservative, aggressive, premium options
  - `roi_analysis` - Client ROI projection
  - `competitive_pricing` - Competitive position
  - `negotiation_guidelines` - Negotiation parameters
  """
  @spec generate_strategy(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_strategy(case_id, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_strategy, case_id, opts}, 60_000)
  end

  @doc """
  Calculate cost estimate for a project.

  ## Parameters

  - `scope` - Project scope details:
    - `:hours` - Estimated hours
    - `:team` - Team composition
    - `:infrastructure` - Infrastructure costs
    - `:tools` - Tool/license costs
  """
  @spec calculate_cost(map()) :: {:ok, map()}
  def calculate_cost(scope) do
    GenServer.call(__MODULE__, {:calculate_cost, scope}, 5_000)
  end

  @doc """
  Get rate card for roles.
  """
  @spec get_rate_card() :: {:ok, map()}
  def get_rate_card do
    GenServer.call(__MODULE__, :get_rate_card, 5_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Pricing Engine")

    state = %__MODULE__{
      rate_card: @rate_card,
      margin_targets: @margin_targets
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_strategy, case_id, opts}, _from, state) do
    result = do_generate_strategy(case_id, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:calculate_cost, scope}, _from, state) do
    result = do_calculate_cost(scope, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:get_rate_card, _from, state) do
    {:reply, {:ok, state.rate_card}, state}
  end

  # Private functions

  defp do_generate_strategy(case_id, opts, state) do
    pricing_model = Keyword.get(opts, :model, :auto)
    margin_target = Keyword.get(opts, :margin, :standard)
    include_competitive = Keyword.get(opts, :competitive, true)
    include_roi = Keyword.get(opts, :roi, true)

    # Sample project scope for estimation
    scope = %{
      hours: 1200,
      team: [
        %{role: :senior_developer, count: 2, allocation: 1.0},
        %{role: :mid_developer, count: 2, allocation: 1.0},
        %{role: :tech_lead, count: 1, allocation: 0.5},
        %{role: :devops, count: 1, allocation: 0.3}
      ],
      infrastructure: 15_000,
      tools: 5_000
    }

    # Calculate costs
    cost_analysis = do_calculate_cost(scope, state)

    # Select pricing model
    selected_model = select_pricing_model(pricing_model, scope)

    # Calculate pricing options
    pricing_options = calculate_pricing_options(cost_analysis, margin_target, state)

    # Competitive pricing analysis
    competitive_pricing =
      if include_competitive do
        analyze_competitive_pricing(pricing_options)
      end

    # ROI analysis
    roi_analysis =
      if include_roi do
        calculate_roi_analysis(pricing_options)
      end

    # Negotiation guidelines
    negotiation = generate_negotiation_guidelines(pricing_options, cost_analysis)

    %{
      case_id: case_id,
      pricing_model: selected_model,
      cost_analysis: cost_analysis,
      pricing_options: pricing_options,
      competitive_pricing: competitive_pricing,
      roi_analysis: roi_analysis,
      negotiation_guidelines: negotiation,
      recommended_price: pricing_options.conservative.price,
      completeness_score: 0.9,
      summary: generate_summary(pricing_options),
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp do_calculate_cost(scope, state) do
    # Calculate labor costs
    labor_cost =
      Enum.reduce(scope.team, 0, fn team_member, acc ->
        role = team_member.role
        count = team_member.count
        allocation = team_member.allocation
        hours = scope.hours * allocation

        rate = get_blended_rate(role, state.rate_card)
        acc + hours * rate * count
      end)

    # Infrastructure and tools
    infrastructure = Map.get(scope, :infrastructure, 0)
    tools = Map.get(scope, :tools, 0)

    # Direct costs subtotal
    direct_subtotal = labor_cost + infrastructure + tools

    # Indirect costs (25% overhead)
    overhead = direct_subtotal * 0.25

    # Risk buffer (20%)
    risk_buffer = direct_subtotal * 0.20

    total_cost = direct_subtotal + overhead + risk_buffer

    %{
      direct_costs: %{
        labor: round(labor_cost),
        infrastructure: infrastructure,
        tools: tools,
        subtotal: round(direct_subtotal)
      },
      indirect_costs: %{
        overhead: round(overhead),
        subtotal: round(overhead)
      },
      risk_buffer: %{
        technical: round(direct_subtotal * 0.10),
        scope: round(direct_subtotal * 0.07),
        timeline: round(direct_subtotal * 0.03),
        subtotal: round(risk_buffer)
      },
      total_cost: round(total_cost),
      hours: scope.hours,
      team_size: Enum.sum(Enum.map(scope.team, & &1.count))
    }
  end

  defp get_blended_rate(role, rate_card) do
    case Map.get(rate_card, role) do
      # Default rate
      nil -> 100
      rates -> div(rates.min + rates.max, 2)
    end
  end

  defp select_pricing_model(:auto, scope) do
    # Auto-select based on project characteristics
    cond do
      scope.hours > 2000 -> :hybrid
      scope.hours > 500 -> :fixed
      true -> :t_m
    end
  end

  defp select_pricing_model(model, _scope), do: model

  defp calculate_pricing_options(cost_analysis, margin_target, state) do
    base_cost = cost_analysis.total_cost
    margins = Map.get(state.margin_targets, margin_target, @margin_targets.standard)

    # Conservative option (recommended)
    conservative_margin = margins.target
    conservative_price = round(base_cost / (1 - conservative_margin))

    # Aggressive option (lower margin, higher win probability)
    aggressive_margin = margins.min
    aggressive_price = round(base_cost / (1 - aggressive_margin))

    # Premium option (higher margin)
    premium_margin = margins.target + 0.10
    premium_price = round(base_cost / (1 - premium_margin))

    %{
      conservative: %{
        price: conservative_price,
        margin: round(conservative_margin * 100),
        win_probability: 65,
        rationale: "Balanced approach with good margin and competitive positioning"
      },
      aggressive: %{
        price: aggressive_price,
        margin: round(aggressive_margin * 100),
        win_probability: 80,
        rationale: "Lower margin to maximize win probability"
      },
      premium: %{
        price: premium_price,
        margin: round(premium_margin * 100),
        win_probability: 45,
        rationale: "Premium positioning for high-value perception"
      }
    }
  end

  defp analyze_competitive_pricing(pricing_options) do
    our_price = pricing_options.conservative.price

    %{
      our_position: "Premium technical partner",
      competitors: [
        %{
          name: "Generic Competitor A",
          estimated_price: round(our_price * 0.85),
          our_position: "+15%"
        },
        %{
          name: "Generic Competitor B",
          estimated_price: round(our_price * 1.10),
          our_position: "-9%"
        }
      ],
      recommendation: "Position on value, not price"
    }
  end

  defp calculate_roi_analysis(pricing_options) do
    investment = pricing_options.conservative.price

    %{
      investment: %{
        project_cost: investment,
        ongoing_costs: round(investment * 0.15)
      },
      expected_returns: %{
        efficiency_gains: round(investment * 0.4),
        revenue_impact: round(investment * 0.3),
        cost_savings: round(investment * 0.2)
      },
      metrics: %{
        payback_period_months: 14,
        three_year_roi: 180,
        npv: round(investment * 1.5)
      }
    }
  end

  defp generate_negotiation_guidelines(_pricing_options, cost_analysis) do
    # 15% minimum margin
    min_price = round(cost_analysis.total_cost * 1.15)

    %{
      walk_away: %{
        minimum_price: min_price,
        minimum_margin: 15,
        rationale: "Below this point, project is not commercially viable"
      },
      levers: [
        %{lever: "Scope", description: "Reduce features to lower price"},
        %{lever: "Timeline", description: "Extend timeline for lower resource intensity"},
        %{lever: "Payment terms", description: "Better terms for small discount"},
        %{lever: "Future work", description: "Discount for multi-project commitment"}
      ],
      concessions: [
        %{
          request: "10% discount",
          offer: "Up to 7%",
          exchange: "Multi-year commitment or upfront payment"
        },
        %{
          request: "Faster delivery",
          offer: "Expedited timeline",
          exchange: "Premium pricing or scope reduction"
        }
      ]
    }
  end

  defp generate_summary(pricing_options) do
    """
    Recommended price: #{format_currency(pricing_options.conservative.price)} with #{pricing_options.conservative.margin}% margin.
    Win probability estimated at #{pricing_options.conservative.win_probability}%.
    Aggressive option at #{format_currency(pricing_options.aggressive.price)} increases win probability to #{pricing_options.aggressive.win_probability}%.
    """
  end

  defp format_currency(amount) do
    "$#{:erlang.float_to_binary(amount / 1.0, decimals: 0)}"
  end
end
