-- Attestations administratives manuelles, distinctes d'une autorisation de transfuser.
-- Les horodatages et identités sont calculés côté serveur, jamais par le client.
alter table public.patient_transfusion_requests
  add column documents_verified_at timestamptz,
  add column documents_verified_by uuid references auth.users(id),
  add column request_sent_at timestamptz,
  add column request_sent_by uuid references auth.users(id);

create function viscera_private.transfusion_attestations()
returns trigger language plpgsql security invoker set search_path='' as $$
declare
  actor uuid := auth.uid();
  prescription_changed boolean := false;
  review_changed boolean := false;
begin
  if tg_op = 'UPDATE' then
    prescription_changed := new.quantity is distinct from old.quantity
      or new.urgency is distinct from old.urgency
      or exists (
        select 1 from unnest(array['indication','prescriber','qualifications','requestedFor','otherProduct']) as fields(key)
        where new.details->fields.key is distinct from old.details->fields.key
      );
    review_changed := prescription_changed or exists (
      select 1 from unnest(array['stamped','followup','navette','documentRefs',
      'group1','group2','sample1','sample2','date1','date2','lab1','lab2',
      'rai','raiDate','raiRef','raiComment','raiReviewed','navetteRef','followupRef']) as fields(key)
      where new.details->fields.key is distinct from old.details->fields.key
    );
    new.documents_verified_at := old.documents_verified_at;
    new.documents_verified_by := old.documents_verified_by;
    new.request_sent_at := old.request_sent_at;
    new.request_sent_by := old.request_sent_by;
  else
    new.documents_verified_at := null;
    new.documents_verified_by := null;
    new.request_sent_at := null;
    new.request_sent_by := null;
  end if;

  if new.details->'documentsVerified' = 'true'::jsonb then
    if new.documents_verified_at is null or review_changed then
      new.documents_verified_at := clock_timestamp();
      new.documents_verified_by := actor;
    end if;
  else
    new.documents_verified_at := null;
    new.documents_verified_by := null;
  end if;

  if new.details->'requestSent' = 'true'::jsonb then
    if new.request_sent_at is null or prescription_changed then
      new.request_sent_at := clock_timestamp();
      new.request_sent_by := actor;
    end if;
    if new.status = 'Brouillon' then new.status := 'Transmise'; end if;
  else
    new.request_sent_at := null;
    new.request_sent_by := null;
    if new.status = 'Transmise' then new.status := 'Brouillon'; end if;
  end if;
  -- Ne jamais déduire une autorisation médicale de ces deux attestations.
  -- L'historique des versions existant conserve aussi les attestations retirées.
  return new;
end;
$$;
revoke all on function viscera_private.transfusion_attestations() from public,anon,authenticated;
create trigger transfusion_attestations before insert or update
  on public.patient_transfusion_requests for each row execute function viscera_private.transfusion_attestations();
