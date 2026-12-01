-- Nomhood veritabanı şeması
-- Supabase > SQL Editor'a yapıştırıp "Run" de. Birden fazla çalıştırmak sorun çıkarmaz.

create extension if not exists pgcrypto;

-- PROFİLLER: her kullanıcının takma adı, avatarı ve haritadaki yeri
create table if not exists public.profiles (
  id uuid primary key,
  name text not null check (char_length(name) between 1 and 20),
  bio text not null default '' check (char_length(bio) <= 80),
  av jsonb not null default '{}'::jsonb,
  spot int,
  is_demo boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index if not exists profiles_name_lower on public.profiles (lower(name));

-- PAYLAŞIMLAR (tarifler)
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 80),
  dish text not null default 'meyve',
  photo_url text,
  pixel_url text,
  cover text not null default 'photo' check (cover in ('photo', 'pixel', 'art')),
  ingredients text[] not null default '{}',
  steps text[] not null default '{}',
  created_at timestamptz not null default now()
);
-- (eski kurulumlar için) yeni sütunlar
alter table public.posts add column if not exists pixel_url text;
alter table public.posts add column if not exists cover text not null default 'photo';

create index if not exists posts_created on public.posts (created_at desc);

-- TARİF KİTABI: başkalarından kitaba eklenen tarifler
create table if not exists public.book_entries (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

-- Yeni kullanıcıya haritada sıradaki boş yeri ver; kullanıcı yerini ve demo bayrağını değiştiremesin
create or replace function public.profiles_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.is_demo := false;
      new.spot := (select coalesce(max(spot), -1) + 1 from public.profiles);
    end if;
  else
    new.id := old.id; new.spot := old.spot; new.is_demo := old.is_demo; new.created_at := old.created_at;
  end if;
  return new;
end $$;
drop trigger if exists profiles_guard on public.profiles;
create trigger profiles_guard before insert or update on public.profiles
  for each row execute function public.profiles_guard();

-- GÜVENLİK (RLS): giriş yapan herkes her şeyi görür, herkes sadece kendi verisini değiştirir
alter table public.profiles enable row level security;
alter table public.posts enable row level security;
alter table public.book_entries enable row level security;

drop policy if exists "profiles_read" on public.profiles;
drop policy if exists "profiles_insert_own" on public.profiles;
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_read" on public.profiles for select to authenticated using (true);
create policy "profiles_insert_own" on public.profiles for insert to authenticated with check (auth.uid() = id);
create policy "profiles_update_own" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "posts_read" on public.posts;
drop policy if exists "posts_insert_own" on public.posts;
drop policy if exists "posts_update_own" on public.posts;
drop policy if exists "posts_delete_own" on public.posts;
create policy "posts_read" on public.posts for select to authenticated using (true);
create policy "posts_insert_own" on public.posts for insert to authenticated with check (auth.uid() = user_id);
create policy "posts_update_own" on public.posts for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "posts_delete_own" on public.posts for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "books_read" on public.book_entries;
drop policy if exists "books_insert_own" on public.book_entries;
drop policy if exists "books_delete_own" on public.book_entries;
create policy "books_read" on public.book_entries for select to authenticated using (true);
create policy "books_insert_own" on public.book_entries for insert to authenticated with check (auth.uid() = user_id);
create policy "books_delete_own" on public.book_entries for delete to authenticated using (auth.uid() = user_id);

-- Uygulama tablolara Data API üzerinden erişir; giriş yapmış kullanıcıya izin ver (kim neyi değiştirebilir, yukarıdaki kurallar belirliyor)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.profiles, public.posts, public.book_entries to authenticated;

-- FOTOĞRAFLAR: herkes kendi klasörüne yükler, fotoğraflar herkese açık linkle görünür
insert into storage.buckets (id, name, public) values ('photos', 'photos', true) on conflict (id) do nothing;
drop policy if exists "photos_upload_own" on storage.objects;
drop policy if exists "photos_delete_own" on storage.objects;
create policy "photos_upload_own" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "photos_delete_own" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);

