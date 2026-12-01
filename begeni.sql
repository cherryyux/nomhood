-- BEĞENİLER (kalp): Supabase SQL Editor'da bir kez çalıştır.
create table if not exists public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
alter table public.likes enable row level security;
drop policy if exists "likes_read" on public.likes;
drop policy if exists "likes_insert_own" on public.likes;
drop policy if exists "likes_delete_own" on public.likes;
create policy "likes_read" on public.likes for select to authenticated using (true);
create policy "likes_insert_own" on public.likes for insert to authenticated with check (auth.uid() = user_id);
create policy "likes_delete_own" on public.likes for delete to authenticated using (auth.uid() = user_id);
grant select, insert, delete on public.likes to authenticated;

-- örnek komşuların beğenileri
insert into public.likes (user_id, post_id)
select u.id, p.id from public.profiles u cross join public.posts p
where u.is_demo and p.user_id <> u.id
  and p.id::text like '00000000-0000-4000-9000-%'
  and (('x'||substr(md5(u.id::text||p.id::text),1,2))::bit(8)::int) % 3 = 0
on conflict do nothing;

notify pgrst, 'reload schema';
