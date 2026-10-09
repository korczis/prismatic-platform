defmodule Prismatic.MA.Types do
  @moduledoc """
  Type definitions for M&A Due Diligence reports.

  Based on ORLEN spec - all data fetched from CZ registries at runtime.
  """

  @type subject_ref :: %{
          required(:name) => String.t() | nil,
          required(:ico) => String.t() | nil,
          required(:confidence) => float() | nil,
          # The public register's own identifier and deletion state, present
          # when the subject was resolved through or.justice.cz.
          optional(:subjekt_id) => String.t(),
          optional(:struck_off) => boolean(),
          # Name resolution only: the register cut its candidate list off.
          optional(:candidates_truncated) => boolean()
        }

  @typedoc """
  What one data source contributed to a report.

  `status: :unavailable` means the source could not be read; its `records`
  are then empty because nothing is known, not because nothing exists.
  `:partial` means part was read: for the commercial register, the subject
  was found but its current extract could not be read; for a legal source,
  the source stated more records than it returned (`records` holds those it
  did). The commercial register entry also carries the parsed `:extract` (or
  `nil`).
  """
  @type source_result :: %{
          required(:status) => :ok | :partial | :unavailable,
          required(:records) => [map()],
          required(:error) => String.t() | nil,
          optional(:extract) => map() | nil
        }

  @type company :: %{
          name: String.t(),
          ico: String.t(),
          legal_form: String.t() | nil,
          address: String.t() | nil,
          nace: [String.t()],
          registration: %{
            required(:registry) => String.t(),
            required(:court) => String.t() | nil,
            required(:file_number) => String.t() | nil,
            required(:since) => Date.t() | nil,
            optional(:subjekt_id) => String.t() | nil,
            optional(:state) => String.t() | nil
          },
          officers: [%{name: String.t(), role: String.t(), since: Date.t() | nil}],
          owners: [
            %{
              required(:name) => String.t(),
              required(:share) => float() | nil,
              optional(:ico) => String.t() | nil
            }
          ],
          history: [%{date: Date.t(), event: String.t()}]
        }

  @type legal :: %{
          insolvencies: [map()],
          cases: [map()],
          enforcement: [map()]
        }

  @typedoc """
  Only legal findings are scored. `legal` is `nil` when no legal source was
  read, and a lower bound when `legal_sources_read` is not all three. There
  is no corporate score: nothing computes one.

  `risk_level: :incomplete` — at least one source (the commercial register
  included) could not be read, or was only partly read, and the sources that
  did answer do not by themselves justify `:high`.
  """
  @type risk :: %{
          legal: non_neg_integer() | nil,
          legal_sources_read: [atom()],
          risk_level: :low | :medium | :high | :incomplete,
          unavailable_sources: [atom()],
          partial_sources: [atom()]
        }

  @type report :: %{
          subject: company(),
          legal: legal(),
          risk: risk(),
          red_flags: [String.t()],
          generated_at: DateTime.t(),
          sources: %{optional(atom()) => source_result()}
        }
end