-- ÖRNEK KOMŞULAR (isimleri buradan değiştirebilirsin; tekrar çalıştırınca güncellenir)
insert into public.profiles (id, name, bio, av, spot, is_demo) values
  ('00000000-0000-4000-8000-000000000001', 'starbite', 'Kahvaltı olmadan güne başlamam.', '{"sp": "insan", "tone": 1, "body": "orta", "hair": "kisa", "hc": 1, "eyes": "nokta", "mouth": "gulumseme", "top": 5, "bottom": 0, "hat": "asci", "gl": "yok", "pat": "duz"}'::jsonb, 0, true),
  ('00000000-0000-4000-8000-000000000002', 'upshot', 'Tek tencere yemeklerin hastasıyım.', '{"sp": "insan", "tone": 2, "body": "orta", "hair": "uzun", "hc": 0, "eyes": "buyuk", "mouth": "gulumseme", "top": 2, "bottom": 2, "hat": "yok", "gl": "yuvarlak", "pat": "duz"}'::jsonb, 1, true),
  ('00000000-0000-4000-8000-000000000003', 'fakebeet', 'Sabah koşusu, sonra meyve.', '{"sp": "insan", "tone": 3, "body": "genis", "hair": "kisa", "hc": 0, "eyes": "nokta", "mouth": "gulumseme", "top": 1, "bottom": 0, "hat": "bere", "gl": "yok", "pat": "duz"}'::jsonb, 2, true),
  ('00000000-0000-4000-8000-000000000004', 'moonhigh', 'Bahçeden sofraya.', '{"sp": "kedi", "tone": 0, "body": "orta", "hair": "kisa", "hc": 1, "eyes": "mutlu", "mouth": "gulumseme", "top": 8, "bottom": 0, "hat": "yok", "gl": "yok", "pat": "cizgili"}'::jsonb, 3, true),
  ('00000000-0000-4000-8000-000000000005', 'sparky', 'Öğrenci evi mutfağı.', '{"sp": "yaratik", "tone": 0, "body": "orta", "hair": "kisa", "hc": 1, "eyes": "tek", "mouth": "gulumseme", "top": 0, "bottom": 0, "hat": "yok", "gl": "yok", "pat": "duz"}'::jsonb, 4, true),
  ('00000000-0000-4000-8000-000000000006', 'heidigirl', 'Hep bir şeyler atıştırıyorum.', '{"sp": "insan", "tone": 4, "body": "ince", "hair": "topuz", "hc": 0, "eyes": "nokta", "mouth": "gulumseme", "top": 6, "bottom": 0, "hat": "yok", "gl": "gunes", "pat": "duz"}'::jsonb, 5, true),
  ('00000000-0000-4000-8000-000000000007', 'snoopy', 'Çorbasız kış olmaz.', '{"sp": "insan", "tone": 1, "body": "genis", "hair": "kisa", "hc": 2, "eyes": "nokta", "mouth": "duz", "top": 3, "bottom": 0, "hat": "kulaklik", "gl": "yok", "pat": "duz"}'::jsonb, 6, true),
  ('00000000-0000-4000-8000-000000000008', 'pinecone', 'Sabahları sıcak bir kase şart.', '{"sp": "kedi", "tone": 3, "body": "orta", "hair": "kisa", "hc": 1, "eyes": "buyuk", "mouth": "gulumseme", "top": 4, "bottom": 0, "hat": "yok", "gl": "yok", "pat": "duz"}'::jsonb, 7, true),
  ('00000000-0000-4000-8000-000000000009', 'frostfruit', 'Akşamları bir fincan altın süt.', '{"sp": "yaratik", "tone": 1, "body": "orta", "hair": "kisa", "hc": 1, "eyes": "iki", "mouth": "saskin", "top": 1, "bottom": 0, "hat": "bere", "gl": "yok", "pat": "duz"}'::jsonb, 8, true)
on conflict (id) do update set name = excluded.name, bio = excluded.bio, av = excluded.av;

