-- Permite agregar, editar y eliminar platos desde el panel
create policy crear_platos on platos for insert to authenticated with check (es_personal());
create policy borrar_platos on platos for delete to authenticated using (es_personal());
grant insert, update, delete on platos to authenticated;
