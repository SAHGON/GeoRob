# Carrito de mapa de humedad (ESP32 + app móvil)

## Objetivo

Carro robot 4WD que recorre una zona controlada de agricultura, se detiene cada cierto tramo, mide humedad y temperatura, y envía los datos por WiFi a una app móvil. La app dibuja un mapa de humedad de la zona y estima la probabilidad de plaga a partir de esas lecturas.

## Hardware (ya armado y probado)

- **Microcontrolador:** ESP32 DevKit de 30 pines (módulo ESP-WROOM-32, USB-C). Sin cámara.
- **Motores:** chasis 4WD con 4 motores amarillos TT, driver L298N (ENA y ENB con jumper, siempre a 5 V).
- **Sensores:** HC-SR04 (distancia) y DHT11 (humedad y temperatura).
- **Alimentación:** 2 celdas 18650 en serie (~7.4–8.4 V) → interruptor → bornes 12V/GND del L298N y entrada de un buck LM2596 ajustado a 5.0 V. El buck alimenta el ESP32 por VIN (solo en el prototipo final, nunca junto con USB).
- **Lógica del L298N:** con el jumper 5V-EN puesto (su regulador interno). El borne +5V del L298N queda vacío.
- **Tierra común:** GND del ESP32 unido al OUT− del buck (y por la batería al GND del L298N).
- **Capacitores:** 2 cerámicos de ~0.2 µF por lado de motores, en los bornes OUT1/OUT2 y OUT3/OUT4.

## Pines del ESP32 (no cambiar)

| Función                         | GPIO                                                 |
| ------------------------------- | ---------------------------------------------------- |
| IN1 (L298N, motores izquierdos) | 32                                                   |
| IN2                             | 33                                                   |
| IN3 (motores derechos)          | 25                                                   |
| IN4                             | 26                                                   |
| TRIG (HC-SR04)                  | 18                                                   |
| ECHO (HC-SR04)                  | 19, con divisor de voltaje 1 kΩ + 2 kΩ (5 V → 3.3 V) |
| DATA (DHT11)                    | 21, con pull-up de 10 kΩ a 3V3                       |

Evitar los GPIO 0, 2, 5, 12, 15 (arranque), 1 y 3 (USB serie) y 6–11 (flash).

## Reglas eléctricas que el código y los cambios no deben romper

- Nunca meter 5 V a un GPIO; el ECHO siempre pasa por el divisor.
- Nunca conectar USB y el buck al ESP32 al mismo tiempo.
- Los motores se controlan con PWM en los pines IN (frecuencia 5 kHz, 8 bits). ENA/ENB no se cablean al ESP32.
- La lectura del DHT11 necesita al menos 2 s entre lecturas.

## Firmware actual

Fuente de verdad: `hardware/esp32.ino` (credenciales en `hardware/secrets.h`, plantilla en `hardware/secrets.example.h`). Arduino IDE pide que el `.ino` esté en una carpeta con su mismo nombre; al abrirlo ofrece moverlo a `hardware/esp32/`.

Comportamiento que ya funciona:

1. Avanza un tramo (`TRAMO_MS`), revisando el HC-SR04 cada ~50 ms.
2. Si hay obstáculo a menos de `DIST_STOP` (18 cm, 2 de 3 lecturas), retrocede, gira y sigue.
3. Se detiene, espera `REPOSO_MS` y lee el DHT11.

Ya implementado y probado en la placa: WiFi en modo AP (hotspot opcional), mDNS `carrito.local`, servidor HTTP con todos los endpoints del contrato, `boot_id`, posición estimada y búfer circular de 500 lecturas. El `loop()` ya no usa `delay()`: el modo auto es una máquina de estados con los mismos tiempos de antes. Modo manual: `adelante`/`atras` avanzan `PASO_MS` y paran solos; `izq`/`der` giran 90° (`GIRO_MS`). Cualquier orden de `/cmd` pasa el carro a manual. Solo se guardan lecturas en modo auto (al final de cada tramo).