insert into public.posts (id, user_id, title, dish, ingredients, steps, created_at) values
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', 'Kakaolu Chia Pudingi', 'puding', array['3 yk chia tohumu','1 yk öğütülmüş keten tohumu','1 yk kakao','1 su bardağı badem sütü','1–2 hurma, doğranmış (ya da 1 tk pekmez)','1 avuç donmuş yaban mersini','1 avuç donmuş mango','Yanına: 1 avuç kabak çekirdeği']::text[], array['Chia, keten tohumu, kakao ve hurmayı bir kavanozda karıştır.','Badem sütünü ekle ve iyice karıştır.','5 dakika bekle, sonra bir kez daha karıştır; böylece topaklanmaz.','Donmuş yaban mersini ve mangoyu üstüne koy, kapağını kapatıp buzdolabına kaldır.','Sabah meyveler çözülüp kendi sosunu yapmış olur. Yanında kabak çekirdeğiyle ye.']::text[], now() - interval '14 minutes'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000008', 'Sıcak Kakaolu Chia Lapası', 'lapa', array['1 avuç donmuş yaban mersini','1 avuç donmuş mango','1 yk su (komposto için)','1 su bardağı badem sütü','1–2 hurma, doğranmış','3 yk chia tohumu','1 yk öğütülmüş keten tohumu','1 yk kakao','½ tk tarçın','¼ tk toz zencefil','1 tutam kakule','Yanına: 1 avuç kabak çekirdeği']::text[], array['Küçük bir tencerede yaban mersini, mango ve suyu orta ateşte 3–4 dakika ısıt; meyveler yumuşayıp sos bırakınca ocaktan al.','Başka bir tencerede badem sütünü ve hurmayı ısıt, kaynatma.','Chia, keten, kakao, tarçın, zencefil ve kakuleyi ekle. Kısık ateşte sürekli karıştırarak 5 dakika, koyulaşana kadar pişir.','Ocaktan al, 2 dakika dinlendir. Çok koyulaşırsa birkaç kaşık süt ekle.','Kaseye al, kompostoyu üstüne dök. Yanında kabak çekirdeğiyle ılıkken ye.']::text[], now() - interval '1440 minutes'),
  ('00000000-0000-4000-9000-000000000003', '00000000-0000-4000-8000-000000000003', 'Meyve ve Kuruyemiş', 'meyve', array['1 mandalina ya da kivi','1 avuç ceviz ya da badem']::text[], array['Mandalinayı soy ya da kiviyi dilimle.','Yanına bir avuç ceviz ya da badem koy.']::text[], now() - interval '60 minutes'),
  ('00000000-0000-4000-9000-000000000004', '00000000-0000-4000-8000-000000000006', 'Nohutlu Avokado Ezmesi', 'ezme', array['1 olgun avokado','1 avuç konserve nohut, süzülmüş','½ limonun suyu','1 tutam tuz','İsteğe göre kimyon ya da pul biber','Yanına: 1–2 haşlanmış pancar (vakumlu)','Yanına: bol havuç, salatalık ve biber çubukları']::text[], array['Avokadoyu bir kasede çatalla ez.','Limon suyu ve tuzu ekleyip karıştır; istersen kimyon ya da pul biber serp.','Nohutu ekle; bütün bırakabilir ya da hafifçe ezebilirsin.','Pancarı dilimle, sebzeleri çubuk şeklinde doğra ve ezmeye batırarak ye.']::text[], now() - interval '200 minutes'),
  ('00000000-0000-4000-9000-000000000005', '00000000-0000-4000-8000-000000000002', 'Kitchari', 'kitchari', array['1 su bardağı (200 g) kırmızı mercimek','½ su bardağı (100 g) pirinç (basmati ya da baldo)','1–2 havuç, küp doğranmış','5 su bardağı (1 L) su','1 yk hindistan cevizi yağı','1 tk kimyon tohumu','1 tk rezene tohumu','1 tk zerdeçal','1 yk taze zencefil, rendelenmiş','¼ tk karabiber','1 tk tuz','2 avuç ıspanak ya da doğranmış kabak','1 limon']::text[], array['Mercimek ve pirinci süzgeçte, su berraklaşana kadar yıka.','Tencerede yağı ısıt; kimyon ve rezene tohumlarını kokusu çıkana kadar kavur.','Zerdeçal, zencefil ve karabiberi ekleyip 30 saniye karıştır.','Mercimek, pirinç, havuç, su ve tuzu ekle. Kaynayınca altını kıs, ara ara karıştırarak 20 dakika pişir.','Ispanak ya da kabağı ekle, 5 dakika daha pişir. Çok koyulaşırsa biraz sıcak su ekle.','Tabağa al, üstüne limon sık.']::text[], now() - interval '38 minutes'),
  ('00000000-0000-4000-9000-000000000006', '00000000-0000-4000-8000-000000000005', 'Nohut-Kinoa Kase', 'kase', array['½ su bardağı (100 g) kinoa','250 ml su','1 kutu konserve nohut, süzülmüş','1 yk zeytinyağı','½ tk kimyon','½ tk pul biber','1 tutam tuz','1 salatalık','1 avuç çeri domates','1 avuç roka ya da ıspanak','1 havuç, rendelenmiş','2 yk kabak çekirdeği','Sos: 2 yk tahin','Sos: 1 limonun suyu','Sos: 3 yk su, 1 tutam tuz']::text[], array['Kinoayı süzgeçte iyice yıka, acılığı gider. Suyla tencereye koy; kaynayınca altını kıs, kapağı kapalı 15 dakika pişir ve 5 dakika demlendir.','Bu arada tavada zeytinyağını ısıt; nohutu kimyon, pul biber ve tuzla 5 dakika çıtırlaşana kadar çevir.','Tahin, limon suyu, su ve tuzu çırp; koyu olursa biraz daha su ekle.','Salatalık ve domatesi doğra, havucu rendele, yeşillikleri yıka.','Kaseye kinoa, nohut ve sebzeleri yerleştir. Üstüne sosu gezdir, kabak çekirdeği serp.']::text[], now() - interval '130 minutes'),
  ('00000000-0000-4000-9000-000000000007', '00000000-0000-4000-8000-000000000004', 'Pancarlı Maş Salatası', 'mas', array['½ su bardağı (100 g) kuru maş fasulyesi','3 su bardağı su','2 haşlanmış pancar (vakumlu)','½ demet dereotu','Sos: 2 yk tahin','Sos: 1 yk zeytinyağı','Sos: ½ limonun suyu','Sos: 2–3 yk su, 1 tutam tuz']::text[], array['Maş fasulyesini ayıklayıp yıka. Bol suda kaynat, sonra altını kısıp yumuşayana ama dağılmayana kadar 25–30 dakika pişir. Süz ve soğut.','Pancarı küp küp doğra, dereotunu ince kıy.','Tahin, zeytinyağı, limon suyu, su ve tuzu çırp; krem kıvamında olsun.','Maş fasulyesi, pancar ve dereotunu bir kasede karıştır, sosu ekleyip harmanla.']::text[], now() - interval '95 minutes'),
  ('00000000-0000-4000-9000-000000000008', '00000000-0000-4000-8000-000000000007', 'Kremalı Pancar Çorbası', 'pancar', array['1 yk hindistan cevizi yağı','1’er tk kimyon ve kişniş tohumu','½ tk rezene tohumu','½ tk toz zencefil','3 orta boy çiğ pancar, küp doğranmış (400 g)','1 havuç, doğranmış','1 su bardağı (200 g) kırmızı mercimek','6 su bardağı su','1 tk tuz','1 tutam karabiber','Servis için: tahin, kabak çekirdeği, dereotu']::text[], array['Tencerede yağı ısıt; kimyon, kişniş ve rezene tohumlarını kokusu çıkana kadar kavur. Toz zencefili ekleyip birkaç saniye karıştır; toz baharat çabuk yanar.','Hemen yıkanmış mercimeği, pancarı, havucu, suyu ve tuzu ekle. Kaynayınca altını kıs, kapağı aralık bırakıp pancar yumuşayana kadar yaklaşık 25 dakika pişir.','Blenderdan geçirip pürüzsüz hale getir. Çok koyu olursa biraz sıcak su ekle, karabiber serp.','Kaselere böl; üstüne birer kaşık tahin gezdir, kabak çekirdeği ve dereotu serp.']::text[], now() - interval '300 minutes'),
  ('00000000-0000-4000-9000-000000000009', '00000000-0000-4000-8000-000000000009', 'Altın Süt', 'altin', array['1 su bardağı bitkisel süt (badem, yulaf ya da soya)','½ tk zerdeçal','Birkaç dilim taze zencefil (ya da ¼ tk toz)','½ tk tarçın','1 tutam karabiber','İsteğe göre 1 tk pekmez']::text[], array['Sütü küçük bir cezvede ısıt, kaynatma.','Zerdeçal, zencefil, tarçın ve karabiberi ekle; çırparak 2–3 dakika ısıt.','Fincana süz, istersen pekmezle tatlandır.']::text[], now() - interval '25 minutes')
