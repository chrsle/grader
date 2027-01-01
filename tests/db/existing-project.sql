-- A project the older website used: open tables with rows in them, and a required photo.
create table public.answer_keys (id bigserial primary key, extracted_text text, created_at timestamptz default now());
create table public.test_results (id bigserial primary key, test_type text, student_name text, image_path text not null,
  student_answers text, verification_result jsonb, created_at timestamptz default now());
alter table public.answer_keys enable row level security;
create policy "anyone" on public.answer_keys for all using (true) with check (true);
insert into public.answer_keys (extracted_text) values ('[]');
insert into public.test_results (student_name, image_path) values ('A', 'https://example.test/a.png');
