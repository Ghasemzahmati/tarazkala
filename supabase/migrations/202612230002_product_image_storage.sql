-- TarazKala product image storage setup
-- Run once in Arianet Dashboard > SQL Editor.
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do update set public = true;

drop policy if exists "tarazkala_product_images_public_read" on storage.objects;
create policy "tarazkala_product_images_public_read"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'product-images');

drop policy if exists "tarazkala_product_images_admin_insert" on storage.objects;
create policy "tarazkala_product_images_admin_insert"
on storage.objects for insert
to authenticated
with check (bucket_id = 'product-images' and public.tarazkala_is_admin());

drop policy if exists "tarazkala_product_images_admin_update" on storage.objects;
create policy "tarazkala_product_images_admin_update"
on storage.objects for update
to authenticated
using (bucket_id = 'product-images' and public.tarazkala_is_admin())
with check (bucket_id = 'product-images' and public.tarazkala_is_admin());

drop policy if exists "tarazkala_product_images_admin_delete" on storage.objects;
create policy "tarazkala_product_images_admin_delete"
on storage.objects for delete
to authenticated
using (bucket_id = 'product-images' and public.tarazkala_is_admin());
