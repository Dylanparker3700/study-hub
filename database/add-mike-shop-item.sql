-- Add Mike as a 10 XP avatar in the Study Hub shop.
-- Run this once in Supabase SQL Editor after database/admin-studio.sql.

begin;

insert into public.hub_shop_items
  (id, name, description, item_type, cost, image_url, active, updated_at)
values
  (
    'pfp-mike',
    'mike',
    'mike',
    'avatar',
    10,
    'https://user75130.na.imgto.link/public/20261214/b971e2bff6680a45cd62e4a2-mike.avif',
    true,
    now()
  )
on conflict (id) do update
set
  name = excluded.name,
  description = excluded.description,
  item_type = excluded.item_type,
  cost = excluded.cost,
  image_url = excluded.image_url,
  active = true,
  updated_at = now();

notify pgrst, 'reload schema';

commit;
