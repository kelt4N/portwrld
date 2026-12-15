-- portwrld landing page: storage for applications and visit counts.
-- Run once in the SQL Editor of the portwrld Supabase project.
-- Safe to run again: it only creates what is missing.
--
-- The public page can add rows and nothing else. It cannot read, change or
-- delete anything. You read the data in the Supabase dashboard.

-- 1. Applications -----------------------------------------------------------

create table if not exists public.applications (
  id         uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  email      text not null
             check (char_length(email) between 5 and 254
                    and email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
  makes      text[] not null
             check (cardinality(makes) between 1 and 5
                    and makes <@ array['Illustration','Graphic design','Motion','3D','Something else']),
  work_link  text not null check (char_length(work_link) between 4 and 500),
  world      text not null
             check (world in ('Character','Monster','Vehicle','Tree','Surprise me')),
  timing     text not null
             check (timing in ('Right now','In the next 3 months','Just curious')),
  source     text not null default 'direct' check (source ~ '^[a-z0-9_-]{1,40}$'),
  visit_id   uuid
);

-- 2. Page events (visit counting, no cookies, no personal details) ----------

create table if not exists public.events (
  id            uuid primary key default gen_random_uuid(),
  created_at    timestamptz not null default now(),
  name          text not null
                check (name in ('visit','demo_used','cta_click','form_started','applied')),
  source        text not null default 'direct' check (source ~ '^[a-z0-9_-]{1,40}$'),
  visit_id      uuid not null,
  referrer_host text check (char_length(referrer_host) <= 100),
  device        text check (device in ('phone','tablet','desktop')),
  unique (visit_id, name)
);

create index if not exists events_created_at_idx on public.events (created_at);
create index if not exists applications_created_at_idx on public.applications (created_at);

-- 3. Access: the public page may insert, and only insert ---------------------

alter table public.applications enable row level security;
alter table public.events       enable row level security;

revoke all on public.applications from anon, authenticated;
revoke all on public.events       from anon, authenticated;
grant insert on public.applications to anon;
grant insert on public.events       to anon;

drop policy if exists "public can apply" on public.applications;
create policy "public can apply" on public.applications
  for insert to anon with check (true);

drop policy if exists "public can log events" on public.events;
create policy "public can log events" on public.events
  for insert to anon with check (true);

-- 4. Reports for the owner (dashboard only, not readable by the page) --------

-- One row per channel: visits, each step, and the application rate.
create or replace view public.funnel_by_source
with (security_invoker = true) as
with e as (
  select source,
         count(*) filter (where name = 'visit')        as visits,
         count(*) filter (where name = 'demo_used')    as used_demo,
         count(*) filter (where name = 'cta_click')    as clicked_apply,
         count(*) filter (where name = 'form_started') as started_form
  from public.events
  group by source
),
a as (
  select source, count(distinct lower(email)) as applications
  from public.applications
  group by source
)
select coalesce(e.source, a.source)  as source,
       coalesce(e.visits, 0)         as visits,
       coalesce(e.used_demo, 0)      as used_demo,
       coalesce(e.clicked_apply, 0)  as clicked_apply,
       coalesce(e.started_form, 0)   as started_form,
       coalesce(a.applications, 0)   as applications,
       case when coalesce(e.visits, 0) > 0
            then round(100.0 * coalesce(a.applications, 0) / e.visits, 1)
       end                           as apply_rate_pct
from e full join a on a.source = e.source
order by visits desc;

-- The whole experiment on one line, measured against the working thresholds.
create or replace view public.experiment_totals
with (security_invoker = true) as
select (select count(*) from public.events where name = 'visit')            as visits,
       (select count(distinct lower(email)) from public.applications)       as applications,
       case when (select count(*) from public.events where name = 'visit') > 0
            then round(100.0 * (select count(distinct lower(email)) from public.applications)
                             / (select count(*) from public.events where name = 'visit'), 1)
       end                                                                  as apply_rate_pct,
       (select min(created_at) from public.events)                          as first_visit,
       (select max(created_at) from public.events)                          as latest_visit;

revoke all on public.funnel_by_source  from anon, authenticated;
revoke all on public.experiment_totals from anon, authenticated;
