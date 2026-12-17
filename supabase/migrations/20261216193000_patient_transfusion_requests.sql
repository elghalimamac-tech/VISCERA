-- Dossier transfusionnel par séjour VISCERA, sans rapprochement par homonymie.
create table public.patient_transfusion_requests (
  id uuid primary key default gen_random_uuid(),
  hospital_id text not null references public.viscera_hospitals(id),
  patient_ref text not null check(patient_ref ~ '^(BLOC-[0-9]+|MANUAL-[0-9a-f-]{36})$'),
  product text not null check(product in ('CGR','PFC','PLAQUETTES','AUTRE')),
  quantity integer not null check(quantity > 0),
  urgency text not null check(urgency in ('Programmee','Urgente','Urgence vitale')),
  status text not null default 'Brouillon' check(status in ('Brouillon','Transmise','Livraison partielle','Livree','Cloturee','Annulee')),
  details jsonb not null check(jsonb_typeof(details)='object' and octet_length(details::text)<=64000),
  author_id uuid not null default auth.uid() references auth.users(id),
  updated_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index patient_transfusion_requests_scope_idx on public.patient_transfusion_requests(hospital_id, patient_ref, created_at desc);
alter table public.patient_transfusion_requests enable row level security;
revoke all on public.patient_transfusion_requests from public,anon,authenticated;
grant select, insert(hospital_id,patient_ref,product,quantity,urgency,status,details),
 update(quantity,urgency,status,details) on public.patient_transfusion_requests to authenticated;

create function public.viscera_transfusion_patient_exists(p_hospital text,p_ref text)
returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from public.manual_patient_records m where m.hospital_id=p_hospital and 'MANUAL-'||m.id::text=p_ref)
 or exists(select 1 from public.bloc_program_entries b where b.hospital_id=p_hospital and 'BLOC-'||b.id::text=p_ref);
$$;
revoke all on function public.viscera_transfusion_patient_exists(text,text) from public,anon;
grant execute on function public.viscera_transfusion_patient_exists(text,text) to authenticated;
create policy transfusion_read on public.patient_transfusion_requests for select to authenticated
 using(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.viscera_transfusion_patient_exists(hospital_id,patient_ref));
create policy transfusion_insert on public.patient_transfusion_requests for insert to authenticated
 with check(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.viscera_transfusion_patient_exists(hospital_id,patient_ref)
 and author_id=(select auth.uid()) and updated_by=(select auth.uid()));
create policy transfusion_update on public.patient_transfusion_requests for update to authenticated
 using(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.viscera_transfusion_patient_exists(hospital_id,patient_ref))
 with check(hospital_id='huim6' and public.viscera_has_hospital_access(hospital_id) and public.viscera_transfusion_patient_exists(hospital_id,patient_ref) and updated_by=(select auth.uid()));

-- Renvoie le séjour canonique en premier et toutes les références opératoires
-- explicitement rapprochées. Ne jamais faire de fusion sur le nom du patient.
create function public.viscera_transfusion_refs(p_hospital text,p_ref text)
returns text[] language plpgsql stable security invoker set search_path='' as $$
declare canonical text; refs text[];
begin
 if p_hospital<>'huim6' or not public.viscera_has_hospital_access(p_hospital)
    or not public.viscera_transfusion_patient_exists(p_hospital,p_ref) then
   raise exception 'Dossier non accessible' using errcode='42501';
 end if;
 canonical:=p_ref;
 select 'MANUAL-'||l.manual_id::text into canonical
 from public.manual_bloc_links l where l.hospital_id=p_hospital and 'BLOC-'||l.entry_id::text=p_ref;
 canonical:=coalesce(canonical,p_ref);
 select array_agg('BLOC-'||l.entry_id::text order by l.entry_id) into refs
 from public.manual_bloc_links l where l.hospital_id=p_hospital and 'MANUAL-'||l.manual_id::text=canonical;
 return array[canonical]||coalesce(refs,array[]::text[]);
end;
$$;
revoke all on function public.viscera_transfusion_refs(text,text) from public,anon;
grant execute on function public.viscera_transfusion_refs(text,text) to authenticated;

-- Journal des versions détaillées inaccessible aux clients ordinaires.
create table viscera_private.transfusion_request_audit (
 audit_id bigint generated always as identity primary key,
 request_id uuid not null,
 recorded_at timestamptz not null default clock_timestamp(),
 actor uuid not null,
 snapshot jsonb not null
);
alter table viscera_private.transfusion_request_audit enable row level security;
revoke all on viscera_private.transfusion_request_audit from public,anon,authenticated;
create function viscera_private.transfusion_editor() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 new.updated_by:=auth.uid(); new.updated_at:=clock_timestamp(); return new;
end;
$$;
revoke all on function viscera_private.transfusion_editor() from public,anon,authenticated;
create trigger transfusion_editor before update on public.patient_transfusion_requests for each row execute function viscera_private.transfusion_editor();
create function viscera_private.transfusion_audit() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into viscera_private.transfusion_request_audit(request_id,actor,snapshot)
 values(new.id,new.updated_by,to_jsonb(new)); return new;
end;
$$;
revoke all on function viscera_private.transfusion_audit() from public,anon,authenticated;
create trigger transfusion_audit after insert or update on public.patient_transfusion_requests for each row execute function viscera_private.transfusion_audit();
