-- Método de pago y nombre de quien yapea. Ejecutar UNA vez, después de actualizacion-5.sql
begin;
alter table pedidos add column pago_metodo text check (pago_metodo in ('yape','efectivo','tarjeta','caja'));
alter table pedidos add column pago_nombre text not null default '';
grant update (pago_metodo) on pedidos to authenticated;

create or replace function proteger_estado() returns trigger language plpgsql as $$
begin
  if coalesce(mi_rol(),'') = 'cocina' and (new.estado <> old.estado or new.pago <> old.pago
     or new.cerrado <> old.cerrado or new.pago_metodo is distinct from old.pago_metodo) then
    raise exception 'Cocina no puede cambiar estados ni pagos';
  end if;
  if new.pago <> old.pago and new.estado <> 'confirmado' then
    raise exception 'Solo se cobran pedidos confirmados';
  end if;
  if new.estado = 'anulado' and old.pago = 'pagado' then
    raise exception 'No se puede anular un pedido pagado';
  end if;
  return new;
end $$;

drop function avisar_pago(text, bigint[]);
create function avisar_pago(p_token text, p_ids bigint[], p_metodo text, p_nombre text default '') returns void
language plpgsql security definer set search_path = public as $$
declare v_nombre text := left(btrim(coalesce(p_nombre,'')), 40);
begin
  if p_metodo not in ('yape','caja') or p_metodo is null then raise exception 'Método no válido'; end if;
  if p_metodo = 'yape' and v_nombre = '' then raise exception 'Escribe el nombre de quien yapeó'; end if;
  update pedidos p set pago = 'por_verificar', pago_metodo = p_metodo,
    pago_nombre = case when p_metodo = 'yape' then v_nombre else '' end
  from mesas m
  where m.numero = p.mesa and m.token = p_token and p.id = any(p_ids)
    and p.estado = 'confirmado' and p.pago <> 'pagado' and not p.cerrado;
end $$;
grant execute on function avisar_pago(text, bigint[], text, text) to anon, authenticated;
commit;
