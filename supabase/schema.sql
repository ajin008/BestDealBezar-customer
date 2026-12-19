-- ============================================================================
-- BestDealBazar / Adithya Trading — Complete shared Supabase schema
-- ----------------------------------------------------------------------------
-- Used by BOTH apps against ONE Supabase project:
--   • Admin app    (adithya-trading)          → browser client + service role
--   • Customer app (BestDealBazar-customer)   → API routes (service role)
--
-- HOW TO USE:
--   1. Open your NEW Supabase project → SQL Editor → New query.
--   2. Paste this whole file and click "Run".
--   3. Create your admin user in Authentication → Users → Add user
--      (enable "Auto Confirm User"), then run the INSERT at the bottom.
--
-- This file is safe to run more than once.
-- DO NOT run it against the old production project.
-- ============================================================================

create extension if not exists pgcrypto;

-- ─── Preflight safety check ──────────────────────────────────────────────────
-- Abort if `public.categories` already exists with a foreign structure
-- (e.g. accidentally running this on the wrong Supabase project).
do $$
begin
  if exists (
    select 1 from information_schema.tables
    where table_schema = 'public' and table_name = 'categories'
  ) and not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'categories' and column_name = 'slug'
  ) then
    raise exception 'public.categories already exists but is not a BestDealBazar table (missing slug column). This looks like the wrong Supabase project — aborting.';
  end if;
end $$;

-- ─── Helper: auto-update updated_at ──────────────────────────────────────────

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ─── Tables ──────────────────────────────────────────────────────────────────

-- Admin users (only rows here can access the admin panel)
create table if not exists public.admin_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- Customer profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text,
  email text,
  phone text,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Customer delivery addresses
create table if not exists public.addresses (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  label text not null default 'Home',
  recipient_name text not null,
  phone text not null,
  address_line text not null,
  city text not null default 'Kozhikode',
  pincode text not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  image_url text,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  sku text,
  category_id uuid references public.categories(id) on delete set null,
  short_description text,
  full_description text,
  unit text not null default 'piece',
  actual_price numeric(10, 2) not null default 0,
  selling_price numeric(10, 2) not null default 0,
  tax_percent numeric(5, 2) not null default 0,
  stock_quantity integer not null default 0,
  low_stock_threshold integer not null default 5,
  weight_grams integer,
  is_active boolean not null default true,
  is_featured boolean not null default false,
  is_new_arrival boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- NOTE: is_primary is read by the customer product detail / SEO pages.
-- The admin panel inserts images without it, so it defaults to false.
create table if not exists public.product_images (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  url text not null,
  is_primary boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

-- Coupons: admin stores type as 'percentage' or 'flat'.
-- The customer API treats any non-'flat' type as a percentage coupon.
create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  description text,
  type text not null default 'percentage'
    check (type in ('percentage', 'flat')),
  discount_value numeric(10, 2) not null default 0,
  min_order_amount numeric(10, 2) not null default 0,
  max_discount_amount numeric(10, 2),
  usage_limit integer,
  usage_count integer not null default 0,
  valid_from timestamptz not null default now(),
  valid_until timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- Orders: customer_email is nullable because the customer site may send null
-- for users without an email address.
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  customer_name text not null,
  customer_email text,
  customer_phone text not null,
  delivery_address text not null,
  delivery_city text not null default 'Kozhikode',
  delivery_pincode text not null,
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'out_for_delivery', 'delivered', 'cancelled')),
  payment_method text not null
    check (payment_method in ('cod', 'razorpay')),
  payment_status text not null default 'pending'
    check (payment_status in ('pending', 'paid', 'failed', 'refunded')),
  subtotal numeric(10, 2) not null default 0,
  discount_amount numeric(10, 2) not null default 0,
  delivery_fee numeric(10, 2) not null default 0,
  total_amount numeric(10, 2) not null default 0,
  coupon_code text,
  notes text,
  delivered_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid not null references public.products(id),
  product_name text not null,
  product_image_url text,
  quantity integer not null default 1 check (quantity > 0),
  unit_price numeric(10, 2) not null,
  total_price numeric(10, 2) not null,
  created_at timestamptz not null default now()
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  method text not null check (method in ('cod', 'razorpay')),
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'failed', 'refunded')),
  amount numeric(10, 2) not null,
  razorpay_order_id text,
  razorpay_payment_id text,
  razorpay_signature text,
  collected_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Customer return / refund requests (damaged / wrong / missing items, 7 days)
