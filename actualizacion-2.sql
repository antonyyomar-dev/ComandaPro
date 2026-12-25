-- Estado del pedido, tiempo estimado y total para el cliente
alter table platos add column minutos int not null default 15 check (minutos between 1 and 180);
alter table pedidos add column minutos int, add column confirmado timestamptz;

create function marcar_confirmado() returns trigger language plpgsql as $$
begin
  if new.estado = 'confirmado' and old.estado <> 'confirmado' then new.confirmado := now(); end if;
  return new;
end $$;
create trigger al_confirmar before update on pedidos for each row execute function marcar_confirmado();

create or replace function crear_pedido(p_token text, p_items jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_mesa int; v_id bigint; it jsonb; v_plato platos;
begin
  select numero into v_mesa from mesas where token = p_token for update;
  if v_mesa is null then raise exception 'QR no válido'; end if;
  if jsonb_array_length(p_items) not between 1 and 30 then raise exception 'Pedido vacío o demasiado grande'; end if;
  if (select count(*) from pedidos where mesa = v_mesa and estado = 'nuevo') >= 3 then
    raise exception 'Ya hay pedidos por confirmar. Llama al mozo';
  end if;
  insert into pedidos(mesa) values (v_mesa) returning id into v_id;
  for it in select * from jsonb_array_elements(p_items) loop
    select * into v_plato from platos where id = (it->>'id')::int and disponible;
    if v_plato.id is null then raise exception 'Un plato se agotó. Actualiza la página'; end if;
    insert into detalle(pedido_id, nombre, precio, cantidad, nota)
    values (v_id, v_plato.nombre, v_plato.precio, (it->>'cantidad')::int, left(coalesce(it->>'nota',''),80));
  end loop;
  update pedidos set total = (select sum(precio*cantidad) from detalle where pedido_id = v_id),
    minutos = (select max(pl.minutos) from jsonb_array_elements(p_items) e join platos pl on pl.id = (e->>'id')::int)
    where id = v_id;
  return v_id;
end $$;

create function estado_pedidos(p_token text, p_ids bigint[])
returns table(id bigint, estado text, total numeric, restante int)
language sql security definer set search_path = public stable as $$
  select p.id, p.estado, p.total,
    greatest(0, ceil(p.minutos - coalesce(extract(epoch from now() - p.confirmado)/60, 0)))::int
  from pedidos p join mesas m on m.numero = p.mesa
  where m.token = p_token and p.id = any(p_ids) and p.creado > now() - interval '3 hours'
  order by p.id desc
$$;
grant execute on function estado_pedidos(text, bigint[]) to anon, authenticated;
