ALTER TABLE "products"
  ADD CONSTRAINT "products_price_nonnegative" CHECK ("price" >= 0),
  ADD CONSTRAINT "products_stock_nonnegative" CHECK ("stock" >= 0),
  ADD CONSTRAINT "products_cost_price_nonnegative" CHECK ("cost_price" >= 0),
  ADD CONSTRAINT "products_min_stock_nonnegative" CHECK ("min_stock" >= 0);

ALTER TABLE "transactions"
  ADD CONSTRAINT "transactions_total_nonnegative" CHECK ("total" >= 0),
  ADD CONSTRAINT "transactions_payment_amount_nonnegative" CHECK ("payment_amount" >= 0),
  ADD CONSTRAINT "transactions_change_amount_nonnegative" CHECK ("change_amount" >= 0),
  ADD CONSTRAINT "transactions_payment_covers_total" CHECK ("payment_amount" >= "total"),
  ADD CONSTRAINT "transactions_change_matches_payment" CHECK ("change_amount" = "payment_amount" - "total"),
  ADD CONSTRAINT "transactions_payment_method_valid" CHECK (
    "payment_method" IN ('cash', 'card', 'transfer', 'e_wallet', 'other')
  );

ALTER TABLE "transaction_items"
  ADD CONSTRAINT "transaction_items_quantity_positive" CHECK ("quantity" > 0),
  ADD CONSTRAINT "transaction_items_unit_price_nonnegative" CHECK ("unit_price" >= 0),
  ADD CONSTRAINT "transaction_items_subtotal_nonnegative" CHECK ("subtotal" >= 0);

ALTER TABLE "stock_logs"
  ADD CONSTRAINT "stock_logs_previous_stock_nonnegative" CHECK ("previous_stock" >= 0),
  ADD CONSTRAINT "stock_logs_new_stock_nonnegative" CHECK ("new_stock" >= 0),
  ADD CONSTRAINT "stock_logs_quantity_change_nonzero" CHECK ("quantity_change" <> 0),
  ADD CONSTRAINT "stock_logs_change_type_valid" CHECK (
    "change_type" IN ('sale', 'in', 'out', 'adjustment')
  ),
  ADD CONSTRAINT "stock_logs_change_direction_valid" CHECK (
    ("change_type" = 'sale' AND "quantity_change" < 0)
    OR ("change_type" = 'in' AND "quantity_change" > 0)
    OR ("change_type" = 'out' AND "quantity_change" < 0)
    OR ("change_type" = 'adjustment')
  ),
  ADD CONSTRAINT "stock_logs_new_stock_matches_change" CHECK (
    "new_stock" = "previous_stock" + "quantity_change"
  );