create table if not exists public.return_requests (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  customer_email text,
  customer_name text not null,
  reason_type text not null check (reason_type in ('damaged', 'wrong_item', 'missing_item')),
  reason text not null,
  status text not null default 'requested'
    check (status in ('requested', 'approved', 'rejected', 'refunded')),
  admin_note text,
  refund_amount numeric(10, 2) not null default 0 check (refund_amount >= 0),
  approved_at timestamptz,
  rejected_at timestamptz,
  refunded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.return_items (
  id uuid primary key default gen_random_uuid(),
  return_request_id uuid not null references public.return_requests(id) on delete cascade,
  order_item_id uuid not null references public.order_items(id) on delete cascade,
  product_id uuid not null references public.products(id),
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(10, 2) not null check (unit_price >= 0),
  refund_amount numeric(10, 2) not null check (refund_amount >= 0),
  restocked boolean not null default false,
  created_at timestamptz not null default now()
);

-- Single-row table with store configuration (both apps use .single())
create table if not exists public.store_settings (
  id uuid primary key default '00000000-0000-0000-0000-000000000001'::uuid
    check (id = '00000000-0000-0000-0000-000000000001'::uuid),
  flat_delivery_charge numeric(10, 2) not null default 60,
  free_delivery_above numeric(10, 2) not null default 1000,
  default_tax_percent numeric(5, 2) not null default 0,
  is_cod_enabled boolean not null default true,
  is_online_payment_enabled boolean not null default false,
  updated_at timestamptz not null default now()
);

-- ─── Compatibility adjustments (for partially-applied schemas) ───────────────

alter table public.product_images
  add column if not exists is_primary boolean not null default false;
alter table public.orders
  alter column customer_email drop not null;
alter table public.products
  alter column sku drop not null;
alter table public.products
  alter column category_id drop not null;
alter table public.order_items
  add column if not exists created_at timestamptz not null default now();
alter table public.orders
  add column if not exists delivered_at timestamptz;
update public.orders
set delivered_at = updated_at
where status = 'delivered' and delivered_at is null;

-- Older customer schema used ('flat','percent'); admin uses ('percentage','flat')
alter table public.coupons drop constraint if exists coupons_type_check;
alter table public.coupons
  add constraint coupons_type_check check (type in ('percentage', 'flat'));

-- ─── Indexes ─────────────────────────────────────────────────────────────────

create index if not exists idx_products_category_id on public.products(category_id);
create index if not exists idx_products_is_active on public.products(is_active);
create index if not exists idx_products_featured on public.products(is_featured) where is_featured = true;
create index if not exists idx_products_new_arrival on public.products(is_new_arrival) where is_new_arrival = true;
create index if not exists idx_products_created_at on public.products(created_at desc);
create index if not exists idx_products_selling_price on public.products(selling_price);

create index if not exists idx_product_images_product_id on public.product_images(product_id, sort_order);
create index if not exists idx_categories_active on public.categories(is_active, sort_order);

create index if not exists idx_profiles_email on public.profiles(email);
create index if not exists idx_addresses_profile_id on public.addresses(profile_id);

create index if not exists idx_orders_created_at on public.orders(created_at desc);
create index if not exists idx_orders_status on public.orders(status);
create index if not exists idx_orders_customer_email on public.orders(customer_email);
create index if not exists idx_orders_customer_phone on public.orders(customer_phone);

create index if not exists idx_order_items_order_id on public.order_items(order_id);
create index if not exists idx_order_items_product_id on public.order_items(product_id);

create index if not exists idx_payments_order_id on public.payments(order_id);
drop index if exists public.idx_payments_razorpay_order_id;
create unique index if not exists idx_payments_razorpay_order_id
  on public.payments(razorpay_order_id)
  where razorpay_order_id is not null;

create index if not exists idx_return_requests_order_id on public.return_requests(order_id);
create index if not exists idx_return_requests_status on public.return_requests(status);
create index if not exists idx_return_requests_customer_email on public.return_requests(customer_email);
create index if not exists idx_return_items_request_id on public.return_items(return_request_id);
create index if not exists idx_return_items_order_item_id on public.return_items(order_item_id);

-- ─── updated_at triggers ─────────────────────────────────────────────────────

drop trigger if exists set_products_updated_at on public.products;
create trigger set_products_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

drop trigger if exists set_orders_updated_at on public.orders;
create trigger set_orders_updated_at
  before update on public.orders
  for each row execute function public.set_updated_at();

drop trigger if exists set_payments_updated_at on public.payments;
create trigger set_payments_updated_at
  before update on public.payments
  for each row execute function public.set_updated_at();

drop trigger if exists set_store_settings_updated_at on public.store_settings;
create trigger set_store_settings_updated_at
  before update on public.store_settings
  for each row execute function public.set_updated_at();

drop trigger if exists set_profiles_updated_at on public.profiles;
create trigger set_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists set_addresses_updated_at on public.addresses;
create trigger set_addresses_updated_at
  before update on public.addresses
  for each row execute function public.set_updated_at();

drop trigger if exists set_return_requests_updated_at on public.return_requests;
create trigger set_return_requests_updated_at
  before update on public.return_requests
  for each row execute function public.set_updated_at();

-- ─── Auto-create customer profile when a new auth user signs up ──────────────

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, name, email, phone, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name'),
    new.email,
    coalesce(new.phone, new.raw_user_meta_data ->> 'phone'),
    new.raw_user_meta_data ->> 'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Backfill profiles for any auth users that already exist
insert into public.profiles (id, name, email, phone, avatar_url)
select
  u.id,
  coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name'),
  u.email,
  coalesce(u.phone, u.raw_user_meta_data ->> 'phone'),
  u.raw_user_meta_data ->> 'avatar_url'
from auth.users u
on conflict (id) do nothing;

-- ─── Admin check helper ──────────────────────────────────────────────────────

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.admin_profiles
    where id = auth.uid()
      and is_active = true
  );
