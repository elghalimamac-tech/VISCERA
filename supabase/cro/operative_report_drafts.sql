create table public.operative_report_drafts (
 id uuid primary key default gen_random_uuid(),
 hospital_id text not null references public.viscera_hospitals(id),
 author_id uuid not null default auth.uid() references auth.users(id),
 answers jsonb not null check (jsonb_typeof(answers) = 'object' and octet_length(answers::text) <= 131072),
 report_text text not null check (length(report_text) between 1 and 65536),
 schema_version integer not null default 1 check (schema_version > 0),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.operative_report_drafts enable row level security;
revoke all on public.operative_report_drafts from public, anon, authenticated;
grant select, insert (hospital_id, answers, report_text, schema_version), update (answers, report_text, schema_version, updated_at) on public.operative_report_drafts to authenticated;
create index operative_report_drafts_author_hospital_idx on public.operative_report_drafts(author_id,hospital_id,updated_at desc);
create policy cro_drafts_read on public.operative_report_drafts for select to authenticated using (author_id = (select auth.uid()) and hospital_id = 'huim6' and public.viscera_has_hospital_access(hospital_id));
create policy cro_drafts_insert on public.operative_report_drafts for insert to authenticated with check (author_id = (select auth.uid()) and hospital_id = 'huim6' and public.viscera_has_hospital_access(hospital_id));
create policy cro_drafts_update on public.operative_report_drafts for update to authenticated using (author_id = (select auth.uid()) and hospital_id = 'huim6' and public.viscera_has_hospital_access(hospital_id)) with check (author_id = (select auth.uid()) and hospital_id = 'huim6' and public.viscera_has_hospital_access(hospital_id));