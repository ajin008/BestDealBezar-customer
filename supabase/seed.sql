-- ============================================================================
-- BestDealBazar — Dummy / Demo Seed Data (no images)
-- ----------------------------------------------------------------------------
-- HOW TO USE:
--   1. Run supabase/schema.sql first.
--   2. Open your Supabase project → SQL Editor → New query.
--   3. Paste this whole file and click "Run".
--
-- Conflict-tolerant & safe to re-run:
--   • Categories / products / coupons upsert by natural unique key (slug/code)
--   • Orders upsert by order_number
--   • Order items & payments are linked via order_number + product slug, so
--     existing rows with different IDs never break the seed
-- Run this on your LOCAL / NEW project only — not production.
-- ============================================================================

-- ─── Categories (8) ──────────────────────────────────────────────────────────

insert into public.categories (name, slug, image_url, is_active, sort_order)
values
  ('Groceries & Staples', 'groceries-staples', null, true, 1),
  ('Cooking Oil & Ghee', 'cooking-oil-ghee', null, true, 2),
  ('Beverages', 'beverages', null, true, 3),
  ('Snacks & Biscuits', 'snacks-biscuits', null, true, 4),
  ('Personal Care', 'personal-care', null, true, 5),
  ('Home & Cleaning', 'home-cleaning', null, true, 6),
  ('Dairy & Bakery', 'dairy-bakery', null, true, 7),
  ('Spices & Masala', 'spices-masala', null, true, 8)
on conflict (slug) do nothing;

-- ─── Products (32, no images) ────────────────────────────────────────────────

insert into public.products
  (name, slug, sku, category_id, short_description, full_description, unit,
   actual_price, selling_price, tax_percent, stock_quantity, low_stock_threshold,
   weight_grams, is_active, is_featured, is_new_arrival)
select
  v.name, v.slug, v.sku, c.id, v.short_description, v.full_description, v.unit,
  v.actual_price, v.selling_price, v.tax_percent, v.stock_quantity, v.low_stock_threshold,
  v.weight_grams, v.is_active, v.is_featured, v.is_new_arrival