Ajustes en constantes: `INV_IZQ`, `INV_DER` (sentido de giro), `VEL` (% PWM), `DIST_STOP`, `TRAMO_MS`, `RETRO_MS`, `GIRO_MS`, `REPOSO_MS`, `CM_POR_SEG`, `PASO_MS`, `ARRANCAR_EN_AUTO`. `VEL`, `DIST_STOP` y `TRAMO_MS` también cambian por `/config` (se pierden al reiniciar).
Compilar con Arduino IDE (placa **ESP32 Dev Module**, core esp32 4.0.0) o con el `arduino-cli` del IDE, copiando el sketch a una carpeta `esp32/`. Bibliotecas: _DHT sensor library_ y _Adafruit Unified Sensor_. El usuario sube el firmware a la placa a mano.

## Arquitectura

```
ESP32 (carro) ──HTTP/JSON──▶ App Flutter ──HTTP/JSON──▶ Backend Hono ──▶ PostgreSQL
                                  │                     (Docker Compose)
                                  └─ copia local de lecturas (cola de sincronización)
```

### Red

- **Modo principal: red propia del carro (modo AP).** El ESP32 crea la red `CarritoHumedad` (clave `carrito123`, IP fija `192.168.4.1`) y el teléfono se conecta a ella. Decidido porque el hotspot del teléfono del usuario (POCO M7 Pro 5G) no ofrece 2.4 GHz y el ESP32 solo usa 2.4 GHz.
- Con el teléfono en la red del carro, Android sigue usando los **datos móviles** para internet: la app habla con `192.168.4.1` por WiFi y puede sincronizar con el backend por datos móviles. Si Android desconecta la red por "sin internet", elegir "mantener conexión".
- El firmware arranca directo en AP (`USAR_HOTSPOT = false`). **Opcional (otro teléfono o router de 2.4 GHz):** con `USAR_HOTSPOT = true` y `hardware/secrets.h` (plantilla `secrets.example.h`, en `.gitignore`) el ESP32 intenta unirse como cliente durante 15 s; la IP la imprime por serie (también `carrito.local` por mDNS). Si falla, imprime el motivo y las redes visibles, y cae al modo AP.
- Bluetooth descartado: duplicaría el trabajo (firmware + app BLE) sin ventaja sobre el modo AP.
- La app consulta `/state` cada ~500 ms.

### Flujo de los datos

1. El ESP32 guarda cada lectura en un búfer en RAM (circular, ~500 lecturas) con su posición estimada.
2. La app pide `/readings?desde=<último id>` y guarda las lecturas en el teléfono (SQLite) dentro del **recorrido** activo.
3. La app sube las lecturas pendientes al backend en lotes. Si no hay conexión, quedan en cola y se reintentan después. Nunca se borra una lectura local hasta que el backend confirma.
4. La subida debe ser **idempotente**: cada lectura se identifica por `(recorrido_uuid, id_local)` y el backend ignora duplicados (`ON CONFLICT DO NOTHING`).
5. El ESP32 reinicia sus ids al encenderse: la app crea un recorrido nuevo cuando detecta que el `boot_id` de `/state` cambió.

### Posición

Estimada por tiempo (sin encoders): el firmware suma `CM_POR_SEG * tiempo` en la dirección actual (rumbo 0/90/180/270°). Es una estimación en cm, no una medida exacta; el error crece con cada giro.

### Notas de Flutter para HTTP

- Android bloquea HTTP sin cifrar por defecto: habilitar `android:usesCleartextTraffic="true"` (o un `network_security_config`) en `AndroidManifest.xml`; en iOS, `NSAllowsLocalNetworking` en `Info.plist`.
- Desde el emulador de Android, el PC se alcanza en `10.0.2.2`, no en `localhost`.
- Comandos: `flutter run`, `flutter test`, `flutter analyze` (desde `app/`).

## Contrato de la API del carro (el firmware y el servidor simulado deben cumplirlo)

