-- ============================================================================
-- BestDealBazar — Returns & Refunds migration
-- Run this once in Supabase SQL Editor on the existing (seeded) project.
-- Safe to re-run.
-- ============================================================================

-- ─── Track when an order was delivered (for the 7-day return window) ─────────
alter table public.orders add column if not exists delivered_at timestamptz;

update public.orders
set delivered_at = updated_at
where status = 'delivered' and delivered_at is null;

-- ─── Return requests ─────────────────────────────────────────────────────────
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

-- ─── Return items (snapshot of returned order items) ─────────────────────────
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

-- ─── Indexes ─────────────────────────────────────────────────────────────────
create index if not exists idx_return_requests_order_id on public.return_requests(order_id);
create index if not exists idx_return_requests_status on public.return_requests(status);
create index if not exists idx_return_requests_customer_email on public.return_requests(customer_email);
create index if not exists idx_return_items_request_id on public.return_items(return_request_id);
create index if not exists idx_return_items_order_item_id on public.return_items(order_item_id);

-- ─── updated_at trigger ──────────────────────────────────────────────────────
drop trigger if exists set_return_requests_updated_at on public.return_requests;
create trigger set_return_requests_updated_at
  before update on public.return_requests
  for each row execute function public.set_updated_at();

-- ─── Grants ──────────────────────────────────────────────────────────────────
grant all privileges on public.return_requests, public.return_items to service_role;
grant select, insert, update, delete on public.return_requests, public.return_items to authenticated;

-- ─── Row Level Security ──────────────────────────────────────────────────────
alter table public.return_requests enable row level security;
alter table public.return_items enable row level security;

drop policy if exists "admins_manage_return_requests" on public.return_requests;
create policy "admins_manage_return_requests"
  on public.return_requests for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "admins_manage_return_items" on public.return_items;
create policy "admins_manage_return_items"
  on public.return_items for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Customer app reads/writes via its server API routes using service_role.

notify pgrst, 'reload schema';