from (values
  -- Groceries & Staples
  ('Sona Masoori Rice 5kg', 'sona-masoori-rice-5kg', 'GRO-RICE-5KG', 'groceries-staples',
   'Premium quality aged Sona Masoori rice.', 'Premium quality aged Sona Masoori rice, ideal for daily meals. Soft texture and pleasant aroma.', '5 kg',
   650, 540, 0, 40, 10, 5000, true, true, false),
  ('Ponni Boiled Rice 5kg', 'ponni-boiled-rice-5kg', 'GRO-RICE-5KG-02', 'groceries-staples',
   'Traditional Kerala Ponni boiled rice.', 'Traditional Kerala Ponni boiled rice, perfect for lunch and everyday cooking.', '5 kg',
   620, 525, 0, 25, 10, 5000, true, false, false),
  ('Toor Dal 1kg', 'toor-dal-1kg', 'GRO-DAL-1KG', 'groceries-staples',
   'Unpolished premium toor dal.', 'Unpolished premium toor dal, rich in protein and quick to cook.', '1 kg',
   190, 165, 0, 60, 15, 1000, true, true, false),
  ('Sugar 1kg', 'sugar-1kg', 'GRO-SUG-1KG', 'groceries-staples',
   'Fine crystal white sugar.', 'Fine crystal white sugar for tea, coffee and baking.', '1 kg',
   52, 46, 0, 120, 20, 1000, true, false, false),
  ('Wheat Flour Atta 5kg', 'wheat-flour-atta-5kg', 'GRO-ATTA-5KG', 'groceries-staples',
   'Whole wheat chakki atta.', 'Whole wheat chakki atta for soft rotis and parathas.', '5 kg',
   310, 275, 0, 8, 10, 5000, true, false, true),

  -- Cooking Oil & Ghee
  ('Sunflower Oil 1L', 'sunflower-oil-1l', 'OIL-SUN-1L', 'cooking-oil-ghee',
   'Refined sunflower cooking oil.', 'Light and healthy refined sunflower oil for everyday cooking.', '1 L',
   165, 148, 5, 50, 12, 1000, true, true, false),
  ('Coconut Oil 1L', 'coconut-oil-1l', 'OIL-COC-1L', 'cooking-oil-ghee',
   'Pure cold-pressed coconut oil.', 'Pure cold-pressed coconut oil, great for cooking and hair care.', '1 L',
   240, 215, 5, 35, 10, 1000, true, true, false),
  ('Groundnut Oil 1L', 'groundnut-oil-1l', 'OIL-GND-1L', 'cooking-oil-ghee',
   'Cold-pressed groundnut oil.', 'Cold-pressed groundnut oil with a rich traditional flavour.', '1 L',
   280, 255, 5, 20, 8, 1000, true, false, false),
  ('Cow Ghee 500ml', 'cow-ghee-500ml', 'OIL-GHEE-500', 'cooking-oil-ghee',
   'Aromatic pure cow ghee.', 'Aromatic pure cow ghee made by traditional slow churning.', '500 ml',
   340, 315, 5, 18, 8, 500, true, false, true),

  -- Beverages
  ('Tea Powder 500g', 'tea-powder-500g', 'BEV-TEA-500', 'beverages',
   'Strong CTC blend tea powder.', 'Strong CTC blend tea powder for a rich cup of chai.', '500 g',
   280, 250, 5, 45, 12, 500, true, true, false),
  ('Instant Coffee 100g', 'instant-coffee-100g', 'BEV-COF-100', 'beverages',
   'Rich instant coffee powder.', 'Rich instant coffee powder with a smooth aroma.', '100 g',
   320, 290, 5, 22, 8, 100, true, false, false),
  ('Mango Drink 1L', 'mango-drink-1l', 'BEV-MNG-1L', 'beverages',
   'Refreshing mango fruit drink.', 'Refreshing mango fruit drink, best served chilled.', '1 L',
   110, 95, 12, 60, 15, 1000, true, false, true),
  ('Mineral Water 1L (Pack of 6)', 'mineral-water-1l-pack-of-6', 'BEV-WAT-6X1L', 'beverages',
   'Packaged drinking water pack of 6.', 'Packaged drinking water, pack of six 1 litre bottles.', '6 x 1 L',
   120, 105, 0, 0, 12, 6000, true, false, false),

  -- Snacks & Biscuits
  ('Banana Chips 500g', 'banana-chips-500g', 'SNK-BAN-500', 'snacks-biscuits',
   'Crispy Kerala banana chips.', 'Crispy Kerala banana chips fried in fresh coconut oil.', '500 g',
   220, 190, 5, 30, 10, 500, true, true, false),
  ('Marie Biscuits 250g', 'marie-biscuits-250g', 'SNK-MAR-250', 'snacks-biscuits',
   'Light and crisp tea-time biscuits.', 'Light and crisp Marie biscuits, perfect with tea.', '250 g',
   45, 38, 5, 90, 20, 250, true, false, false),
  ('Salted Peanuts 500g', 'salted-peanuts-500g', 'SNK-PEA-500', 'snacks-biscuits',
   'Roasted and salted peanuts.', 'Roasted and lightly salted peanuts for snacking.', '500 g',
   140, 120, 5, 40, 12, 500, true, false, false),
  ('Instant Noodles (Pack of 6)', 'instant-noodles-pack-of-6', 'SNK-NOD-6PK', 'snacks-biscuits',
   'Masala instant noodles value pack.', 'Masala instant noodles, pack of six 70g cakes.', '6 x 70 g',
   96, 84, 5, 55, 15, 420, true, false, true),

  -- Personal Care
  ('Bath Soap 125g (Pack of 4)', 'bath-soap-125g-pack-of-4', 'PC-SOAP-4PK', 'personal-care',
   'Moisturising bath soap value pack.', 'Moisturising bath soap with a fresh fragrance, pack of 4.', '4 x 125 g',
   180, 155, 18, 70, 15, 500, true, false, false),
  ('Toothpaste 200g', 'toothpaste-200g', 'PC-TOOTH-200', 'personal-care',
   'Fresh mint fluoride toothpaste.', 'Fresh mint fluoride toothpaste for complete oral care.', '200 g',
   120, 104, 18, 48, 12, 200, true, true, false),
  ('Shampoo 340ml', 'shampoo-340ml', 'PC-SHAMP-340', 'personal-care',
   'Nourishing daily care shampoo.', 'Nourishing daily care shampoo for smooth and healthy hair.', '340 ml',
   280, 250, 18, 12, 8, 400, true, false, false),

  -- Home & Cleaning
  ('Detergent Powder 1kg', 'detergent-powder-1kg', 'HM-DET-1KG', 'home-cleaning',
   'High-foam washing detergent powder.', 'High-foam detergent powder for bright, clean clothes.', '1 kg',
   130, 112, 18, 65, 15, 1000, true, true, false),
  ('Dishwash Liquid 500ml', 'dishwash-liquid-500ml', 'HM-DISH-500', 'home-cleaning',
   'Lemon-scented dishwash gel.', 'Lemon-scented dishwash gel that cuts through tough grease.', '500 ml',
   115, 99, 18, 42, 12, 500, true, false, false),
  ('Floor Cleaner 1L', 'floor-cleaner-1l', 'HM-FLOOR-1L', 'home-cleaning',
   'Disinfectant floor cleaner.', 'Disinfectant floor cleaner with a long-lasting fragrance.', '1 L',
   210, 185, 18, 28, 10, 1000, true, false, false),
  ('Garbage Bags 30 pcs', 'garbage-bags-30-pcs', 'HM-GARB-30', 'home-cleaning',
   'Medium-size tie-handle garbage bags.', 'Medium-size tie-handle garbage bags, pack of 30.', '30 pcs',
   140, 118, 18, 5, 10, 450, true, false, false),

  -- Dairy & Bakery
  ('Fresh Milk 500ml', 'fresh-milk-500ml', 'DY-MILK-500', 'dairy-bakery',
   'Pasteurised toned fresh milk.', 'Pasteurised toned fresh milk, delivered fresh daily.', '500 ml',
   28, 26, 0, 80, 20, 515, true, true, false),
  ('Curd 500g', 'curd-500g', 'DY-CURD-500', 'dairy-bakery',
   'Thick and creamy fresh curd.', 'Thick and creamy fresh curd made from pure milk.', '500 g',
   45, 40, 0, 50, 15, 500, true, false, false),
  ('Bread 400g', 'bread-400g', 'DY-BREAD-400', 'dairy-bakery',
   'Soft white sandwich bread.', 'Soft white sandwich bread, baked fresh daily.', '400 g',
   42, 38, 5, 30, 10, 400, true, false, false),
  ('Paneer 200g', 'paneer-200g', 'DY-PANEER-200', 'dairy-bakery',
   'Soft and fresh cottage cheese.', 'Soft and fresh paneer, ideal for curries and grilling.', '200 g',
   110, 98, 5, 15, 8, 200, true, false, true),

  -- Spices & Masala
  ('Turmeric Powder 250g', 'turmeric-powder-250g', 'SP-TUR-250', 'spices-masala',
   'Pure bright turmeric powder.', 'Pure bright turmeric powder with high curcumin content.', '250 g',
   65, 55, 5, 70, 15, 250, true, true, false),
  ('Chilli Powder 250g', 'chilli-powder-250g', 'SP-CHIL-250', 'spices-masala',
   'Hot and vibrant red chilli powder.', 'Hot and vibrant red chilli powder, freshly ground.', '250 g',
   95, 82, 5, 55, 15, 250, true, false, false),
  ('Black Pepper 100g', 'black-pepper-100g', 'SP-PEP-100', 'spices-masala',
   'Whole Malabar black peppercorns.', 'Whole Malabar black peppercorns with a bold aroma.', '100 g',
   140, 125, 5, 35, 10, 100, true, false, false),
  ('Garam Masala 100g', 'garam-masala-100g', 'SP-GAR-100', 'spices-masala',
   'Aromatic blended garam masala.', 'Aromatic blend of 12 whole spices, freshly ground.', '100 g',
   85, 72, 5, 40, 10, 100, true, false, true)
) as v(name, slug, sku, category_slug, short_description, full_description, unit,
       actual_price, selling_price, tax_percent, stock_quantity, low_stock_threshold,
       weight_grams, is_active, is_featured, is_new_arrival)
