import Ecto.Query
alias Sparkline.Repo

# Update product mappings to use correct Dodo product IDs
Repo.query!(
  """
  UPDATE product_mappings
  SET product_id = CASE package_id
    WHEN 'starter' THEN 'pdt_0NVgfw3xekACXtEBDfnWf'
    WHEN 'pro' THEN 'pdt_0NW0UkePdYk623AZeRwpZ'
    ELSE product_id
  END
  WHERE provider = 'dodo'
  """
)

# Verify the changes
result = Repo.all(
  from(pm in "product_mappings",
    where: pm.provider == "dodo",
    select: {pm.package_id, pm.product_id, pm.environment},
    order_by: pm.package_id
  )
)

IO.puts("Updated product mappings:")
Enum.each(result, fn {package_id, product_id, environment} ->
  IO.puts("  #{package_id} -> #{product_id} (#{environment})")
end)