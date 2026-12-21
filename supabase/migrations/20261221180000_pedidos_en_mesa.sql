-- Pedidos hechos desde la mesa (QR en cada mesa): tipo 'En mesa', número de mesa y celular opcional
alter table public.pedidos drop constraint pedidos_tipo_check;
alter table public.pedidos add constraint pedidos_tipo_check check (tipo in ('Delivery','Recojo en local','Reservar mesa','En mesa'));
alter table public.pedidos alter column celular drop not null;
alter table public.pedidos add column mesa smallint check (mesa between 1 and 99);
alter table public.pedidos add constraint pedidos_mesa_tipo_check check ((tipo = 'En mesa') = (mesa is not null));
alter table public.pedidos add constraint pedidos_celular_requerido check (tipo = 'En mesa' or celular is not null);

drop function public.crear_pedido(text,text,text,jsonb,text,date,time,text,text,text);

create function public.crear_pedido(
  p_tipo text, p_nombre text, p_celular text, p_items jsonb,
  p_direccion text default null, p_fecha date default null, p_hora time default null,
  p_personas text default null, p_picante text default null, p_nota text default null,
  p_mesa int default null)
returns table (codigo text, total numeric)
language plpgsql security definer set search_path = '' as $$
declare
  v_items jsonb := '[]'::jsonb;
  v_total numeric := 0;
  r record;
  v_id bigint;
  v_nombre text := trim(coalesce(p_nombre,''));
  v_cel text := nullif(trim(coalesce(p_celular,'')),'');
begin
  if p_tipo not in ('Delivery','Recojo en local','Reservar mesa','En mesa') then raise exception 'Tipo de pedido no válido'; end if;
  if p_tipo = 'En mesa' then
    if p_mesa is null or p_mesa not between 1 and 99 then raise exception 'Número de mesa no válido'; end if;
    if v_nombre = '' then v_nombre := 'Mesa ' || p_mesa; end if;
    if v_cel is not null and char_length(v_cel) < 6 then v_cel := null; end if;
  else
    if v_nombre = '' or v_cel is null then raise exception 'Faltan nombre o celular'; end if;
  end if;
  if p_tipo = 'Delivery' and coalesce(trim(p_direccion),'') = '' then raise exception 'Falta la dirección de entrega'; end if;
  if p_tipo = 'Reservar mesa' and (p_fecha is null or p_hora is null) then raise exception 'Faltan día u hora de la reserva'; end if;
  if p_tipo = 'Reservar mesa' and p_fecha < (now() at time zone 'America/Lima')::date then raise exception 'La fecha de reserva ya pasó'; end if;
  if jsonb_typeof(coalesce(p_items,'[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_items,'[]'::jsonb)) > 40 then raise exception 'Pedido no válido'; end if;
  if p_tipo <> 'Reservar mesa' and jsonb_array_length(coalesce(p_items,'[]'::jsonb)) = 0 then raise exception 'El pedido está vacío'; end if;

  for r in
    select pl.id, pl.nombre, pl.precio, least(greatest((it->>'q')::int, 0), 50) as q
    from jsonb_array_elements(coalesce(p_items,'[]'::jsonb)) it
    join public.platos pl on pl.id = it->>'id' and pl.activo
  loop
    if r.q > 0 then
      v_items := v_items || jsonb_build_array(jsonb_build_object('id', r.id, 'n', r.nombre, 'p', r.precio, 'q', r.q));
      v_total := v_total + r.precio * r.q;
    end if;
  end loop;
  if p_tipo <> 'Reservar mesa' and jsonb_array_length(v_items) = 0 then raise exception 'Los platos del pedido no están disponibles'; end if;

  insert into public.pedidos (tipo, nombre, celular, direccion, fecha_reserva, hora_reserva, personas, picante, nota, items, total, mesa)
  values (p_tipo, left(v_nombre,80), left(v_cel,20),
          case when p_tipo = 'Delivery' then left(trim(p_direccion),200) end,
          case when p_tipo = 'Reservar mesa' then p_fecha end,
          case when p_tipo = 'Reservar mesa' then p_hora end,
          case when p_tipo = 'Reservar mesa' then left(p_personas,20) end,
          left(p_picante,20), left(p_nota,300), v_items, v_total,
          case when p_tipo = 'En mesa' then p_mesa end)
  returning id into v_id;

  return query select p.codigo, p.total from public.pedidos p where p.id = v_id;
end $$;

revoke all on function public.crear_pedido(text,text,text,jsonb,text,date,time,text,text,text,int) from public;
grant execute on function public.crear_pedido(text,text,text,jsonb,text,date,time,text,text,text,int) to anon, authenticated;