join public.categories c on c.slug = v.category_slug
on conflict (slug) do nothing;

-- ─── Coupons (3 active) ──────────────────────────────────────────────────────

insert into public.coupons
  (code, description, type, discount_value, min_order_amount,
   max_discount_amount, usage_limit, usage_count, valid_from, valid_until, is_active)
values
  ('WELCOME10', 'Get 10% off on orders above ₹499', 'percentage',
   10, 499, 100, 500, 0, now(), now() + interval '90 days', true),
  ('FLAT50', 'Flat ₹50 off on orders above ₹299', 'flat',
   50, 299, null, 200, 0, now(), now() + interval '60 days', true),
  ('SAVE20', 'Get 20% off on orders above ₹999', 'percentage',
   20, 999, 200, 100, 0, now(), now() + interval '30 days', true)
on conflict (code) do nothing;

-- ─── Sample Orders (5, for admin dashboard / order screens) ──────────────────

insert into public.orders
  (order_number, customer_name, customer_email, customer_phone,
   delivery_address, delivery_city, delivery_pincode, status, payment_method,
   payment_status, subtotal, discount_amount, delivery_fee, total_amount,
   coupon_code, notes, created_at, updated_at)
values
  ('BDB-20261218-1001', 'Anjali Nair', 'anjali@example.com', '9876543210',
   '12/345 Mavoor Road', 'Kozhikode', '673001', 'delivered', 'cod', 'paid',
   1085, 0, 0, 1085, null, null, now() - interval '5 days', now() - interval '4 days'),

  ('BDB-20261218-1002', 'Rahul Menon', 'rahul@example.com', '9847012345',
   '4B Skyline Apartments, Thondayad', 'Kozhikode', '673014', 'out_for_delivery', 'razorpay', 'paid',
   622, 0, 60, 682, null, null, now() - interval '2 days', now() - interval '1 day'),

  ('BDB-20261218-1003', 'Fathima Rasheed', 'fathima@example.com', '9567123456',
   'Puthiyangadi, Near Bus Stand', 'Kozhikode', '673021', 'confirmed', 'cod', 'pending',
   632, 0, 60, 692, null, null, now() - interval '1 day', now() - interval '1 day'),

  ('BDB-20261218-1004', 'Vishnu Prasad', 'vishnu@example.com', '9037456789',
   'Kallai Road, Meenchanda', 'Kozhikode', '673018', 'pending', 'cod', 'pending',
   345, 0, 60, 405, null, null, now() - interval '3 hours', now() - interval '3 hours'),

  ('BDB-20261218-1005', 'Sneha Krishnan', 'sneha@example.com', '9744567890',
   'Chevayur, Near Post Office', 'Kozhikode', '673017', 'cancelled', 'razorpay', 'failed',
   255, 0, 60, 315, null, null, now() - interval '6 hours', now() - interval '5 hours')