- `GET /state` →
  `{ "ts": 123456, "boot_id": "a1b2c3d4", "modo": "auto|manual|parado", "pos": {"x": 120, "y": 40}, "rumbo": 90, "humedad": 61, "temp": 19, "distancia": 87.5, "obstaculo": false }`
  (`boot_id`: valor aleatorio generado en cada arranque.)
- `GET /readings?desde=<id>` → `[ { "id": 1, "ts": 123456, "x": 120, "y": 40, "humedad": 61, "temp": 19 } ]`
- `POST /cmd` con `{ "cmd": "adelante|atras|izq|der|parar" }`
- `POST /mode` con `{ "modo": "auto|manual" }`
- `POST /config` con `{ "vel": 55, "distStop": 18, "tramoMs": 3000 }`
- Errores: JSON `{ "error": "mensaje" }` con código HTTP adecuado. Activar CORS en el firmware.

## Backend (Hono + PostgreSQL) — `backend/`

Hono + `@hono/node-server`, driver `postgres` (v4), `bcryptjs`, `zod` (v4); TypeScript estricto ejecutado con `tsx`. Referencia (no copiar tal cual): `proyecto_robot_cultivos/backend_hono`, que usaba `db.json`.
Solo almacena y consulta datos crudos; **no calcula el riesgo** (eso lo hace la app, para que funcione sin conexión).

- Comandos (desde `backend/`, leen `../.env`): `npm run dev` (recarga sola), `npm start`, `npm run migrar`, `npm run typecheck`, `npm test` (usa la base `carrito_humedad_test`, que crea sola; requiere `docker compose up -d`).
- Escucha en `0.0.0.0:3000`; desde el teléfono: `http://<IP de la PC>:3000` (misma red WiFi). firewalld (zona FedoraWorkstation) ya permite 1025-65535.
- Al arrancar aplica las migraciones pendientes de `backend/migraciones/*.sql` (tabla `migraciones`).
- Cuentas: correo + contraseña; cada usuario **solo ve sus recorridos**. Contraseñas con bcrypt; sesión con JWT HS256 (30 días) firmado con `JWT_SECRETO` de `.env`. El login no revela si un correo existe (mismo mensaje y tiempo).

Endpoints (errores siempre `{ "error": "mensaje" }`):

- `GET /api/salud` → `{ "ok": true, "db": true }`
- `POST /api/auth/registro` con `{ "email", "nombre", "clave" (≥ 8) }` → 201 `{ "token", "usuario": { "id", "email", "nombre" } }`; 409 si el correo ya existe.
- `POST /api/auth/login` con `{ "email", "clave" }` → `{ "token", "usuario" }`; 401 si no coincide.
- `GET /api/auth/yo` (con sesión) → `{ "usuario" }`
- Con `Authorization: Bearer <token>`:
  - `POST /api/recorridos` con `{ "uuid", "nombre"?, "inicio" (ISO 8601 con zona) }` → 201 nuevo, 200 si ya era del usuario, 409 si el uuid es de otro.
  - `GET /api/recorridos` → `{ "recorridos": [ { "uuid", "nombre", "inicio", "lecturas" } ] }`
  - `POST /api/recorridos/:uuid/lecturas` con `[ { "id_local", "ts_carro", "fecha", "x", "y", "humedad"|null, "temp"|null } ]` (máx. 1000) → `{ "insertadas", "duplicadas" }`
  - `GET /api/recorridos/:uuid/lecturas` → `{ "lecturas": [...] }` (orden por `id_local`)
  - Recorrido ajeno o inexistente → 404.

Tablas: `usuarios (id, email único en minúsculas, nombre, hash_clave, creado_en)`, `recorridos (uuid PK, usuario_id FK, nombre, inicio, creado_en)`, `lecturas (id, recorrido_uuid FK, id_local, ts_carro, fecha, x, y, humedad, temp, UNIQUE(recorrido_uuid, id_local))`.

### Docker Compose (`docker-compose.yml` en la raíz)

