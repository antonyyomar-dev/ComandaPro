-- Resumen y edición del pedido por el cliente. Ejecutar UNA vez, después de actualizacion-2.sql
begin;
alter table detalle add column plato_id int;
alter table pedidos add column editado boolean not null default false;

create function poner_items(p_id bigint, p_items jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare it jsonb; v_plato platos; v_min int := 0;
begin
  if p_items is null or jsonb_array_length(p_items) not between 1 and 30 then
    raise exception 'Pedido vacío o demasiado grande';
  end if;
  delete from detalle where pedido_id = p_id;
  for it in select * from jsonb_array_elements(p_items) loop
    select * into v_plato from platos where id = (it->>'id')::int and disponible;
    if v_plato.id is null then raise exception 'Un plato se agotó. Revisa tu pedido'; end if;
    insert into detalle(pedido_id, plato_id, nombre, precio, cantidad, nota)
    values (p_id, v_plato.id, v_plato.nombre, v_plato.precio, (it->>'cantidad')::int, left(coalesce(it->>'nota',''),80));
    v_min := greatest(v_min, v_plato.minutos);
  end loop;
  update pedidos set minutos = v_min,
    total = (select sum(precio*cantidad) from detalle where pedido_id = p_id) where id = p_id;
end $$;
revoke execute on function poner_items(bigint, jsonb) from public, anon, authenticated;

create or replace function crear_pedido(p_token text, p_items jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_mesa int; v_id bigint;
begin
  select numero into v_mesa from mesas where token = p_token for update;
  if v_mesa is null then raise exception 'QR no válido'; end if;
  if (select count(*) from pedidos where mesa = v_mesa and estado = 'nuevo' and creado > now() - interval '3 hours') >= 3 then
    raise exception 'Ya hay pedidos por confirmar. Llama al mozo';
  end if;
  insert into pedidos(mesa) values (v_mesa) returning id into v_id;
  perform poner_items(v_id, p_items);
  return v_id;
end $$;

create function editar_pedido(p_token text, p_id bigint, p_items jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform 1 from pedidos p join mesas m on m.numero = p.mesa
    where p.id = p_id and m.token = p_token and p.estado = 'nuevo'
      and p.creado > now() - interval '2 minutes'
    for update of p;
  if not found then raise exception 'Ya no se puede editar. Llama al mozo'; end if;
  perform poner_items(p_id, p_items);
  update pedidos set editado = true where id = p_id;
end $$;

drop function estado_pedidos(text, bigint[]);
create function estado_pedidos(p_token text, p_ids bigint[])
returns table(id bigint, estado text, total numeric, restante int, editable int, items jsonb)
language sql security definer set search_path = public stable as $$
  select p.id, p.estado, p.total,
    greatest(0, ceil(p.minutos - coalesce(extract(epoch from now() - p.confirmado)/60, 0)))::int,
    case when p.estado = 'nuevo' then greatest(0, ceil(120 - extract(epoch from now() - p.creado)))::int else 0 end,
    (select jsonb_agg(jsonb_build_object('id', d.plato_id, 'nombre', d.nombre, 'precio', d.precio,
       'cantidad', d.cantidad, 'nota', d.nota) order by d.id) from detalle d where d.pedido_id = p.id)
  from pedidos p join mesas m on m.numero = p.mesa
  where m.token = p_token and p.id = any(p_ids) and p.creado > now() - interval '3 hours'
  order by p.id desc
$$;
grant execute on function editar_pedido(text, bigint, jsonb), estado_pedidos(text, bigint[]) to anon, authenticated;
commit;
