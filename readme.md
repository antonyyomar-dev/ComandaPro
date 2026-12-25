# Puesta en marcha

Orden del SQL en un proyecto nuevo: `base-de-datos.sql`, autorizar al dueño (paso 4) y luego `actualizacion-2.sql`, `actualizacion-3.sql`, `actualizacion-4.sql`, `actualizacion-5.sql` y `actualizacion-6.sql`. Cada uno se ejecuta una sola vez.

Roles: `admin` (todo), `mozo` (confirma y anula) y `cocina` (imprime). En la PC de cocina entra con el usuario de cocina.

## 1. Base de datos
1. Crea un proyecto en https://supabase.com.
2. En **SQL Editor**, edita al final de `base-de-datos.sql` la carta y el número de mesas, pega todo y ejecútalo.
3. En **Authentication > Users**, crea el usuario del personal (correo y contraseña).
4. En **SQL Editor**, autorízalo (cambia el correo):

       insert into personal select id from auth.users where email = 'mozo@ejemplo.com';

5. En la configuración de Authentication, desactiva el registro de nuevos usuarios.

## 2. Conectar la web
En `web/config.js` pon la URL del proyecto y la clave pública (anon o publishable).

## 3. Publicar
Sube la carpeta `web` a un hosting estático (por ejemplo, arrástrala a https://app.netlify.com/drop, con una cuenta para que el sitio se quede).

## 4. Mesas y QR
Entra a `tudominio/panel.html` y toca **Mesas y QR**. **Simular cliente** abre la carta de esa mesa. **Imprimir QR** saca los 10 códigos, ya desde el sitio publicado (desactiva antes `--kiosk-printing` o imprime desde otra PC).

## 5. PC de cocina
1. Pon la impresora térmica como predeterminada y ajusta el papel a 80 mm.
2. Cierra Chrome por completo y ábrelo con un acceso directo que termine en `--kiosk-printing`.
3. Entra al panel y marca **Esta PC imprime en cocina** (solo en esa PC).
4. Deja la ventana abierta y visible, sin que la PC se suspenda.

## Antes de abrir al público
- Haz un pedido desde un celular, confírmalo y revisa el ticket.
- Apaga la impresora y prueba **Reimprimir**: "impreso" significa que se mandó a imprimir, no que salió el papel.
- El plan gratuito de Supabase pausa proyectos sin actividad por varios días.
- Ten papel y lapicero como respaldo si se cae el internet.
