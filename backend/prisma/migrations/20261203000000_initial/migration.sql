CREATE TYPE "UserRole" AS ENUM ('ADMIN', 'KASIR');

CREATE TABLE "users" (
  "id" TEXT NOT NULL,
  "username" TEXT NOT NULL,
  "full_name" TEXT NOT NULL,
  "password_hash" TEXT NOT NULL,
  "role" "UserRole" NOT NULL DEFAULT 'KASIR',
  "is_active" BOOLEAN NOT NULL DEFAULT true,
  "refresh_token_hash" TEXT,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deleted_at" TIMESTAMP(3),
  CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "products" (
  "id" TEXT NOT NULL,
  "barcode" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "price" DECIMAL(14,2) NOT NULL,
  "stock" DECIMAL(14,3) NOT NULL DEFAULT 0,
  "unit" TEXT NOT NULL DEFAULT 'pcs',
  "category" TEXT,
  "cost_price" DECIMAL(14,2) NOT NULL DEFAULT 0,
  "min_stock" DECIMAL(14,3) NOT NULL DEFAULT 0,
  "is_active" BOOLEAN NOT NULL DEFAULT true,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deleted_at" TIMESTAMP(3),
  CONSTRAINT "products_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "transactions" (
  "id" TEXT NOT NULL,
  "transaction_number" TEXT NOT NULL,
  "client_transaction_id" TEXT,
  "user_id" TEXT NOT NULL,
  "total" DECIMAL(14,2) NOT NULL,
  "payment_amount" DECIMAL(14,2) NOT NULL,
  "change_amount" DECIMAL(14,2) NOT NULL,
  "payment_method" TEXT NOT NULL,
  "note" TEXT,
  "client_id" TEXT,
  "device_id" TEXT,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deleted_at" TIMESTAMP(3),
  CONSTRAINT "transactions_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "transaction_items" (
  "id" TEXT NOT NULL,
  "transaction_id" TEXT NOT NULL,
  "product_id" TEXT NOT NULL,
  "product_name" TEXT NOT NULL,
  "barcode" TEXT NOT NULL,
  "quantity" DECIMAL(14,3) NOT NULL,
  "unit_price" DECIMAL(14,2) NOT NULL,
  "subtotal" DECIMAL(14,2) NOT NULL,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deleted_at" TIMESTAMP(3),
  CONSTRAINT "transaction_items_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "stock_logs" (
  "id" TEXT NOT NULL,
  "external_id" TEXT,
  "product_id" TEXT NOT NULL,
  "user_id" TEXT,
  "change_type" TEXT NOT NULL,
  "quantity_change" DECIMAL(14,3) NOT NULL,
  "previous_stock" DECIMAL(14,3) NOT NULL,
  "new_stock" DECIMAL(14,3) NOT NULL,
  "reference_id" TEXT,
  "note" TEXT,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deleted_at" TIMESTAMP(3),
  CONSTRAINT "stock_logs_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "users_username_key" ON "users"("username");
CREATE UNIQUE INDEX "products_barcode_key" ON "products"("barcode");
CREATE UNIQUE INDEX "transactions_transaction_number_key" ON "transactions"("transaction_number");
CREATE UNIQUE INDEX "transactions_client_transaction_id_key" ON "transactions"("client_transaction_id");
CREATE UNIQUE INDEX "stock_logs_external_id_key" ON "stock_logs"("external_id");
CREATE INDEX "products_name_idx" ON "products"("name");
CREATE INDEX "products_category_idx" ON "products"("category");
CREATE INDEX "products_updated_at_idx" ON "products"("updated_at");
CREATE INDEX "transactions_created_at_idx" ON "transactions"("created_at");
CREATE INDEX "transactions_user_id_created_at_idx" ON "transactions"("user_id", "created_at");
CREATE INDEX "transactions_updated_at_idx" ON "transactions"("updated_at");
CREATE INDEX "transaction_items_transaction_id_idx" ON "transaction_items"("transaction_id");
CREATE INDEX "transaction_items_updated_at_idx" ON "transaction_items"("updated_at");
CREATE INDEX "stock_logs_product_id_created_at_idx" ON "stock_logs"("product_id", "created_at");
CREATE INDEX "stock_logs_updated_at_idx" ON "stock_logs"("updated_at");

ALTER TABLE "transactions" ADD CONSTRAINT "transactions_user_id_fkey"
  FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "transaction_items" ADD CONSTRAINT "transaction_items_transaction_id_fkey"
  FOREIGN KEY ("transaction_id") REFERENCES "transactions"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "transaction_items" ADD CONSTRAINT "transaction_items_product_id_fkey"
  FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "stock_logs" ADD CONSTRAINT "stock_logs_product_id_fkey"
  FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "stock_logs" ADD CONSTRAINT "stock_logs_user_id_fkey"
  FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;
