-- Jam Kerja & Gaji: akun nama + password, data tiap orang terpisah.
-- Jalankan sekali di Supabase: SQL Editor > New query > tempel semua isi file ini > Run.
-- Aman dijalankan ulang (tidak menghapus data).

create extension if not exists pgcrypto with schema extensions;

-- Tabel disimpan di schema "jk" yang TIDAK dibuka ke internet.
-- Aplikasi hanya bisa lewat fungsi jk_* di bawah, yang selalu memeriksa sesi login.
create schema if not exists jk;
revoke all on schema jk from public;

create table if not exists jk.users(
  id uuid primary key default gen_random_uuid(),
  uname text not null unique,            -- nama kecil, untuk login
  display text not null,                 -- nama seperti diketik
  pw text not null,                      -- hash bcrypt, bukan password asli
  fails int not null default 0,
  locked_until timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists jk.sessions(
  token_hash text primary key,           -- hash token, bukan token asli
  user_id uuid not null references jk.users(id) on delete cascade,
  expires_at timestamptz not null
);
create index if not exists sessions_user on jk.sessions(user_id);
create table if not exists jk.docs(
  user_id uuid not null references jk.users(id) on delete cascade,
  id text not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key(user_id, id)
);
create table if not exists jk.photos(
  user_id uuid not null references jk.users(id) on delete cascade,
  id text not null,
  mime text not null,
  b64 text not null,
  updated_at timestamptz not null default now(),
  primary key(user_id, id)
);
alter table jk.users enable row level security;
alter table jk.sessions enable row level security;
alter table jk.docs enable row level security;
alter table jk.photos enable row level security;

-- ---------- helpers (tidak bisa dipanggil dari aplikasi) ----------
create or replace function jk.norm(p text) returns text
language sql immutable as $$ select btrim(regexp_replace(coalesce(p, ''), '\s+', ' ', 'g')) $$;

create or replace function jk.uid(p_token text) returns uuid
language sql stable security definer set search_path = jk, extensions as $$
  select user_id from jk.sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex') and expires_at > now()
$$;

create or replace function jk.new_session(p_user uuid) returns text
language plpgsql security definer set search_path = jk, extensions as $$
declare t text := encode(gen_random_bytes(32), 'hex');
begin
  delete from jk.sessions where expires_at < now();
  insert into jk.sessions(token_hash, user_id, expires_at)
  values (encode(digest(t, 'sha256'), 'hex'), p_user, now() + interval '180 days');
  return t;
end $$;

revoke all on all functions in schema jk from public;

-- ---------- fungsi untuk aplikasi ----------
create or replace function public.jk_signup(p_name text, p_password text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare n text := jk.norm(p_name); u uuid;
begin
  if length(n) < 2 or length(n) > 40 then return json_build_object('error', 'name_invalid'); end if;
  if length(coalesce(p_password, '')) < 6 or length(p_password) > 200 then return json_build_object('error', 'password_short'); end if;
  begin
    insert into jk.users(uname, display, pw) values (lower(n), n, crypt(p_password, gen_salt('bf', 10))) returning id into u;
  exception when unique_violation then
    return json_build_object('error', 'name_taken');
  end;
  return json_build_object('token', jk.new_session(u), 'name', n);
end $$;

create or replace function public.jk_login(p_name text, p_password text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare r jk.users;
begin
  select * into r from jk.users where uname = lower(jk.norm(p_name));
  if not found then perform pg_sleep(0.3); return json_build_object('error', 'login_failed'); end if;
  if r.locked_until is not null and r.locked_until > now() then return json_build_object('error', 'locked'); end if;
  if r.pw <> crypt(coalesce(p_password, ''), r.pw) then
    -- 8 kali salah: dikunci 10 menit
    update jk.users set
      fails = case when fails + 1 >= 8 then 0 else fails + 1 end,
      locked_until = case when fails + 1 >= 8 then now() + interval '10 minutes' else locked_until end
    where id = r.id;
    return json_build_object('error', 'login_failed');
  end if;
  update jk.users set fails = 0, locked_until = null where id = r.id;
  return json_build_object('token', jk.new_session(r.id), 'name', r.display);
end $$;

create or replace function public.jk_logout(p_token text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
begin
  delete from jk.sessions where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
  return json_build_object('ok', true);
end $$;

create or replace function public.jk_passwd(p_token text, p_old text, p_new text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token); h text;
begin
  if u is null then return json_build_object('error', 'session'); end if;
  if length(coalesce(p_new, '')) < 6 or length(p_new) > 200 then return json_build_object('error', 'password_short'); end if;
  select pw into h from jk.users where id = u;
  if h <> crypt(coalesce(p_old, ''), h) then return json_build_object('error', 'wrong_password'); end if;
  update jk.users set pw = crypt(p_new, gen_salt('bf', 10)) where id = u;
  -- keluarkan perangkat lain, perangkat ini tetap masuk
  delete from jk.sessions where user_id = u and token_hash <> encode(digest(p_token, 'sha256'), 'hex');
  return json_build_object('ok', true);
end $$;

create or replace function public.jk_get(p_token text, p_id text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token); d jsonb;
begin
  if u is null then return json_build_object('error', 'session'); end if;
  select data into d from jk.docs where user_id = u and id = p_id;
  return json_build_object('data', d);
end $$;

create or replace function public.jk_set(p_token text, p_id text, p_data jsonb) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token);
begin
  if u is null then return json_build_object('error', 'session'); end if;
  if p_id !~ '^[A-Za-z0-9_.:-]{1,80}$' then return json_build_object('error', 'bad_id'); end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' or octet_length(p_data::text) > 2000000 then
    return json_build_object('error', 'too_big');
  end if;
  insert into jk.docs(user_id, id, data, updated_at) values (u, p_id, p_data, now())
  on conflict (user_id, id) do update set data = excluded.data, updated_at = now();
  return json_build_object('ok', true);
end $$;

create or replace function public.jk_photo_put(p_token text, p_id text, p_mime text, p_b64 text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token);
begin
  if u is null then return json_build_object('error', 'session'); end if;
  if p_id !~ '^[A-Za-z0-9_.:-]{1,80}$' then return json_build_object('error', 'bad_id'); end if;
  if coalesce(p_mime, '') !~ '^image/(jpeg|png|webp|gif|heic|heif)$' then return json_build_object('error', 'bad_type'); end if;
  if length(coalesce(p_b64, '')) = 0 or length(p_b64) > 4000000 then return json_build_object('error', 'too_big'); end if;
  if (select count(*) from jk.photos where user_id = u) >= 3000
     and not exists (select 1 from jk.photos where user_id = u and id = p_id) then
    return json_build_object('error', 'too_many');
  end if;
  insert into jk.photos(user_id, id, mime, b64, updated_at) values (u, p_id, p_mime, p_b64, now())
  on conflict (user_id, id) do update set mime = excluded.mime, b64 = excluded.b64, updated_at = now();
  return json_build_object('ok', true);
end $$;

create or replace function public.jk_photo_get(p_token text, p_id text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token); r jk.photos;
begin
  if u is null then return json_build_object('error', 'session'); end if;
  select * into r from jk.photos where user_id = u and id = p_id;
  if not found then return json_build_object('data', null); end if;
  return json_build_object('data', json_build_object('mime', r.mime, 'b64', r.b64));
end $$;

create or replace function public.jk_photo_del(p_token text, p_id text) returns json
language plpgsql security definer set search_path = jk, extensions as $$
declare u uuid := jk.uid(p_token);
begin
  if u is null then return json_build_object('error', 'session'); end if;
  delete from jk.photos where user_id = u and id = p_id;
  return json_build_object('ok', true);
end $$;

grant execute on function
  public.jk_signup(text, text), public.jk_login(text, text), public.jk_logout(text),
  public.jk_passwd(text, text, text), public.jk_get(text, text), public.jk_set(text, text, jsonb),
  public.jk_photo_put(text, text, text, text), public.jk_photo_get(text, text), public.jk_photo_del(text, text)
to anon, authenticated;

notify pgrst, 'reload schema';