- Solo tiene `postgres` (`postgres:16-alpine`, contenedor `carrito-postgres`) con volumen `datos_postgres`, healthcheck y zona horaria `America/Mexico_City`. El backend se agregará como servicio después.
- Puerto publicado **solo en 127.0.0.1** y por defecto el **5433** (el 5432 lo ocupa `agora_postgres`, de otro proyecto del usuario: no tocarlo).
- Credenciales en `.env` (en `.gitignore`); plantilla `.env.example`.
- Comandos: `docker compose up -d`, `docker compose ps`, `docker compose exec postgres psql -U carrito -d carrito_humedad`.
- `docker compose down` conserva los datos; `docker compose down -v` **borra** la base (pedir confirmación antes de usarlo).

## App móvil: ROMEX (`app/`)

0. **Onboarding (solo la primera vez):** portada visual **ROMEX** → conectar a la red del carro (lista de redes cercanas con `wifi_scan`, el carro destacado arriba; al tocarla se conecta con `wifi_iot` usando la clave del carro y `forceWifiUsage(true)` para que el tráfico de la app vaya por esa red; luego prueba `GET /` sola. En iOS no se pueden listar redes: instrucciones manuales. Todo el paso es opcional) → aviso de plagas (obligatorio aceptar) → tamaño de la zona con plantillas rápidas (ancho/largo en m, columnas/filas). Se guarda en `shared_preferences`; se puede repetir desde **Perfil**.
0. **Sesión (después del onboarding):** iniciar sesión o crear cuenta (correo y contraseña) o **continuar sin cuenta** (los datos quedan en el teléfono; no se vuelve a preguntar). La URL del backend se lee desde `app/.env` (`BACKEND_URL`, con `flutter_dotenv`, sin pedir IP al usuario). Token en `flutter_secure_storage`. Antes de hablar con el backend la app suelta la red del carro (`usarRedDelCarro(false)`).
1. **Mapa (tab 1):** lectura actual (humedad, temperatura, distancia, modo), botón Conectar carro / Modo demo, cuadrícula configurable con capas **Humedad** (ocre→verde→azul), **Temp.** y **Plagas**, zoom táctil (`InteractiveViewer`), trayectoria suave sin cruces y marcador animado del robot. Tocar una celda muestra promedio, lecturas y riesgo.
2. **Plagas (tab 2):** barra proporcional y contadores tocables por nivel de riesgo (saltan a la celda en el mapa), tarjeta con medidor circular animado, plagas probables, recomendaciones desplegables y referencia climática.
3. **Control (tab 3):** mini-mapa radar en vivo con posición, rumbo y rastro del carro (físico o simulado), selector Automático/Manual, cruceta táctil con respuesta háptica y alerta de obstáculo cercano.
4. **Historial (tab 4):** recorridos guardados localmente con badge de riesgo dominante y promedio climático, sincronización idempotente por lotes hacia el backend (`Sincronizar ahora`) y exportación a CSV al portapapeles.
5. **Perfil (tab 5):** cuenta, edición directa de IP del carro y tamaño de zona, sliders de calibración (`POST /config`: velocidad, distancia de parada y duración de tramo), selector de tema (**Sistema / Claro / Oscuro**) y botón repetir bienvenida.

Tema claro y oscuro (Material 3, persistido en `shared_preferences`). Ícono adaptativo y splash screen propios de **ROMEX** en Android. Textos de la interfaz en español.

## Riesgo de plaga (reglas del README, heurística NO validada)

Fuente de las reglas: `proyecto_robot_cultivos/backend_hono/src/pestAnalyzer.ts`. Portarlas a Dart en un solo archivo, `app/lib/logica/riesgo_plaga.dart`, como función pura con pruebas en `flutter test`.

| Condición | Rango | Plagas probables |
|---|---|---|
| Cálido y seco | ≥ 25 °C, HR < 55 % | Araña roja, mosca blanca, trips, pulgones |
| Templado y húmedo | 18–25 °C, HR ≥ 65 % | Mildiu, oídio, botrytis, roya |
| Cálido y húmedo | > 25 °C, HR ≥ 65 % | Riesgo mixto: botrytis/mildiu + mosca blanca/pulgones |
| Cálido, humedad moderada | > 25 °C, HR 55–64 % | Mosca blanca, pulgones, trips |
| Frío | < 18 °C | Con HR ≥ 65 %: babosas, pudrición de raíz. Si no: estrés térmico |
| Templado y seco | 18–25 °C, HR < 45 % | Trips y araña roja (preventivo) |
| Óptimo | 18–25 °C, HR 45–64 % | Riesgo mínimo |

