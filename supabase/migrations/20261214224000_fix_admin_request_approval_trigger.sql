create or replace function public.admin_decide_group_request(p_request_id uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare r public.challenge_join_requests%rowtype;
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  if p_status not in ('approved','rejected') then raise exception 'Geçersiz başvuru durumu.'; end if;
  select * into r from public.challenge_join_requests where id=p_request_id for update;
  if not found then raise exception 'Başvuru bulunamadı.'; end if;
  if r.status <> 'pending' then raise exception 'Bu başvuru daha önce değerlendirilmiş.'; end if;
  -- The existing BEFORE UPDATE trigger validates capacity and creates the membership.
  update public.challenge_join_requests set status=p_status where id=p_request_id;
end;
$$;