on conflict (order_number) do nothing;

insert into public.order_items
  (id, order_id, product_id, product_name, product_image_url, quantity, unit_price, total_price)
select
  v.id, o.id, p.id, v.product_name, null, v.quantity, v.unit_price, v.total_price
from (values
  ('40000000-0000-0000-0000-000000000001'::uuid, 'BDB-20261218-1001', 'sona-masoori-rice-5kg',
   'Sona Masoori Rice 5kg', 1, 540::numeric, 540::numeric),
  ('40000000-0000-0000-0000-000000000002'::uuid, 'BDB-20261218-1001', 'toor-dal-1kg',
   'Toor Dal 1kg', 2, 165, 330),
  ('40000000-0000-0000-0000-000000000003'::uuid, 'BDB-20261218-1001', 'coconut-oil-1l',
   'Coconut Oil 1L', 1, 215, 215),

  ('40000000-0000-0000-0000-000000000004'::uuid, 'BDB-20261218-1002', 'sunflower-oil-1l',
   'Sunflower Oil 1L', 2, 148, 296),
  ('40000000-0000-0000-0000-000000000005'::uuid, 'BDB-20261218-1002', 'tea-powder-500g',
   'Tea Powder 500g', 1, 250, 250),
  ('40000000-0000-0000-0000-000000000006'::uuid, 'BDB-20261218-1002', 'marie-biscuits-250g',
   'Marie Biscuits 250g', 2, 38, 76),

  ('40000000-0000-0000-0000-000000000007'::uuid, 'BDB-20261218-1003', 'sona-masoori-rice-5kg',
   'Sona Masoori Rice 5kg', 1, 540, 540),
  ('40000000-0000-0000-0000-000000000008'::uuid, 'BDB-20261218-1003', 'sugar-1kg',
   'Sugar 1kg', 2, 46, 92),

  ('40000000-0000-0000-0000-000000000009'::uuid, 'BDB-20261218-1004', 'banana-chips-500g',
   'Banana Chips 500g', 1, 190, 190),
  ('40000000-0000-0000-0000-000000000010'::uuid, 'BDB-20261218-1004', 'bath-soap-125g-pack-of-4',
   'Bath Soap 125g (Pack of 4)', 1, 155, 155),

  ('40000000-0000-0000-0000-000000000011'::uuid, 'BDB-20261218-1005', 'groundnut-oil-1l',
   'Groundnut Oil 1L', 1, 255, 255)
) as v(id, order_number, product_slug, product_name, quantity, unit_price, total_price)
join public.orders o on o.order_number = v.order_number
join public.products p on p.slug = v.product_slug
on conflict (id) do nothing;

