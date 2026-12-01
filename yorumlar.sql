-- YORUMLAR: Supabase SQL Editor'da bir kez çalıştır.
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);
create index if not exists comments_post on public.comments (post_id, created_at);
alter table public.comments enable row level security;

drop policy if exists "comments_read" on public.comments;
drop policy if exists "comments_insert_own" on public.comments;
drop policy if exists "comments_delete" on public.comments;
create policy "comments_read" on public.comments for select to authenticated using (true);
create policy "comments_insert_own" on public.comments for insert to authenticated with check (auth.uid() = user_id);
-- yorumu yazan da, tarifin sahibi de silebilir
create policy "comments_delete" on public.comments for delete to authenticated
  using (auth.uid() = user_id or auth.uid() = (select p.user_id from public.posts p where p.id = post_id));
grant select, insert, delete on public.comments to authenticated;

-- örnek komşuların yorumları
insert into public.comments (id, post_id, user_id, body, created_at) values
  ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-9000-000000000005', '00000000-0000-4000-8000-000000000003', 'Dün akşam yaptım, limonu bol sıktım. Çok iyi oldu.', now() - interval '30 minutes'),
  ('00000000-0000-4000-b000-000000000002', '00000000-0000-4000-9000-000000000005', '00000000-0000-4000-8000-000000000004', 'Rezene yoksa ne koyayım?', now() - interval '26 minutes'),
  ('00000000-0000-4000-b000-000000000003', '00000000-0000-4000-9000-000000000005', '00000000-0000-4000-8000-000000000002', 'Rezenesiz de olur, kimyonu biraz arttır.', now() - interval '21 minutes'),
  ('00000000-0000-4000-b000-000000000004', '00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000005', 'Kakuleyi ilk kez denedim, çok yakıştı.', now() - interval '300 minutes'),
  ('00000000-0000-4000-b000-000000000005', '00000000-0000-4000-9000-000000000004', '00000000-0000-4000-8000-000000000007', 'Pancarla birlikte çok iyi gidiyor.', now() - interval '110 minutes'),
  ('00000000-0000-4000-b000-000000000006', '00000000-0000-4000-9000-000000000008', '00000000-0000-4000-8000-000000000006', 'Kışın her hafta yapıyorum bunu.', now() - interval '150 minutes'),
  ('00000000-0000-4000-b000-000000000007', '00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000008', 'Mango yerine çilek de oluyor.', now() - interval '9 minutes')
on conflict (id) do nothing;

notify pgrst, 'reload schema';