Niveles: BAJO < 35, MODERADO < 65, ALTO < 85, CRÍTICO ≥ 85.

Reglas de uso:

- **Calcular con promedios, no con una sola lectura.** El DHT11 tiene ±5 % HR y ±2 °C, y los cortes de 55 % y 65 % caen dentro de ese error. Por celda, promediar sus lecturas; si tiene menos de 3, mostrar "pocas lecturas".
- No usar la distancia del HC-SR04 en el riesgo (en el original solo genera una alerta de proximidad).
- Los porcentajes son ilustrativos. Mostrar siempre la nota: "Estimación de apoyo, no es un diagnóstico".

## Estructura del repositorio

```
hardware/esp32.ino             (+ secrets.example.h)
app/                           (Flutter + Dart)
backend/                       (Hono + TypeScript + PostgreSQL)
tools/mock-server/             (Node + TypeScript, simula el carro con datos inventados)
docker-compose.yml
docs/
```

`proyecto_robot_cultivos/` es una **versión anterior** (ESP32-S3 con cámara, BLE, otros pines). No usarla como referencia de hardware ni de API; solo se conserva como referencia histórica.

## Cómo trabajar

- Hacer tareas pequeñas y probar cada una antes de seguir. Commits pequeños.
- Preguntar antes de añadir dependencias nuevas (paquetes de pub.dev o npm). Aprobadas: `http`, `shared_preferences`, `wifi_scan`, `wifi_iot`, `flutter_secure_storage` y `flutter_dotenv` en la app (Android pide permiso de ubicación precisa para listar redes); `hono`, `@hono/node-server`, `postgres`, `bcryptjs` y `zod` en el backend.
- App: Dart con null safety, `flutter analyze` sin avisos y `flutter test` en verde antes de cada commit.
- Backend y servidor simulado: TypeScript en modo estricto.
- Comentarios y textos en español.
- No subir secretos (`.env`, `secrets.h`).
- No modificar los pines ni la lógica de motores sin avisar. Si algo del hardware no está claro, preguntar en lugar de suponer.
- No se puede probar el hardware desde aquí: indicar al usuario qué subir y qué observar.

## Hoja de ruta

- [x] Servidor simulado en `tools/mock-server` según el contrato del carro (`npm test` en verde).
- [x] `riesgo_plaga.dart` portado desde `pestAnalyzer.ts`, con pruebas.
- [x] App: proyecto Flutter **ROMEX** en `app/` y onboarding visual con lista de redes WiFi.
- [x] App con mapa (capas humedad/temp/plagas, zoom, trayectoria), lectura, riesgo, controles con mini-mapa radar, pestañas inferiores y tema claro/oscuro.
- [x] Guardado local de lecturas y recorridos en la app (`Historial`).
- [x] Docker Compose con PostgreSQL.
- [x] Backend Hono conectado a PostgreSQL: cuentas (JWT) y recorridos/lecturas por usuario, con pruebas.
- [x] App: inicio de sesión / crear cuenta / continuar sin cuenta (leyendo `BACKEND_URL` desde `app/.env`).
- [x] Sincronización app → backend (cola, lotes, idempotente).
- [x] Firmware: WiFi en modo AP (hotspot opcional), servidor HTTP, `boot_id` y endpoints del contrato.
- [x] Posición estimada y búfer de lecturas (`/readings`).
- [x] Exportar lecturas a CSV desde la app.
- [ ] Descargar recorridos previos desde el backend (`GET /api/recorridos`) al iniciar sesión en otro dispositivo.
- [ ] Integración real en físico con el ESP32 y calibración (`CM_POR_SEG`, `GIRO_MS`).
