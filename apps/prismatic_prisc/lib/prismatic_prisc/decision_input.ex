defmodule PrismaticPrisc.DecisionInput do
  @moduledoc """
  Decision input for life/death determination.

  Decision inputs are signals that contribute to the life/death
  probability calculation. Each input type has a weight that
  determines its influence on the final score.

  ## Input Types and Weights

  | Type | Weight | Source | Description |
  |------|--------|--------|-------------|
  | `:official_record` | 1.0 | Official | Death certificate, hospital records |
  | `:obituary_detection` | 0.9 | OSINT | Automated news/obituary scanning |
  | `:family_contact` | 0.85 | Family | Pre-registered family member report |
  | `:guardian_report` | 0.8 | Guardian | Guardian-provided information |
  | `:employer_notification` | 0.7 | Work | Workplace report |
  | `:social_silence` | 0.3 | Social | No social media activity |
  | `:email_bounce` | 0.2 | Email | Known addresses bouncing |

  ## Scoring Thresholds

  | Score Range | Interpretation | System Action |
  |-------------|----------------|---------------|
  | 0.0 - 0.3 | Likely alive | Maintain ALIVE state |
  | 0.3 - 0.5 | Uncertain | Enhanced monitoring |
  | 0.5 - 0.7 | Probably deceased | PENDING state valid |
  | 0.7 - 1.0 | Confirmed deceased | FINALIZING authorized |

  ## Usage

      input = DecisionInput.new(:guardian_report, 0.85, %{guardian: :linh, notes: "..."})
      {:ok, 0.75} = PrismaticPrisc.submit_decision_input(input)

  """

  @type input_type ::
          :obituary_detection
          | :social_silence
          | :email_bounce
          | :guardian_report
          | :official_record
          | :employer_notification
          | :family_contact

  @type t :: %__MODULE__{
          type: input_type(),
          death_probability: float(),
          weight: float(),
          source: String.t() | nil,
          evidence: map(),
          verified_by: list(atom()),
          received_at: DateTime.t()
        }

  defstruct [
    :type,
    :death_probability,
    :weight,
    :source,
    :verified_by,
    :received_at,
    evidence: %{}
  ]

  @weights %{
    official_record: 1.0,
    obituary_detection: 0.9,
    family_contact: 0.85,
    guardian_report: 0.8,
    employer_notification: 0.7,
    social_silence: 0.3,
    email_bounce: 0.2
  }

  @doc """
  Creates a new decision input.

  ## Parameters

  - `type` - The type of input (see module docs for valid types)
  - `death_probability` - Estimated probability of death (0.0 - 1.0)
  - `evidence` - Map containing supporting evidence

  ## Examples

      iex> DecisionInput.new(:guardian_report, 0.85, %{guardian: :linh})
      %DecisionInput{type: :guardian_report, death_probability: 0.85, ...}

  """
  @spec new(input_type(), float(), map()) :: t()
  def new(type, death_probability, evidence \\ %{}) do
    %__MODULE__{
      type: type,
      death_probability: clamp_probability(death_probability),
      weight: Map.get(@weights, type, 0.5),
      evidence: evidence,
      verified_by: [],
      received_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates an official record input (death certificate, etc.)
  """
  @spec from_official_record(map()) :: t()
  def from_official_record(evidence) do
    new(:official_record, 1.0, evidence)
  end

  @doc """
  Creates a guardian report input.
  """
  @spec from_guardian(atom(), float(), String.t()) :: t()
  def from_guardian(guardian_id, death_probability, notes) do
    new(:guardian_report, death_probability, %{
      guardian: guardian_id,
      notes: notes,
      reported_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates a family contact input.
  """
  @spec from_family(String.t(), float(), map()) :: t()
  def from_family(contact_name, death_probability, details) do
    new(:family_contact, death_probability, %{
      contact_name: contact_name,
      details: details,
      reported_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates an obituary detection input.
  """
  @spec from_obituary(String.t(), map()) :: t()
  def from_obituary(source_url, metadata) do
    new(:obituary_detection, 0.9, %{
      source_url: source_url,
      metadata: metadata,
      detected_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates a social silence input.
  """
  @spec from_social_silence(non_neg_integer(), list(String.t())) :: t()
  def from_social_silence(days_silent, platforms) do
    probability = calculate_silence_probability(days_silent)

    new(:social_silence, probability, %{
      days_silent: days_silent,
      platforms: platforms,
      detected_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates an email bounce input.
  """
  @spec from_email_bounce(list(String.t()), map()) :: t()
  def from_email_bounce(bounced_addresses, details) do
    new(:email_bounce, 0.3, %{
      bounced_addresses: bounced_addresses,
      details: details,
      detected_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates an employer notification input.
  """
  @spec from_employer(String.t(), float(), map()) :: t()
  def from_employer(employer_name, death_probability, details) do
    new(:employer_notification, death_probability, %{
      employer_name: employer_name,
      details: details,
      reported_at: DateTime.utc_now()
    })
  end

  @doc """
  Returns the weight for an input type.
  """
  @spec weight_for(input_type()) :: float()
  def weight_for(type) do
    Map.get(@weights, type, 0.5)
  end

  @doc """
  Validates a decision input.
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{} = input) do
    cond do
      not valid_type?(input.type) ->
        {:error, :invalid_type}

      not valid_probability?(input.death_probability) ->
        {:error, :invalid_probability}

      true ->
        :ok
    end
  end

  @doc """
  Marks an input as verified by a guardian.
  """
  @spec verify(t(), atom()) :: t()
  def verify(%__MODULE__{} = input, guardian_id) do
    if guardian_id in input.verified_by do
      input
    else
      %{input | verified_by: [guardian_id | input.verified_by]}
    end
  end

  @doc """
  Calculates aggregated death probability from multiple inputs.

  Uses weighted average of all inputs.

  ## Examples

      iex> inputs = [input1, input2, input3]
      iex> DecisionInput.calculate_aggregate_probability(inputs)
      0.75

  """
  @spec calculate_aggregate_probability(list(t())) :: float()
  def calculate_aggregate_probability([]), do: 0.0

  def calculate_aggregate_probability(inputs) do
    {weighted_sum, total_weight} =
      Enum.reduce(inputs, {0.0, 0.0}, fn input, {sum, weight} ->
        {sum + input.weight * input.death_probability, weight + input.weight}
      end)

    if total_weight > 0 do
      weighted_sum / total_weight
    else
      0.0
    end
  end

  @doc """
  Interprets a probability score.

  Returns the interpretation category based on thresholds.

  ## Examples

      iex> DecisionInput.interpret_probability(0.15)
      :likely_alive

      iex> DecisionInput.interpret_probability(0.85)
      :confirmed_deceased

  """
  @spec interpret_probability(float()) :: atom()
  def interpret_probability(probability) when probability < 0.3, do: :likely_alive
  def interpret_probability(probability) when probability < 0.5, do: :uncertain
  def interpret_probability(probability) when probability < 0.7, do: :probably_deceased
  def interpret_probability(_probability), do: :confirmed_deceased

  # Private functions

  defp clamp_probability(p) when p < 0.0, do: 0.0
  defp clamp_probability(p) when p > 1.0, do: 1.0
  defp clamp_probability(p), do: p

  defp valid_type?(type) do
    type in [
      :obituary_detection,
      :social_silence,
      :email_bounce,
      :guardian_report,
      :official_record,
      :employer_notification,
      :family_contact
    ]
  end

  defp valid_probability?(p) when is_float(p) and p >= 0.0 and p <= 1.0, do: true
  defp valid_probability?(_), do: false

  defp calculate_silence_probability(days) when days < 7, do: 0.1
  defp calculate_silence_probability(days) when days < 14, do: 0.2
  defp calculate_silence_probability(days) when days < 21, do: 0.3
  defp calculate_silence_probability(days) when days < 30, do: 0.4
  defp calculate_silence_probability(_days), do: 0.5
end
