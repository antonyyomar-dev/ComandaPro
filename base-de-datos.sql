-- Ejecutar UNA vez en Supabase > SQL Editor
create table mesas (
  numero int primary key,
  token text not null unique default replace(gen_random_uuid()::text,'-','')
);
create table platos (
  id int generated always as identity primary key,
  categoria text not null,
  nombre text not null,
  precio numeric(8,2) not null check (precio >= 0),
  disponible boolean not null default true
);
create table pedidos (
  id bigint generated always as identity primary key,
  mesa int not null references mesas,
  estado text not null default 'nuevo' check (estado in ('nuevo','confirmado','anulado')),
  impreso boolean not null default false,
  total numeric(10,2) not null default 0,
  creado timestamptz not null default now()
);
create table detalle (
  id bigint generated always as identity primary key,
  pedido_id bigint not null references pedidos on delete cascade,
  nombre text not null,
  precio numeric(8,2) not null,
  cantidad int not null check (cantidad between 1 and 20),
  nota text not null default ''
);
create table personal (user_id uuid primary key references auth.users on delete cascade);

create function es_personal() returns boolean
language sql security definer set search_path = public stable
as $$ select exists(select 1 from personal where user_id = auth.uid()) $$;

create function mesa_de(p_token text) returns int
language sql security definer set search_path = public stable
as $$ select numero from mesas where token = p_token $$;

-- El cliente solo puede pedir por aquí: el precio lo pone la base de datos
create function crear_pedido(p_token text, p_items jsonb) returns bigint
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
  update pedidos set total = (select sum(precio*cantidad) from detalle where pedido_id = v_id) where id = v_id;
  return v_id;
end $$;

alter table mesas enable row level security;
alter table platos enable row level security;
alter table pedidos enable row level security;
alter table detalle enable row level security;
alter table personal enable row level security;

create policy ver_carta on platos for select using (true);
create policy editar_carta on platos for update to authenticated using (es_personal()) with check (es_personal());
create policy ver_pedidos on pedidos for select to authenticated using (es_personal());
create policy cambiar_pedidos on pedidos for update to authenticated using (es_personal()) with check (es_personal());
create policy ver_detalle on detalle for select to authenticated using (es_personal());
create policy ver_mesas on mesas for select to authenticated using (es_personal());

grant usage on schema public to anon, authenticated;
grant select on platos to anon, authenticated;
grant update (precio, disponible) on platos to authenticated;
grant select on pedidos, detalle, mesas to authenticated;
grant update (estado, impreso) on pedidos to authenticated;
grant execute on function crear_pedido(text, jsonb), mesa_de(text), es_personal() to anon, authenticated;

-- Datos iniciales: CAMBIAR por la carta y la cantidad de mesas reales
insert into mesas(numero) select generate_series(1,10);
insert into platos(categoria, nombre, precio) values
 ('Entradas','Causa limeña',14), ('Fondos','Lomo saltado',28),
 ('Fondos','Ají de gallina',22), ('Bebidas','Chicha morada (jarra)',15);

-- Permite agregar, editar y eliminar platos desde el panel
create policy crear_platos on platos for insert to authenticated with check (es_personal());
create policy borrar_platos on platos for delete to authenticated using (es_personal());
grant insert, update, delete on platos to authenticated;
