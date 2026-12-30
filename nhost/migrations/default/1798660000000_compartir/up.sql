-- Billeteras compartidas. Nadie toca las tablas directamente: la app solo llama
-- a mp_call, que comprueba quién es y de qué billeteras es miembro.

create table public.mp_wallets (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references auth.users (id) on delete cascade,
  code text not null unique,
  data jsonb not null
);

create table public.mp_members (
  wallet uuid not null references public.mp_wallets (id) on delete cascade,
  member uuid not null references auth.users (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (wallet, member)
);
create index mp_members_member on public.mp_members (member);

-- El número de cada cambio: un teléfono pide los que van después del último.
create sequence public.mp_seq;

-- Cada movimiento es de quien lo anotó y solo esa persona lo cambia.
create table public.mp_entries (
  wallet uuid not null references public.mp_wallets (id) on delete cascade,
  id text not null,
  author uuid not null references auth.users (id) on delete cascade,
  data jsonb not null,
  deleted boolean not null default false,
  seq bigint not null default nextval('public.mp_seq'),
  primary key (wallet, id)
);
create index mp_entries_seq on public.mp_entries (wallet, seq);

-- Lo que devuelve mp_call. Hasura necesita que sea una tabla; queda vacía.
create table public.mp_result (data jsonb primary key);

create function public.mp_code() returns text
language sql volatile as $$
  select string_agg(
    substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', get_byte(b, i) % 31 + 1, 1), '')
  from (select uuid_send(gen_random_uuid()) as b) r,
    unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) as i
$$;

create function public.mp_call(hasura_session json, action text, payload jsonb)
returns setof public.mp_result
language plpgsql volatile as $$
declare
  me uuid := (hasura_session ->> 'x-hasura-user-id')::uuid;
  target uuid;
  new_code text;
  item jsonb;
  result jsonb;
begin
  if me is null then
    return query select jsonb_build_object('error', 'sin_sesion');
    return;
  end if;
  -- De uno en uno: así los números de cambio salen en orden y nadie se salta
  -- ninguno. Para unas decenas de personas sobra.
  perform pg_advisory_xact_lock(7731);

  if action = 'share' then
    if (select count(*) from mp_wallets where owner = me) >= 30
       or octet_length((payload -> 'data')::text) > 2000 then
      result := jsonb_build_object('error', 'limite');
    else
      insert into mp_wallets (owner, code, data)
      values (me, mp_code(), payload -> 'data')
      returning id, code into target, new_code;
      insert into mp_members (wallet, member) values (target, me);
      result := jsonb_build_object('id', target, 'code', new_code);
    end if;

  elsif action = 'join' then
    select id into target from mp_wallets
    where code = upper(regexp_replace(payload ->> 'code', '[^A-Za-z0-9]', '', 'g'));
    if target is null then
      result := jsonb_build_object('error', 'codigo');
    elsif (select count(*) from mp_members where wallet = target) >= 50 then
      result := jsonb_build_object('error', 'limite');
    else
      insert into mp_members (wallet, member) values (target, me)
      on conflict do nothing;
      result := jsonb_build_object('id', target);
    end if;

  elsif action = 'leave' then
    target := (payload ->> 'wallet')::uuid;
    if exists (select 1 from mp_wallets where id = target and owner = me) then
      delete from mp_wallets where id = target;
    else
      delete from mp_members where wallet = target and member = me;
    end if;
    result := '{}'::jsonb;

  elsif action = 'sync' then
    for item in select * from jsonb_array_elements(coalesce(payload -> 'wallets', '[]'))
    loop
      update mp_wallets set data = item -> 'data'
      where id = (item ->> 'id')::uuid and owner = me
        and octet_length((item -> 'data')::text) <= 2000;
    end loop;

    for item in select * from jsonb_array_elements(coalesce(payload -> 'entries', '[]'))
    loop
      target := (item ->> 'wallet')::uuid;
      continue when not exists (
        select 1 from mp_members where wallet = target and member = me)
        or octet_length((item -> 'data')::text) > 4000;
      insert into mp_entries as e (wallet, id, author, data, deleted)
      values (target, item ->> 'id', me, item -> 'data',
        coalesce((item ->> 'deleted')::boolean, false))
      on conflict (wallet, id) do update
        set data = excluded.data, deleted = excluded.deleted,
          seq = nextval('mp_seq')
        where e.author = me
          and (e.data, e.deleted) is distinct from (excluded.data, excluded.deleted);
    end loop;

    select jsonb_build_object(
      'wallets', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', w.id,
          'data', w.data,
          'owner', w.owner = me,
          'code', case when w.owner = me then w.code end,
          'members', (
            select jsonb_agg(jsonb_build_object(
              'name', u.display_name,
              'me', m2.member = me,
              'owner', m2.member = w.owner) order by m2.joined_at)
            from mp_members m2 join auth.users u on u.id = m2.member
            where m2.wallet = w.id)
        ) order by m.joined_at)
        from mp_members m join mp_wallets w on w.id = m.wallet
        where m.member = me), '[]'),
      'entries', coalesce((
        select jsonb_agg(x.row order by x.seq)
        from (
          select e.seq, jsonb_build_object(
            'wallet', e.wallet, 'id', e.id, 'data', e.data,
            'deleted', e.deleted, 'seq', e.seq, 'mine', e.author = me,
            'author', u.display_name) as row
          from mp_members m
          join mp_entries e on e.wallet = m.wallet
          join auth.users u on u.id = e.author
          where m.member = me
            and e.seq > coalesce((payload -> 'since' ->> e.wallet::text)::bigint, 0)
          order by e.seq
          limit 1000
        ) x), '[]')
    ) into result;

  else
    result := jsonb_build_object('error', 'accion');
  end if;

  return query select result;
end
$$;
