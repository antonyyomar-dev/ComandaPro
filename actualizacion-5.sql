-- Pagos y pantalla de mesas. Ejecutar UNA vez, después de actualizacion-4.sql
begin;
alter table pedidos add column pago text not null default 'pendiente' check (pago in ('pendiente','por_verificar','pagado'));
alter table pedidos add column cerrado boolean not null default false;
-- para que las mesas empiecen limpias, se cierran los pedidos antiguos
update pedidos set cerrado = true where creado < now() - interval '3 hours';
grant update (pago, cerrado) on pedidos to authenticated;

create or replace function proteger_estado() returns trigger language plpgsql as $$
begin
  if coalesce(mi_rol(),'') = 'cocina'
     and (new.estado <> old.estado or new.pago <> old.pago or new.cerrado <> old.cerrado) then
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

create function numeros_mesas() returns setof int
language sql security definer set search_path = public stable
as $$ select numero from mesas where mi_rol() in ('admin','mozo') order by numero $$;

-- El cliente solo AVISA que pagó; quien confirma es el personal
create function avisar_pago(p_token text, p_ids bigint[]) returns void
language sql security definer set search_path = public as $$
  update pedidos p set pago = 'por_verificar' from mesas m
  where m.numero = p.mesa and m.token = p_token and p.id = any(p_ids)
    and p.estado = 'confirmado' and p.pago = 'pendiente' and not p.cerrado
$$;

drop function estado_pedidos(text, bigint[]);
create function estado_pedidos(p_token text, p_ids bigint[])
returns table(id bigint, estado text, total numeric, restante int, editable int, items jsonb, pago text)
language sql security definer set search_path = public stable as $$
  select p.id, p.estado, p.total,
    greatest(0, ceil(p.minutos - coalesce(extract(epoch from now() - p.confirmado)/60, 0)))::int,
    case when p.estado = 'nuevo' then greatest(0, ceil(120 - extract(epoch from now() - p.creado)))::int else 0 end,
    (select jsonb_agg(jsonb_build_object('id', d.plato_id, 'nombre', d.nombre, 'precio', d.precio,
       'cantidad', d.cantidad, 'nota', d.nota) order by d.id) from detalle d where d.pedido_id = p.id),
    p.pago
  from pedidos p join mesas m on m.numero = p.mesa
  where m.token = p_token and p.id = any(p_ids) and not p.cerrado and p.creado > now() - interval '12 hours'
  order by p.id desc
$$;
grant execute on function numeros_mesas(), avisar_pago(text, bigint[]), estado_pedidos(text, bigint[]) to anon, authenticated;
commit;
