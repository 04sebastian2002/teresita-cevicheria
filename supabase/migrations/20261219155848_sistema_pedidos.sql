-- Carta (precios oficiales: el total se calcula en el servidor con estos precios)
create table public.platos (
  id text primary key,
  nombre text not null,
  categoria text not null,
  descripcion text not null default '',
  precio numeric(8,2) not null check (precio >= 0),
  activo boolean not null default true,
  orden int not null default 0
);

-- Personal autorizado a ver el panel de comandas
create table public.personal (
  email text primary key,
  nombre text not null default '',
  creado timestamptz not null default now()
);

create table public.pedidos (
  id bigint generated always as identity primary key,
  codigo text generated always as ('T-' || lpad(id::text, 4, '0')) stored,
  creado timestamptz not null default now(),
  tipo text not null check (tipo in ('Delivery','Recojo en local','Reservar mesa')),
  estado text not null default 'nuevo' check (estado in ('nuevo','cocina','listo','en_camino','entregado','cancelado')),
  nombre text not null check (char_length(nombre) between 1 and 80),
  celular text not null check (char_length(celular) between 6 and 20),
  direccion text check (char_length(direccion) <= 200),
  fecha_reserva date,
  hora_reserva time,
  personas text check (char_length(personas) <= 20),
  picante text check (char_length(picante) <= 20),
  nota text check (char_length(nota) <= 300),
  items jsonb not null default '[]'::jsonb,
  total numeric(10,2) not null default 0,
  actualizado timestamptz not null default now()
);
create index pedidos_creado_idx on public.pedidos (creado desc);
create index pedidos_estado_idx on public.pedidos (estado);

create or replace function public.es_personal()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.personal where lower(email) = lower(coalesce(auth.jwt() ->> 'email','')));
$$;

alter table public.platos enable row level security;
alter table public.personal enable row level security;
alter table public.pedidos enable row level security;

create policy "carta visible para todos" on public.platos for select to anon, authenticated using (true);
create policy "personal edita carta" on public.platos for all to authenticated using ((select public.es_personal())) with check ((select public.es_personal()));
create policy "personal se ve" on public.personal for select to authenticated using ((select public.es_personal()));
create policy "personal ve pedidos" on public.pedidos for select to authenticated using ((select public.es_personal()));
create policy "personal actualiza pedidos" on public.pedidos for update to authenticated using ((select public.es_personal())) with check ((select public.es_personal()));
-- Nadie inserta directo: los clientes usan crear_pedido()

-- Crear pedido: valida, toma precios de la carta y devuelve el código
create or replace function public.crear_pedido(
  p_tipo text, p_nombre text, p_celular text, p_items jsonb,
  p_direccion text default null, p_fecha date default null, p_hora time default null,
  p_personas text default null, p_picante text default null, p_nota text default null)
returns table (codigo text, total numeric)
language plpgsql security definer set search_path = '' as $$
declare
  v_items jsonb := '[]'::jsonb;
  v_total numeric := 0;
  r record;
  v_id bigint;
begin
  if p_tipo not in ('Delivery','Recojo en local','Reservar mesa') then raise exception 'Tipo de pedido no válido'; end if;
  if coalesce(trim(p_nombre),'') = '' or coalesce(trim(p_celular),'') = '' then raise exception 'Faltan nombre o celular'; end if;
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

  insert into public.pedidos (tipo, nombre, celular, direccion, fecha_reserva, hora_reserva, personas, picante, nota, items, total)
  values (p_tipo, left(trim(p_nombre),80), left(trim(p_celular),20),
          case when p_tipo = 'Delivery' then left(trim(p_direccion),200) end,
          case when p_tipo = 'Reservar mesa' then p_fecha end,
          case when p_tipo = 'Reservar mesa' then p_hora end,
          case when p_tipo = 'Reservar mesa' then left(p_personas,20) end,
          left(p_picante,20), left(p_nota,300), v_items, v_total)
  returning id into v_id;

  return query select p.codigo, p.total from public.pedidos p where p.id = v_id;
end $$;

-- El cliente consulta el estado con su código y celular
create or replace function public.estado_pedido(p_codigo text, p_celular text)
returns table (codigo text, estado text, tipo text, creado timestamptz)
language sql stable security definer set search_path = '' as $$
  select p.codigo, p.estado, p.tipo, p.creado from public.pedidos p
  where p.codigo = upper(trim(p_codigo)) and regexp_replace(p.celular,'\D','','g') = regexp_replace(p_celular,'\D','','g');
$$;

create or replace function public.tocar_actualizado() returns trigger language plpgsql set search_path = '' as $$
begin new.actualizado := now(); return new; end $$;
create trigger pedidos_actualizado before update on public.pedidos for each row execute function public.tocar_actualizado();

revoke all on function public.crear_pedido(text,text,text,jsonb,text,date,time,text,text,text) from public;
revoke all on function public.estado_pedido(text,text) from public;
revoke all on function public.es_personal() from public;
grant execute on function public.crear_pedido(text,text,text,jsonb,text,date,time,text,text,text) to anon, authenticated;
grant execute on function public.estado_pedido(text,text) to anon, authenticated;
grant execute on function public.es_personal() to authenticated;

alter publication supabase_realtime add table public.pedidos;

insert into public.platos (id, nombre, categoria, descripcion, precio, orden) values
 ('clasico','Ceviche clásico','Ceviches','Pescado del día, limón, ají limo, cebolla roja, camote y choclo.',25,1),
 ('mixto','Ceviche mixto','Ceviches','Pescado, pulpo, calamar y langostinos en leche de tigre.',35,2),
 ('conchas','Ceviche de conchas negras','Ceviches','Conchas negras con su jugo, rocoto y cancha.',40,3),
 ('carretillero','Ceviche carretillero','Ceviches','Ceviche clásico con chicharrón de calamar crocante.',32,4),
 ('tiradito','Tiradito al ají amarillo','Tiraditos','Láminas de pescado en crema de ají amarillo.',28,5),
 ('leche','Leche de tigre','Tiraditos','El jugo del ceviche con pescado y cancha.',16,6),
 ('chicharron','Chicharrón de pescado','Calientes','Trozos crocantes con yuca y salsa criolla.',30,7),
 ('arroz','Arroz con mariscos','Calientes','Arroz al ají panca con mariscos y parmesano.',32,8),
 ('jalea','Jalea mixta','Calientes','Mariscos fritos, yuca, zarza criolla y tártara. Para 2.',48,9),
 ('parihuela','Parihuela','Calientes','Sopa concentrada de pescado y mariscos.',38,10),
 ('chicha','Chicha morada (jarra)','Bebidas','Maíz morado, piña, canela y clavo. Un litro.',12,11),
 ('maracuya','Maracuyá frozen','Bebidas','Jugo de maracuyá frapeado.',10,12),
 ('pisco','Pisco sour','Barra','El clásico de la casa',18,13),
 ('chilcano','Chilcano','Barra','Pisco, ginger ale y limón',16,14),
 ('michelada','Michelada','Barra','Cerveza, limón y sal',15,15),
 ('jarra','Jarra de cerveza','Barra','1.5 L bien helada',28,16),
 ('combo-duo','Combo Dúo marino','Combos','Ceviche clásico, chicharrón de pescado y chicha morada (jarra).',58,17),
 ('combo-familiar','Combo Familiar Teresita','Combos','Ceviche mixto, arroz con mariscos, jalea mixta y 2 chichas moradas.',125,18),
 ('combo-noche','Combo Noche de amigos','Combos','Leche de tigre, ceviche carretillero y jarra de cerveza.',68,19);