insert into public.payments
  (id, order_id, method, status, amount, razorpay_order_id, razorpay_payment_id,
   razorpay_signature, collected_at, created_at, updated_at)
select
  v.id, o.id, v.method, v.status, v.amount, v.razorpay_order_id, v.razorpay_payment_id,
  null, v.collected_at, v.created_at, v.updated_at
from (values
  ('50000000-0000-0000-0000-000000000001'::uuid, 'BDB-20261218-1001',
   'cod', 'paid', 1085::numeric, null::text, null::text,
   now() - interval '4 days', now() - interval '5 days', now() - interval '4 days'),
  ('50000000-0000-0000-0000-000000000002'::uuid, 'BDB-20261218-1002',
   'razorpay', 'paid', 682, 'order_dummy_1002', 'pay_dummy_1002',
   now() - interval '2 days', now() - interval '2 days', now() - interval '2 days'),
  ('50000000-0000-0000-0000-000000000003'::uuid, 'BDB-20261218-1005',
   'razorpay', 'failed', 315, 'order_dummy_1005', null,
   null::timestamptz, now() - interval '6 hours', now() - interval '6 hours')
) as v(id, order_number, method, status, amount, razorpay_order_id, razorpay_payment_id,
       collected_at, created_at, updated_at)
join public.orders o on o.order_number = v.order_number
on conflict (id) do nothing;

-- ─── Done ────────────────────────────────────────────────────────────────────
-- Quick verification queries:
--   select count(*) from public.categories;     -- 8
--   select count(*) from public.products;       -- 32
--   select count(*) from public.coupons;        -- 3
--   select count(*) from public.orders;         -- 5
--   select order_number, status, total_amount from public.orders order by created_at desc;
