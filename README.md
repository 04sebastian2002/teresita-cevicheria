# Teresita Cevichería – Restobar

Web de pedidos y panel de comandas de **Teresita Cevichería – Restobar**.

- `index.html`: la web para clientes. Muestra la carta, los combos y la barra, y permite pedir **delivery**, **recojo en local** o **reservar mesa**. Al enviar, el cliente recibe un código (por ejemplo `T-0001`) para seguir su pedido.
- `cocina.html`: el panel de comandas para la PC del restaurante. Pide correo y contraseña del personal. Los pedidos llegan en tiempo real con sonido y se pasan por **Nuevos → En cocina → Listos → En camino → Entregado**. Cada pedido se puede imprimir como ticket de 80 mm.
- `supabase/migrations/`: la base de datos (tablas `platos`, `pedidos` y `personal`, y las funciones `crear_pedido` y `estado_pedido`).

## Cómo funciona

```
Cliente (celular)  ──►  Supabase (base de datos)  ──►  Panel de comandas (PC del local)
web index.html          guarda el pedido y calcula      cocina.html, en tiempo real
                        el total con los precios
                        de la tabla platos
```

- Los clientes **solo pueden crear** pedidos (con la función `crear_pedido`) y consultar su estado con código y celular. No pueden ver los pedidos de otros.
- Solo las cuentas cuyo correo está en la tabla `personal` pueden ver y mover pedidos en el panel.
- La clave que aparece en el código (`sb_publishable_…`) es pública por diseño. La seguridad la dan las reglas de la base de datos (RLS).

## Agregar a alguien del personal

1. En supabase.com, entra al proyecto **cevicheria-teresita** → **Authentication** → **Users** → **Add user** → **Create new user**. Pon el correo y una contraseña y marca **Auto Confirm User**.
2. En **SQL Editor**, ejecuta (con el correo real):

```sql
insert into public.personal (email, nombre) values ('correo@ejemplo.com', 'Nombre');
```

## Cambiar precios o platos

En Supabase, **Table Editor** → tabla `platos`: cambia `precio`, o pon `activo` en `false` para que ya no se pueda pedir ese plato. Si cambias un precio, cámbialo también en `index.html` para que el cliente vea lo mismo que se le cobrará.

## Pendiente

Los precios, la dirección, el horario y el número de WhatsApp (`51999555123`) son de ejemplo.

## Pedidos desde la mesa

- Cada mesa tiene su propio QR: abre `qr-mesas.html`, escribe cuántas mesas hay y presiona **Imprimir** (4 por hoja A4).
- El QR de la mesa abre la web con `?mesa=N`: la carta muestra "Mesa N", el pedido no pide dirección y el celular es opcional.
- En el panel de cocina el pedido aparece con **MESA N** en grande y el botón final es **Servido en la mesa**.
- Si cambias la dirección de la web (por ejemplo, a un dominio propio), hay que volver a generar los QR.

## Fotos de los platos

Guarda cada foto como `img/platos/<id>.webp` (por ejemplo `img/platos/mixto.webp`) y agrega el id en `FOTOS` dentro de `index.html`.
