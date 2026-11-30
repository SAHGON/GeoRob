# ROMEX — Servidor simulado del carro (`tools/mock-server`)

Simula la API HTTP del ESP32 (`CarritoHumedad`) definida en `Claude.md` para probar la app Flutter sin encender el hardware.

## Cómo ejecutarlo

```bash
cd tools/mock-server
npm start
```

Escucha por defecto en `http://0.0.0.0:8080` (puedes cambiarlo con `MOCK_PORT=8081 npm start`).

## Cómo conectar la app ROMEX

- **Emulador Android:** en **Perfil → Carro**, escribe `10.0.2.2:8080` y toca **Conectar carro**.
- **Teléfono físico (misma red WiFi):** escribe `<IP_DE_TU_PC>:8080` y toca **Conectar carro**.

## Pruebas

```bash
npm test
```
