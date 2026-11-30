# ROMEX — Carro Robot Agrícola de Mapa de Humedad y Riesgo de Plagas

Sistema completo para monitoreo ambiental en zonas de cultivo con un **carro robot 4WD basado en ESP32**, aplicación móvil **ROMEX** en Flutter y backend **Hono + PostgreSQL**.

El carro recorre la parcela por tramos esquivando obstáculos, mide humedad y temperatura del aire con un **DHT11**, y la app dibuja en tiempo real un mapa de calor de **humedad**, **temperatura** y **probabilidad estimada de plagas**.

```
ESP32 (carro) ──HTTP/JSON──▶ App ROMEX (Flutter) ──HTTP/JSON──▶ Backend Hono ──▶ PostgreSQL
  WiFi AP 192.168.4.1              │                                              (Docker)
                                   └─ guardado local + cola de sincronización + CSV
```

---

## Estructura del repositorio

- `hardware/esp32.ino` — Firmware del ESP32 DevKit (WiFi en modo AP `CarritoHumedad`, servidor HTTP/JSON, máquina de estados sin `delay()`, posición estimada y búfer circular de 500 lecturas).
- `app/` — App móvil **ROMEX** en Flutter (Material 3, tema claro/oscuro, onboarding, sesión con `.env`, navegación inferior de 5 pestañas: **Mapa**, **Plagas**, **Control**, **Historial** y **Perfil**).
- `backend/` — API REST en Hono + TypeScript estricto + PostgreSQL (cuentas con bcrypt/JWT y recorridos/lecturas idempotentes por usuario).
- `tools/mock-server/` — Servidor HTTP simulado del carro en Node/TypeScript (cero dependencias) para probar la app sin encender el ESP32.
- `docker-compose.yml` — Contenedor `postgres:16-alpine` en `127.0.0.1:5433`.

---

## Hardware (ESP32 DevKit 30 pines)

| Componente | Detalle / Pines |
| --- | --- |
| **Microcontrolador** | ESP32 DevKit (ESP-WROOM-32, USB-C) |
| **Motores 4WD + L298N** | `IN1=32`, `IN2=33` (izq.), `IN3=25`, `IN4=26` (der.), PWM 5 kHz 8 bits; `ENA`/`ENB` con jumper |
| **HC-SR04 (obstáculos)** | `TRIG=18`, `ECHO=19` con divisor de voltaje `1 kΩ + 2 kΩ` (5 V → 3.3 V) |
| **DHT11 (humedad/temp)** | `DATA=21` con pull-up de `10 kΩ` a `3V3` |
| **Alimentación** | 2× 18650 en serie → L298N (`12V`/`GND`) + buck `LM2596` ajustado a `5.0 V` hacia `VIN` del ESP32 (**nunca conectar USB y buck al mismo tiempo**) |

---

## 1. Base de datos y Backend (`backend/`)

```bash
# 1. Copia .env.example como .env en la raíz y cambia las claves
cp .env.example .env

# 2. Levanta PostgreSQL (puerto 5433)
docker compose up -d

# 3. Inicia el backend Hono (puerto 3000)
cd backend
npm install
npm run dev
```

Pruebas del backend: `cd backend && npm test`.

---

## 2. App móvil ROMEX (`app/`)

```bash
# 1. Configura la IP local de tu PC donde corre el backend
cp app/.env.example app/.env
# Edita app/.env -> BACKEND_URL=http://<IP_DE_TU_PC>:3000

# 2. Ejecuta la app
cd app
flutter pub get
flutter run
```

Verificación: `cd app && flutter analyze && flutter test`.

### Pantallas principales
- **Onboarding:** portada visual ROMEX, escaneo/conexión WiFi a `CarritoHumedad`, aviso de estimación de plagas y tamaño de parcela con plantillas rápidas.
- **Mapa:** cuadrícula interactiva con capas **Humedad**, **Temp.** y **Plagas**, zoom táctil, trayectoria suave y marcador animado del robot.
- **Plagas:** barra proporcional de riesgo, contadores tocables para saltar a celdas críticas, medidor circular y recomendaciones desplegables.
- **Control:** mini-mapa radar en vivo, selector **Automático / Manual**, cruceta con vibración háptica y alerta de obstáculo cercano.
- **Historial:** guardado local automático, sincronización idempotente por lotes hacia el backend y exportación a **CSV**.
- **Perfil:** cuenta, edición de IP del carro y tamaño de zona, sliders de calibración (`POST /config`) y selector de tema (**Sistema / Claro / Oscuro**).

---

## 3. Probar sin hardware (`tools/mock-server/`)

```bash
cd tools/mock-server
npm start
```

Escucha en `http://0.0.0.0:8080`. En la app ve a **Perfil → Carro**, escribe `<IP_DE_TU_PC>:8080` (o `10.0.2.2:8080` en emulador Android) y toca **Conectar carro**.

Pruebas del simulador: `cd tools/mock-server && npm test`.

---

## 4. Reglas del analizador de plagas (estimación de apoyo)

Implementado como función pura en `app/lib/logica/riesgo_plaga.dart` calculando siempre sobre **promedios por celda** (marca *"Pocas lecturas"* si hay `< 3`):

| Condición climática | Rango | Plagas más probables |
| --- | --- | --- |
| **Cálido y seco** | `≥ 25 °C`, `HR < 55 %` | Araña roja, mosca blanca, trips, pulgones |
| **Templado y húmedo** | `18–25 °C`, `HR ≥ 65 %` | Mildiu, cenicilla (oídio), botrytis, roya |
| **Cálido y húmedo** | `> 25 °C`, `HR ≥ 65 %` | Riesgo mixto: botrytis/mildiu + mosca blanca/pulgones |
| **Cálido, humedad moderada** | `> 25 °C`, `HR 55–64 %` | Mosca blanca, pulgones, trips |
| **Frío y húmedo** | `< 18 °C`, `HR ≥ 65 %` | Babosas, pudrición de raíz (si `HR < 65 %`: estrés térmico) |
| **Templado y seco** | `18–25 °C`, `HR < 45 %` | Trips y araña roja (preventivo) |
| **Óptimo** | `18–25 °C`, `HR 45–64 %` | Riesgo mínimo |

Niveles: `BAJO < 35`, `MODERADO < 65`, `ALTO < 85`, `CRÍTICO ≥ 85`.  
*Nota: es una estimación de apoyo basada en humedad y temperatura del aire, no un diagnóstico agronómico.*
