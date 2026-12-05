-- Виконати в SQL Editor після створення приватного bucket pantry-photos.
-- Firebase UID є рядком у JWT sub. Політики дозволяють тільки шлях власника.
begin;

drop policy if exists "pantry photos read own" on storage.objects;
create policy "pantry photos read own" on storage.objects
for select to authenticated
using (
  bucket_id = 'pantry-photos'
  and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/homepantry-f22f4'
  and (select auth.jwt()->>'aud') = 'homepantry-f22f4'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and name ~ '^users/[^/]+/(profile/[A-Za-z0-9_-]+|stock_items/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+)$'
);

drop policy if exists "pantry photos upload own" on storage.objects;
create policy "pantry photos upload own" on storage.objects
for insert to authenticated
with check (
  bucket_id = 'pantry-photos'
  and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/homepantry-f22f4'
  and (select auth.jwt()->>'aud') = 'homepantry-f22f4'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and name ~ '^users/[^/]+/(profile/[A-Za-z0-9_-]+|stock_items/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+)$'
);

drop policy if exists "pantry photos delete own" on storage.objects;
create policy "pantry photos delete own" on storage.objects
for delete to authenticated
using (
  bucket_id = 'pantry-photos'
  and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/homepantry-f22f4'
  and (select auth.jwt()->>'aud') = 'homepantry-f22f4'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and name ~ '^users/[^/]+/(profile/[A-Za-z0-9_-]+|stock_items/[A-Za-z0-9_-]+/[A-Za-z0-9_-]+)$'
);

commit;
