create table public.patient_death_reports (
 hospital_id text not null references public.viscera_hospitals(id),
 patient_ref text not null check (patient_ref ~ '^(BLOC-[0-9]+|MANUAL-[0-9a-fA-F-]{36})$'),
 death_date date not null check (death_date <= (now() at time zone 'Africa/Casablanca')::date),
 reason text not null check (length(trim(reason)) between 1 and 4000),
 reported_by uuid not null default auth.uid() references auth.users(id),
 reported_at timestamptz not null default now(),
 primary key (hospital_id,patient_ref)
);
alter table public.patient_death_reports enable row level security;
revoke all on public.patient_death_reports from public,anon,authenticated;
grant select,insert(hospital_id,patient_ref,death_date,reason) on public.patient_death_reports to authenticated;
create policy death_reports_read on public.patient_death_reports for select to authenticated using (hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id));
create policy death_reports_insert on public.patient_death_reports for insert to authenticated with check (
 reported_by=(select auth.uid()) and hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id)
 and (exists(select 1 from public.manual_patient_records m where m.hospital_id=patient_death_reports.hospital_id and 'MANUAL-'||m.id::text=patient_death_reports.patient_ref)
 or exists(select 1 from public.bloc_program_entries b where b.hospital_id=patient_death_reports.hospital_id and 'BLOC-'||b.id::text=patient_death_reports.patient_ref))
);
