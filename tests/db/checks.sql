-- Browsers (anon and signed-in roles) can't touch any table or function.
do $$
declare
  r text; t text; f text;
begin
  foreach r in array array['anon', 'authenticated'] loop
    foreach t in array array['answer_keys', 'test_results', 'grader_app_usage', 'grader_daily_checks'] loop
      assert not has_table_privilege(r, 'public.' || t, 'select, insert, update, delete'), format('%s can use %s', r, t);
    end loop;
    foreach f in array array['public.grader_take_check(text, integer, integer)', 'public.grader_return_check(text)'] loop
      assert not has_function_privilege(r, f, 'execute'), format('%s can run %s', r, f);
    end loop;
  end loop;
  assert (select count(*) from pg_policies where schemaname = 'public') = 0, 'an old policy is still there';
  assert (select bool_and(relrowsecurity) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r'), 'RLS is off somewhere';
  assert not (select public from storage.buckets where id = 'student_tests'), 'the photo bucket is still public';
end $$;

-- The server can do what the site does, and existing rows survive.
set role service_role;
insert into public.answer_keys (extracted_text) values ('[{"number":"1","text":"","answer":"4"}]');
insert into public.test_results (test_type, student_name, student_answers, verification_result) values ('Test', 'B', '[]', '[]');

do $$
declare
  a constant text := 'account-a';
begin
  -- The month's allowance: two checks, then no more.
  assert public.grader_take_check(a, 2, 100) = '{"outcome":"ok","used":1}', 'first';
  assert public.grader_take_check(a, 2, 100) = '{"outcome":"ok","used":2}', 'second';
  assert public.grader_take_check(a, 2, 100) = '{"outcome":"limit","used":2}', 'third';
  -- Subscribing raises the limit and keeps the count.
  assert public.grader_take_check(a, 5, 100) = '{"outcome":"ok","used":3}', 'after subscribing';
  -- A failed check is given back to the person but still counts toward the day's spending.
  perform public.grader_return_check(a);
  assert (select checks from public.grader_app_usage where account = a) = 2, 'returned';
  assert (select checks from public.grader_daily_checks) = 3, 'daily total';
  -- Nobody goes below zero, and giving back for a stranger does nothing.
  perform public.grader_return_check('nobody');
  -- The daily cap stops everyone and takes nothing from the person's allowance.
  assert public.grader_take_check('account-b', 5, 3) = '{"outcome":"busy","used":0}', 'daily cap';
  assert (select checks from public.grader_daily_checks) = 3, 'the cap was passed';
  assert public.grader_take_check('account-c', 0, 100) = '{"outcome":"limit","used":0}', 'a limit of zero';
  assert public.grader_take_check('account-c', 5, 0) = '{"outcome":"busy","used":0}', 'a cap of zero';
  -- Last month doesn't count, and old counts are forgotten on the first check of a day.
  delete from public.grader_daily_checks;
  insert into public.grader_app_usage values
    (a, date_trunc('month', now() at time zone 'utc')::date - interval '1 month', 50),
    (a, date_trunc('month', now() at time zone 'utc')::date - interval '3 months', 50);
  assert public.grader_take_check(a, 5, 100) = '{"outcome":"ok","used":3}', 'a new month starts at zero';
  assert (select count(*) from public.grader_app_usage where account = a) = 2, 'old counts are kept too long';
end $$;
reset role;
delete from public.grader_app_usage;
