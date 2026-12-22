# Publicar en redes desde Telegram (n8n)

Mandas **una foto con su texto** a un bot de Telegram y n8n la publica en **Facebook e Instagram** a la vez. El bot te responde qué salió bien.

```
Foto + texto al bot de Telegram
  → n8n revisa que seas tú (solo tu chat puede publicar)
  → descarga la foto y arma el texto (+ enlace de pedidos y hashtags)
  → sube la foto a Supabase (Instagram necesita un enlace público)
  → publica en Facebook
  → publica en Instagram
  → el bot te responde: ✅ Facebook / ✅ Instagram
```

Archivo para importar en n8n: `n8n-publicar-redes.json`

> **Nunca** pegues claves o tokens en el código, en un chat ni en GitHub. Van solo en las **credenciales** de n8n. Si alguna se filtra, genérala de nuevo.

---

## Paso 1 · Crear el bot de Telegram (5 min)

1. En Telegram, busca **@BotFather** y escríbele `/newbot`.
2. Ponle un nombre (ej. `Teresita Publicaciones`) y un usuario que termine en `bot` (ej. `teresita_publica_bot`).
3. BotFather te da un **token** (algo como `123456:ABC...`). Guárdalo.

## Paso 2 · Token de Meta para Facebook e Instagram (15 min)

Requisito: Instagram **profesional** y **vinculado a la página de Facebook** (en Instagram: Configuración → Centro de cuentas).

1. Entra a **developers.facebook.com** → **Mis apps** → **Crear app**. Elige el caso de uso para administrar páginas/negocio y créala.
2. Abre el **Explorador de la API Graph**: developers.facebook.com/tools/explorer
   - Arriba a la derecha elige **tu app**.
   - En **Permisos** agrega: `pages_show_list`, `pages_read_engagement`, `pages_manage_posts`, `instagram_basic`, `instagram_content_publish`, `business_management`.
   - Presiona **Generate Access Token** y acepta con tu cuenta (la que administra la página).
3. Haz que el token dure más: abre el **Depurador de tokens** (developers.facebook.com/tools/debug/accesstoken), pega el token y presiona **Extend Access Token**. Copia el token largo.
4. Vuelve al Explorador, pega el token largo y consulta:
   ```
   me/accounts?fields=id,name,access_token,instagram_business_account
   ```
   De la respuesta, en la página **Teresita**, copia:
   - `id` → es el **FB_PAGE_ID**
   - `instagram_business_account.id` → es el **IG_USER_ID**
   - `access_token` → es el **token de la página** (este es el que usa n8n)

La app puede quedarse en modo desarrollo: para publicar en **tus propias** páginas no hace falta revisión de Meta.

## Paso 3 · Clave secreta de Supabase (2 min)

En **supabase.com** → proyecto **cevicheria-teresita** → **Project Settings** → **API Keys** → **Secret keys** → copia (o crea) la clave `sb_secret_...`.

Ya dejé creado el espacio **publicaciones** en Supabase: las fotos se pueden ver por enlace, pero solo n8n puede subirlas.

## Paso 4 · Importar el flujo en n8n

1. En n8n: **Create workflow** → menú **⋯** (arriba a la derecha) → **Import from File** → elige `n8n-publicar-redes.json`.
2. Crea las 3 credenciales (n8n te las pide al abrir los nodos con aviso rojo):
   | Credencial | Tipo en n8n | Qué poner |
   |---|---|---|
   | **Bot de Telegram Teresita** | Telegram API | Access Token = token de BotFather |
   | **Meta - token de la página** | Header Auth | Name = `Authorization` · Value = `Bearer ` + token de la página |
   | **Supabase - clave secreta** | Header Auth | Name = `apikey` · Value = tu clave `sb_secret_...` |
3. Presiona **Save** y activa el flujo (interruptor **Active**).

## Paso 5 · Rellenar la Configuración

1. Escríbele cualquier cosa a tu bot. Te responderá **"Tu chat id es 123456789"**.
2. Abre el nodo **Configuración** y reemplaza:
   - `CHAT_PERMITIDO` → tu chat id (así nadie más puede publicar con el bot)
   - `FB_PAGE_ID` y `IG_USER_ID` → los del Paso 2
3. Guarda.

## Paso 6 · ¡Probar!

Manda al bot una **foto** con la descripción, por ejemplo:

> 🐟 Hoy: Ceviche mixto a S/ 35. ¡Recién hecho!

En unos 15 segundos sale en Facebook e Instagram, y el bot te responde con el resultado. Al texto se le agrega solo el enlace para pedir y los hashtags (puedes cambiarlos en **Configuración → PIE**).

---

## Si algo falla

- El bot responde con el error de cada red. Los más comunes:
  - **Token vencido o sin permisos** → repite el Paso 2 y actualiza la credencial de Meta.
  - **Instagram no encuentra la imagen** → revisa la credencial de Supabase (Paso 3).
  - **Versión de la API** → si Meta avisa que `v23.0` ya no sirve, cambia `GRAPH_VERSION` en Configuración por la versión actual.
- En n8n, la pestaña **Executions** muestra cada intento paso por paso.

## Lo que sigue

- **TikTok:** TikTok tiene que aprobar la app antes de permitir publicar. Mientras tanto, súbelo con Metricool o a mano.
- **WhatsApp (carta del día):** se conecta cuando definan el número del bot.
- **Texto con IA (opcional):** un paso que escribe el texto con emojis a partir de 3 palabras.
