-- Roles: admin, mozo, cocina. Ejecutar UNA vez, después de actualizacion-3.sql
begin;
-- quienes ya estaban autorizados quedan como admin; los nuevos, como mozo
alter table personal add column rol text not null default 'admin' check (rol in ('admin','mozo','cocina'));
alter table personal alter column rol set default 'mozo';

create function mi_rol() returns text
language sql security definer set search_path = public stable
as $$ select rol from personal where user_id = auth.uid() $$;
grant execute on function mi_rol() to anon, authenticated;

drop policy ver_pedidos on pedidos;
create policy ver_pedidos on pedidos for select to authenticated using (
  mi_rol() = 'admin'
  or (creado > now() - interval '24 hours' and (mi_rol() = 'mozo' or (mi_rol() = 'cocina' and estado = 'confirmado'))));
drop policy ver_detalle on detalle;
create policy ver_detalle on detalle for select to authenticated
  using (exists (select 1 from pedidos p where p.id = pedido_id));

create function proteger_estado() returns trigger language plpgsql as $$
begin
  if new.estado <> old.estado and coalesce(mi_rol(),'') = 'cocina' then
    raise exception 'Cocina no puede cambiar el estado';
  end if;
  return new;
end $$;
create trigger antes_de_estado before update on pedidos for each row execute function proteger_estado();

drop policy editar_carta on platos;
drop policy crear_platos on platos;
drop policy borrar_platos on platos;
create policy editar_carta on platos for update to authenticated using (mi_rol() = 'admin') with check (mi_rol() = 'admin');
create policy crear_platos on platos for insert to authenticated with check (mi_rol() = 'admin');
create policy borrar_platos on platos for delete to authenticated using (mi_rol() = 'admin');
drop policy ver_mesas on mesas;
create policy ver_mesas on mesas for select to authenticated using (mi_rol() = 'admin');
commit;

-- Para dar rol a un usuario nuevo (crearlo antes en Authentication > Users):
-- insert into personal(user_id, rol) select id, 'mozo' from auth.users where email = 'CORREO';