$$;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated, service_role;

-- ─── Stock RPC functions (used by customer API routes via service_role) ──────

create or replace function public.decrement_stock(product_id uuid, qty integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if qty is null or qty <= 0 then
    return;
  end if;

  update public.products
  set stock_quantity = stock_quantity - qty
  where id = product_id
    and stock_quantity >= qty;
end;
$$;

create or replace function public.increment_stock(product_id uuid, qty integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if qty is null or qty <= 0 then
    return;
  end if;

  update public.products
  set stock_quantity = stock_quantity + qty
  where id = product_id;
end;
$$;

-- Security definer + bypasses RLS: only the server (service_role) may call these
revoke all on function public.decrement_stock(uuid, integer) from public, anon, authenticated;
revoke all on function public.increment_stock(uuid, integer) from public, anon, authenticated;
grant execute on function public.decrement_stock(uuid, integer) to service_role;
grant execute on function public.increment_stock(uuid, integer) to service_role;

-- ─── Table grants ────────────────────────────────────────────────────────────
-- New Supabase projects do not always apply default table privileges, so
-- grants are explicit here. RLS still restricts what each role can actually do.

grant usage on schema public to anon, authenticated, service_role;

grant all privileges on
  public.admin_profiles, public.profiles, public.addresses, public.categories,
  public.products, public.product_images, public.coupons, public.orders,
  public.order_items, public.payments, public.store_settings,
  public.return_requests, public.return_items
  to service_role;
grant all privileges on all sequences in schema public to service_role;

-- Public catalog reads (anon + logged-in customers)
grant select on public.categories, public.products, public.product_images, public.store_settings
  to anon, authenticated;

-- Customer-owned tables
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;

-- Admin panel browser client (authenticated role); RLS limits rows to admins
grant select on public.admin_profiles to authenticated;
grant select, insert, update, delete on
  public.categories, public.products, public.product_images, public.coupons,
  public.orders, public.order_items, public.payments, public.store_settings,
  public.return_requests, public.return_items
  to authenticated;

-- ─── Row Level Security ──────────────────────────────────────────────────────

alter table public.admin_profiles enable row level security;
alter table public.profiles enable row level security;
alter table public.addresses enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.product_images enable row level security;
alter table public.coupons enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.payments enable row level security;
alter table public.store_settings enable row level security;
alter table public.return_requests enable row level security;
alter table public.return_items enable row level security;

-- admin_profiles: an authenticated user can read their own row
drop policy if exists "admin_profiles_select_own" on public.admin_profiles;
create policy "admin_profiles_select_own"
  on public.admin_profiles
  for select
  to authenticated
  using (id = auth.uid());

-- Admin browser client (anon key + logged-in admin session) gets full access
-- to store tables. Customer API routes use service_role (bypasses RLS).
do $$
declare
  t text;
begin
  foreach t in array array[
    'categories', 'products', 'product_images', 'coupons',
    'orders', 'order_items', 'payments', 'store_settings',
    'return_requests', 'return_items'
  ]
  loop
    execute format('drop policy if exists "admins_manage_%s" on public.%I', t, t);
    execute format(
      'create policy "admins_manage_%s" on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())',
      t, t
    );
  end loop;
end $$;

-- Public catalog reads (active items only)
drop policy if exists "public_read_active_categories" on public.categories;
create policy "public_read_active_categories"
  on public.categories for select
  to anon, authenticated
  using (is_active = true);

drop policy if exists "public_read_active_products" on public.products;
create policy "public_read_active_products"
  on public.products for select
  to anon, authenticated
  using (is_active = true);

drop policy if exists "public_read_product_images" on public.product_images;
create policy "public_read_product_images"
  on public.product_images for select
  to anon, authenticated
  using (
    exists (
      select 1 from public.products p
      where p.id = product_images.product_id
        and p.is_active = true
    )
  );

drop policy if exists "public_read_store_settings" on public.store_settings;
create policy "public_read_store_settings"
  on public.store_settings for select
  to anon, authenticated
  using (true);

-- Customer-owned tables: users can manage their own rows
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select to authenticated
  using (id = auth.uid());

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert to authenticated
  with check (id = auth.uid());

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

drop policy if exists "addresses_manage_own" on public.addresses;
create policy "addresses_manage_own"
  on public.addresses for all to authenticated
  using (profile_id = auth.uid())
  with check (profile_id = auth.uid());

-- NOTE: orders, order_items, payments and coupons have no customer policies.
-- They are accessible only via admin RLS (is_admin()) or service_role.

-- ─── Storage buckets + policies ──────────────────────────────────────────────
-- product-images → product photos (admin uploads)
-- category-image → category photos (admin uploads)
-- banners        → home page banners (customer store reads)

insert into storage.buckets (id, name, public)
values
  ('product-images', 'product-images', true),
  ('category-image', 'category-image', true),
  ('banners', 'banners', true)
on conflict (id) do update set public = true;

drop policy if exists "public_read_store_images" on storage.objects;
create policy "public_read_store_images"
  on storage.objects for select
  to anon, authenticated
  using (bucket_id in ('product-images', 'category-image', 'banners'));

drop policy if exists "admins_upload_store_images" on storage.objects;
create policy "admins_upload_store_images"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id in ('product-images', 'category-image', 'banners')
    and public.is_admin()
  );

drop policy if exists "admins_update_store_images" on storage.objects;
create policy "admins_update_store_images"
  on storage.objects for update
  to authenticated
  using (
    bucket_id in ('product-images', 'category-image', 'banners')
    and public.is_admin()
  );

drop policy if exists "admins_delete_store_images" on storage.objects;
create policy "admins_delete_store_images"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id in ('product-images', 'category-image', 'banners')
    and public.is_admin()
  );

-- ─── Default store settings row (single row) ─────────────────────────────────

insert into public.store_settings
  (id, flat_delivery_charge, free_delivery_above, default_tax_percent,
   is_cod_enabled, is_online_payment_enabled)
select '00000000-0000-0000-0000-000000000001', 60, 1000, 0, true, false
where not exists (select 1 from public.store_settings);

-- ─── Reload PostgREST schema cache ───────────────────────────────────────────

notify pgrst, 'reload schema';

-- ============================================================================
-- FINAL STEP — CREATE YOUR ADMIN USER
-- ----------------------------------------------------------------------------
-- 1. Supabase Dashboard → Authentication → Users → Add user → Create new user
--    Enter email + password and turn ON "Auto Confirm User".
-- 2. Then run this (replace the email):
--
--    insert into public.admin_profiles (id, name, is_active)
--    select id, 'Admin', true
--    from auth.users
--    where email = 'YOUR_ADMIN_EMAIL_HERE'
--    on conflict (id) do update
--      set is_active = true;
--
-- Without this row, admin login shows "Admin profile not found" and the
-- admin middleware signs you out immediately.
-- ============================================================================
