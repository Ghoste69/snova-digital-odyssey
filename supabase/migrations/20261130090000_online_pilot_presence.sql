create table public.pilot_presence (
  pilot uuid primary key references public.profiles(id) on delete cascade,
  seen timestamptz not null
);
alter table public.pilot_presence enable row level security;
revoke all on public.pilot_presence from public, anon, authenticated;
create index pilot_presence_seen on public.pilot_presence(seen);
create function public.online_pilots() returns table(display_name text, arcade_id text)
language plpgsql security definer set search_path = '' as $$
declare viewer uuid := auth.uid();
begin
  if viewer is null then return; end if;
  delete from public.pilot_presence where seen < now() - interval '90 seconds';
  insert into public.pilot_presence as presence (pilot, seen)
    select id, now() from public.profiles where id = viewer
    on conflict (pilot) do update set seen = excluded.seen
      where presence.seen < now() - interval '15 seconds';
  return query select p.display_name,p.arcade_id from public.pilot_presence a
    join public.profiles p on p.id = a.pilot
    where a.seen >= now() - interval '90 seconds' and not exists (
      select 1 from public.lobby_blocks b where
        (b.owner_id=viewer and b.blocked_id=p.id) or
        (b.owner_id=p.id and b.blocked_id=viewer));
end;
$$;
revoke all on function public.online_pilots() from public, anon;
grant execute on function public.online_pilots() to authenticated;