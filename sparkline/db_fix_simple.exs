# Simple SQL update without Ecto queries
import Ecto.Query
alias Sparkline.Repo

# Direct SQL update
{:ok, _} =
  Repo.query(
    "UPDATE product_mappings SET product_id = CASE package_id WHEN 'starter' THEN 'pdt_0NVgfw3xekACXtEBDfnWf' WHEN 'pro' THEN 'pdt_0NW0UkePdYk623AZeRwpZ' ELSE product_id END WHERE provider = 'dodo'"
  )

# Simple verification
{:ok, result} =
  Repo.query(
    "SELECT package_id, product_id, environment FROM product_mappings WHERE provider = 'dodo' ORDER BY package_id"
  )

IO.puts("Updated product mappings:")

result.rows
|> Enum.each(fn [package_id, product_id, environment] ->
  IO.puts("  #{package_id} -> #{product_id} (#{environment})")
end)
