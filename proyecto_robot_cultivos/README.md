# Proyecto Robot Agrícola ESP32-S3 · Detector de Plagas en Cultivos

Sistema completo para monitoreo ambiental en zonas de cultivo, visualización de cámara en Base64, análisis de probabilidad de plagas por temperatura y humedad, y control de desplazamiento por metros (`5m adelante`, `2m derecha`).

## Hardware detectado en tus fotos y esquemático
- **Microcontrolador**: Freenove ESP32-S3 WROOM N16R8 CAM (cámara `OV3660`, Wi-Fi + **Bluetooth Low Energy BLE 5.0**).
- **Sensor de temperatura y humedad**: `DHT11` en `GPIO 47`.
- **Sensor de proximidad**: `HC-SR04` (`TRIG` en `GPIO 14`, `ECHO` con divisor de voltaje en `GPIO 21`).
- **Controlador de motores**: Puente H `L298N` (`IN1=1`, `IN2=2`, `IN3=42`, `IN4=41`) con chasis 4WD y reductor `LM2596` ajustado a `5.0 V`.

> **Nota técnica importante sobre Bluetooth en ESP32-S3:**  
> El chip **ESP32-S3 solo soporta Bluetooth Low Energy (BLE)**, no Bluetooth Clásico (SPP). Por eso la app en Flutter utiliza `flutter_blue_plus` (BLE) y también incluye un **modo Bluetooth Simulado** conectado directamente al backend HonoJS para que puedas probar todo sin el robot conectado todavía.

---

## Estructura del proyecto

- `backend_hono/` — Backend en **HonoJS** + Base de datos JSON (`data/simulacion.json` y `data/db.json`) con 8 escenarios simulados reales en Base64, análisis de plagas y API REST.
- `app_flutter/` — Aplicación móvil en **Flutter** con:
  - **Cultivo**: Visor de cámara Base64, métricas de DHT11 (temperatura/humedad) y HC-SR04 (proximidad), y detector de probabilidad de plagas.
  - **Mover**: Planificador visual de rutas por metros (ej. `5m adelante + 2m derecha`) con mapa 2D, entrada de texto natural y paro de emergencia.
  - **Simulador**: Los 8 escenarios JSON con imágenes simuladas distintas, auto-simulación cada 4 s y sliders manuales para enviar `POST /api/telemetria`.
  - **Conexión**: Selector entre **Bluetooth Simulado (HonoJS)** y **BLE Real (ESP32-S3)** + consola de tramas TX/RX.
- `firmware_esp32s3/` — Sketch base `robot_cultivos_esp32s3.ino` listo para subir a la placa Freenove ESP32-S3 con tus pines exactos.

---

## 1. Cómo iniciar el Backend (HonoJS)

Requiere **Node.js 18+** o **Bun** (actualmente no detectados en esta PC).

Con **Bun** (como comentaste que usaste antes):
```bash
cd backend_hono
bun install
bun run src/index.ts
```

Con **Node.js**:
```bash
cd backend_hono
npm install
npm run dev
```

El servidor quedará escuchando en `http://0.0.0.0:3000`.

### Endpoints principales
- `POST /api/telemetria` — Endpoint para que el robot (o simulador) mande JSON:
  ```json
  {
    "humedad": 32.0,
    "temperatura": 33.2,
    "sensor_proximidad": 74.0,
    "camara": "<imagen_en_base64>",
    "zona": "Zona B - Invernadero Sur"
  }
  ```
- `GET /api/telemetria/actual` — Última lectura con análisis de plagas calculado.
- `GET /api/simulacion/escenarios` — Devuelve los 8 escenarios distintos de `data/simulacion.json`.
- `POST /api/simulacion/emitir` — Simula un `POST` del robot usando el siguiente escenario (o un `escenarioId`).
- `POST /api/simulacion/auto` — Activa/desactiva simulación automática (`{ "activo": true, "intervaloMs": 4000 }`).
- `GET /api/bluetooth/paquete-simulado` y `POST /api/bluetooth/ingesta` — Simulación e ingesta de paquetes recibidos por Bluetooth.
- `POST /api/comandos/ruta` — Recibe rutas como `[{ "direccion": "adelante", "metros": 5 }, { "direccion": "derecha", "metros": 2 }]` y genera la trama `FWD:5.00;RIGHT:2.00`.

---

## 2. Cómo iniciar la App móvil (Flutter)

Requiere **Flutter SDK** instalado.

```bash
cd app_flutter
flutter create --org com.escuela.agrobot .
flutter pub get
flutter run
```

> **Importante:** Al ejecutar `flutter create --org com.escuela.agrobot .`, **no** uses `--overwrite` para conservar `pubspec.yaml` y `lib/`. Luego agrega los permisos Bluetooth/Internet indicados en `app_flutter/CONFIGURACION_ANDROID_IOS.md`.

### Conexión desde teléfono físico vs emulador
- **Emulador Android**: Usa `http://10.0.2.2:3000` (ya viene por defecto).
- **Teléfono físico por Wi-Fi**: Abre la pestaña **Conexión** en la app y coloca la IP local de tu computadora (ejemplo `http://192.168.1.50:3000`, obtenida con `ipconfig` en Windows).

---

## 3. Reglas del analizador de plagas (Temperatura + Humedad)

| Condición climática | Rango | Plagas más probables |
|---|---|---|
| **Cálido y seco** | `25 °C - 35 °C+`, Humedad `< 55%` | Araña roja, Mosca blanca, Trips, Pulgones |
| **Templado + Alta humedad** | `18 °C - 25 °C`, Humedad `>= 65%` | Mildiu, Cenicilla (oídio), Roya, Botrytis (moho gris) |
| **Cálido y húmedo** | `> 25 °C`, Humedad `>= 65%` | Riesgo mixto crítico: Botrytis/Mildiu + Mosca blanca/Pulgones |
| **Frío / Cambios bruscos** | `< 18 °C` (con humedad `>= 65%`) | Estrés térmico, Enfermedades radiculares, Babosas y caracoles |
| **Óptimo** | `18 °C - 25 °C`, `45% - 64%` | Riesgo mínimo (monitoreo rutinario) |
