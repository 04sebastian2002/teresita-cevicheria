-- Fotos que n8n publica en redes: Instagram necesita un enlace público de la imagen.
-- Lectura pública por URL; solo se sube con la clave secreta (desde n8n), nunca desde la web.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('publicaciones', 'publicaciones', true, 8388608, array['image/jpeg','image/png'])
on conflict (id) do nothing;
