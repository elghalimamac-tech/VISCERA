create table public.patient_operative_reports (
 id uuid primary key default gen_random_uuid(),
 hospital_id text not null references public.viscera_hospitals(id),
 patient_ref text not null check (patient_ref ~ '^(BLOC-[0-9]+|MANUAL-[0-9a-fA-F-]{36})$'),
 author_id uuid not null default auth.uid() references auth.users(id),
 updated_by uuid not null default auth.uid() references auth.users(id),
 answers jsonb not null check (jsonb_typeof(answers)='object' and octet_length(answers::text)<=131072),
 report_text text not null check(length(report_text) between 1 and 65536),
 schema_version integer not null default 1,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.patient_operative_reports enable row level security;
revoke all on public.patient_operative_reports from public,anon,authenticated;
grant select,insert(hospital_id,patient_ref,answers,report_text,schema_version),update(answers,report_text,schema_version) on public.patient_operative_reports to authenticated;
create index patient_operative_reports_patient_idx on public.patient_operative_reports(hospital_id,patient_ref,updated_at desc);
create function public.cro_patient_ref_exists(p_hospital text,p_ref text) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from public.manual_patient_records m where m.hospital_id=p_hospital and 'MANUAL-'||m.id::text=p_ref)
 or exists(select 1 from public.bloc_program_entries b where b.hospital_id=p_hospital and 'BLOC-'||b.id::text=p_ref);
$$;
revoke all on function public.cro_patient_ref_exists(text,text) from public,anon;
grant execute on function public.cro_patient_ref_exists(text,text) to authenticated;
create policy patient_cro_read on public.patient_operative_reports for select to authenticated using(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.cro_patient_ref_exists(hospital_id,patient_ref));
create policy patient_cro_insert on public.patient_operative_reports for insert to authenticated with check(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and author_id=(select auth.uid()) and updated_by=(select auth.uid()) and public.cro_patient_ref_exists(hospital_id,patient_ref));
create policy patient_cro_update on public.patient_operative_reports for update to authenticated using(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.cro_patient_ref_exists(hospital_id,patient_ref)) with check(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and updated_by=(select auth.uid()) and public.cro_patient_ref_exists(hospital_id,patient_ref));
create function public.cro_record_editor() returns trigger language plpgsql security invoker set search_path='' as $$ begin new.updated_by=auth.uid(); new.updated_at=clock_timestamp(); return new; end; $$;
revoke all on function public.cro_record_editor() from public,anon,authenticated;
create trigger patient_cro_editor before update on public.patient_operative_reports for each row execute function public.cro_record_editor();
