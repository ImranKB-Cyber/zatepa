CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TABLE IF NOT EXISTS admins (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL, email TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL,
  is_main BOOLEAN DEFAULT FALSE, region TEXT, districts TEXT[] DEFAULT '{}',
  fcm_token TEXT, created_at TIMESTAMPTZ DEFAULT now());
ALTER TABLE admins ADD COLUMN IF NOT EXISTS role TEXT;
UPDATE admins SET role=CASE WHEN is_main THEN 'super_admin' ELSE 'admin' END WHERE role IS NULL;
ALTER TABLE admins ALTER COLUMN role SET DEFAULT 'admin';

CREATE TABLE IF NOT EXISTS delivery_people (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL, phone TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL,
  region TEXT, district TEXT, is_free BOOLEAN DEFAULT TRUE, fcm_token TEXT,
  created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE IF NOT EXISTS customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT, phone TEXT UNIQUE, email TEXT UNIQUE, region TEXT, district TEXT, ward TEXT,
  fcm_token TEXT, created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE IF NOT EXISTS products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL, description TEXT, includes TEXT,
  retail_price NUMERIC NOT NULL, wholesale_price NUMERIC,
  image_url TEXT, is_personal_item BOOLEAN DEFAULT FALSE,
  regions TEXT[] DEFAULT '{}', districts TEXT[] DEFAULT '{}',
  avg_rating NUMERIC DEFAULT 0, rating_count INT DEFAULT 0, order_count INT DEFAULT 0,
  active BOOLEAN DEFAULT TRUE, created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE IF NOT EXISTS orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID REFERENCES customers(id), region TEXT, district TEXT, ward TEXT,
  address_note TEXT, total NUMERIC NOT NULL, price_mode TEXT DEFAULT 'retail',
  status TEXT DEFAULT 'placed', -- placed, assigned, on_progress, delivered
  payment_status TEXT DEFAULT 'pending', delivery_person_id UUID REFERENCES delivery_people(id),
  created_at TIMESTAMPTZ DEFAULT now(), delivered_at TIMESTAMPTZ);
CREATE TABLE IF NOT EXISTS order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES orders(id) ON DELETE CASCADE,
  product_id UUID REFERENCES products(id), qty INT NOT NULL, unit_price NUMERIC NOT NULL);
CREATE TABLE IF NOT EXISTS ratings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID REFERENCES products(id), customer_id UUID REFERENCES customers(id),
  stars INT CHECK (stars BETWEEN 1 AND 5), created_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(product_id, customer_id));
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_type TEXT, recipient_id UUID, title TEXT, body TEXT,
  read BOOLEAN DEFAULT FALSE, created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE IF NOT EXISTS messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID REFERENCES customers(id), from_customer BOOLEAN, body TEXT,
  created_at TIMESTAMPTZ DEFAULT now());
CREATE TABLE IF NOT EXISTS service_info (  -- admin-controlled content for the Uliza AI assistant
  id SERIAL PRIMARY KEY, title TEXT, content TEXT);
CREATE TABLE IF NOT EXISTS onboarding_steps ( -- admin-controlled onboarding
  id SERIAL PRIMARY KEY, position INT, title TEXT, body TEXT);

ALTER TABLE orders ADD COLUMN IF NOT EXISTS production_status TEXT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS batch_report TEXT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS produced_quantity NUMERIC;

CREATE TABLE IF NOT EXISTS stock (
  product_id UUID PRIMARY KEY REFERENCES products(id) ON DELETE CASCADE,
  quantity NUMERIC NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at TIMESTAMPTZ DEFAULT now());

CREATE TABLE IF NOT EXISTS stock_movements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID REFERENCES products(id) ON DELETE CASCADE,
  quantity NUMERIC NOT NULL,
  movement_type TEXT NOT NULL,
  reason TEXT,
  actor_id UUID,
  actor_role TEXT,
  created_at TIMESTAMPTZ DEFAULT now());

CREATE TABLE IF NOT EXISTS batch_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES orders(id) ON DELETE CASCADE,
  quantity NUMERIC NOT NULL CHECK (quantity >= 0),
  report TEXT,
  actor_id UUID,
  actor_role TEXT,
  created_at TIMESTAMPTZ DEFAULT now());

CREATE TABLE IF NOT EXISTS audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID,
  actor_role TEXT,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  details JSONB,
  created_at TIMESTAMPTZ DEFAULT now());
