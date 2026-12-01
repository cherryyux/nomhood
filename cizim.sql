-- ÇİZİM: fotoğraftan üretilen çizimin akışta gösterilebilmesi için bir kez çalıştır.
alter table public.posts drop constraint if exists posts_cover_check;
alter table public.posts add constraint posts_cover_check check (cover in ('photo', 'pixel', 'art'));
notify pgrst, 'reload schema';