on conflict (id) do nothing;

insert into public.book_entries (user_id, post_id) values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-9000-000000000005'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-9000-000000000009'),
  ('00000000-0000-4000-8000-000000000002', '00000000-0000-4000-9000-000000000007'),
  ('00000000-0000-4000-8000-000000000002', '00000000-0000-4000-9000-000000000008'),
  ('00000000-0000-4000-8000-000000000003', '00000000-0000-4000-9000-000000000001'),
  ('00000000-0000-4000-8000-000000000003', '00000000-0000-4000-9000-000000000006'),
  ('00000000-0000-4000-8000-000000000004', '00000000-0000-4000-9000-000000000005'),
  ('00000000-0000-4000-8000-000000000005', '00000000-0000-4000-9000-000000000001'),
  ('00000000-0000-4000-8000-000000000005', '00000000-0000-4000-9000-000000000004'),
  ('00000000-0000-4000-8000-000000000005', '00000000-0000-4000-9000-000000000002'),
  ('00000000-0000-4000-8000-000000000006', '00000000-0000-4000-9000-000000000007'),
  ('00000000-0000-4000-8000-000000000006', '00000000-0000-4000-9000-000000000009'),
  ('00000000-0000-4000-8000-000000000007', '00000000-0000-4000-9000-000000000005'),
  ('00000000-0000-4000-8000-000000000008', '00000000-0000-4000-9000-000000000003'),
  ('00000000-0000-4000-8000-000000000009', '00000000-0000-4000-9000-000000000001')
on conflict do nothing;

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

-- çizim seçeneği (eski kurulumlar için)
alter table public.posts drop constraint if exists posts_cover_check;
alter table public.posts add constraint posts_cover_check check (cover in ('photo', 'pixel', 'art'));
notify pgrst, 'reload schema';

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
