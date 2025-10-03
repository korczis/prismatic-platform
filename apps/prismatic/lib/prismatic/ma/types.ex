defmodule Prismatic.MA.Types do
  @moduledoc """
  Type definitions for M&A Due Diligence reports.

  Based on ORLEN spec - all data fetched from CZ registries at runtime.
  """

  @type subject_ref :: %{
          name: String.t() | nil,
          ico: String.t() | nil,
          confidence: float() | nil
        }

  @type company :: %{
          name: String.t(),
          ico: String.t(),
          legal_form: String.t() | nil,
          address: String.t() | nil,
          nace: [String.t()],
          registration: %{
            registry: String.t(),
            court: String.t() | nil,
            file_number: String.t() | nil,
            since: Date.t() | nil
          },
          officers: [%{name: String.t(), role: String.t(), since: Date.t() | nil}],
          owners: [%{name: String.t(), share: float() | nil}],
          history: [%{date: Date.t(), event: String.t()}]
        }

  @type legal :: %{
          insolvencies: [map()],
          cases: [map()],
          enforcement: [map()]
        }

  @type risk :: %{
          corporate: non_neg_integer(),
          legal: non_neg_integer(),
          composite: non_neg_integer(),
          risk_level: :low | :medium | :high
        }

  @type report :: %{
          subject: company(),
          legal: legal(),
          risk: risk(),
          red_flags: [String.t()],
          generated_at: DateTime.t(),
          sources: map()
        }
end
