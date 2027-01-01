-- Safe to run on the project the website already uses: it creates what is missing and
-- closes direct browser access, and it deletes no data.

create table if not exists public.answer_keys (
  id bigint generated always as identity primary key,
  extracted_text text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.test_results (
  id bigint generated always as identity primary key,
  test_type text,
  student_name text,
  image_path text,
  student_answers text,
  verification_result jsonb,
  created_at timestamptz not null default now()
);
-- Photos are no longer uploaded, so new rows have no image_path.
alter table public.test_results alter column image_path drop not null;

-- How many checks each Apple Account used in a month. `account` is a keyed hash of the
-- App Store's own ID for the download; there is no name, email or device here.
create table public.grader_app_usage (
  account text not null,
  month date not null,
  checks integer not null default 0 check (checks >= 0),
  primary key (account, month)
);

create table public.grader_daily_checks (
  day date primary key,
  checks integer not null default 0
);

-- These hold student work. Only the server (service role) may read or write them; the
-- older site let any visitor's browser do both.
do $$
declare
  t text;
  p record;
begin
  foreach t in array array['answer_keys', 'test_results', 'grader_app_usage', 'grader_daily_checks'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    for p in select policyname from pg_policies where schemaname = 'public' and tablename = t loop
      execute format('drop policy %I on public.%I', p.policyname, t);
    end loop;
  end loop;
end $$;

-- The older site put photos of student work in this bucket, where anyone with a link could
-- open them. Nothing uploads to it now. Old photos stay until you delete them.
update storage.buckets set public = false where id = 'student_tests';

-- Takes one check from the month's allowance and the whole app's daily cap, or neither.
create function public.grader_take_check(p_account text, p_limit integer, p_daily_cap integer)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  today date := (now() at time zone 'utc')::date;
  this_month date := date_trunc('month', now() at time zone 'utc')::date;
  used integer;
  today_total integer;
begin
  insert into public.grader_app_usage (account, month) values (p_account, this_month) on conflict do nothing;
  update public.grader_app_usage set checks = checks + 1
    where account = p_account and month = this_month and checks < p_limit
    returning checks into used;
  if not found then
    select checks into used from public.grader_app_usage where account = p_account and month = this_month;
    return jsonb_build_object('outcome', 'limit', 'used', used);
  end if;

  insert into public.grader_daily_checks (day) values (today) on conflict do nothing;
  update public.grader_daily_checks set checks = checks + 1
    where day = today and checks < p_daily_cap
    returning checks into today_total;
  if not found then
    update public.grader_app_usage set checks = checks - 1 where account = p_account and month = this_month;
    return jsonb_build_object('outcome', 'busy', 'used', used - 1);
  end if;

  -- Once a day, forget counts nobody needs.
  if today_total = 1 then
    delete from public.grader_app_usage where month < this_month - interval '2 months';
    delete from public.grader_daily_checks where day < today - 90;
  end if;
  return jsonb_build_object('outcome', 'ok', 'used', used);
end $$;

-- Gives back a check that failed. The daily cap keeps counting it: it may have cost money.
create function public.grader_return_check(p_account text)
returns void
language sql
set search_path = ''
as $$
  update public.grader_app_usage set checks = checks - 1
  where account = p_account and month = date_trunc('month', now() at time zone 'utc')::date and checks > 0;
$$;

revoke all on function public.grader_take_check(text, integer, integer) from public, anon, authenticated;
revoke all on function public.grader_return_check(text) from public, anon, authenticated;
grant execute on function public.grader_take_check(text, integer, integer) to service_role;
grant execute on function public.grader_return_check(text) to service_role;
