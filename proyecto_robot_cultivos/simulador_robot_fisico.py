"""
Simulador de Robot ESP32-S3 en Tiempo Real (sin necesidad de tener el carro físico).

Hace exactamente lo mismo que hará el ESP32-S3 por Wi-Fi:
1. Cada 4 segundos envía un POST real a /api/telemetria con:
   humedad, temperatura, sensor_proximidad, camara (Base64) y origen="robot_wifi".
2. Cada 1.5 segundos revisa GET /api/comandos?estado=pendiente para ejecutar las rutas
   que envíes desde el teléfono (ej. FWD:5.00;RIGHT:2.00) y marcarlas como completadas.
"""

import json
import random
import time
import urllib.error
import urllib.request
from pathlib import Path

BACKEND_URL = "http://127.0.0.1:3000"
SIM_FILE = Path(__file__).parent / "backend_hono" / "data" / "simulacion.json"


def http_json(method: str, path: str, body: dict | None = None) -> dict:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Content-Type": "application/json"} if body is not None else {}
    req = urllib.request.Request(f"{BACKEND_URL}{path}", data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=5) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main() -> None:
    escenarios = json.loads(SIM_FILE.read_text(encoding="utf-8"))["escenarios"]
    idx = 0
    ultimo_envio = 0.0

    print(f"[ROBOT VIRTUAL] Conectado a {BACKEND_URL}")
    print("[ROBOT VIRTUAL] Enviando POST /api/telemetria y escuchando comandos del teléfono...")
    print("[ROBOT VIRTUAL] Presiona Ctrl+C para detener.\n")

    while True:
        ahora = time.time()

        # 1. Revisar comandos enviados desde la pestaña Mover de tu teléfono
        try:
            res_cmd = http_json("GET", "/api/comandos?estado=pendiente")
            pendientes = res_cmd.get("data", [])
            for cmd in reversed(pendientes):
                cmd_id = cmd["id"]
                trama = cmd["comando_serial"]
                print(f"[CMD RECIBIDO DEL TELÉFONO] {trama} (id={cmd_id})")
                http_json("PATCH", f"/api/comandos/{cmd_id}/estado", {"estado": "en_ejecucion"})
                if trama == "STOP":
                    print("  -> ¡PARO DE EMERGENCIA ejecutado!")
                else:
                    for paso in cmd.get("pasos", []):
                        print(f"  -> Moviendo {paso['direccion']} {paso['metros']} m...")
                        time.sleep(0.5)
                http_json("PATCH", f"/api/comandos/{cmd_id}/estado", {"estado": "completado"})
                print(f"[CMD COMPLETADO] {trama}\n")
        except urllib.error.URLError as exc:
            print(f"[ERROR CONEXIÓN] ¿Está corriendo HonoJS? {exc}")
            time.sleep(2)
            continue

        # 2. Enviar POST de telemetría real cada 4 segundos (como lo hará el ESP32-S3)
        if ahora - ultimo_envio >= 4.0:
            ultimo_envio = ahora
            esc = escenarios[idx % len(escenarios)]
            idx += 1

            payload = {
                "humedad": round(max(10.0, min(98.0, esc["humedad"] + random.uniform(-1.0, 1.0))), 1),
                "temperatura": round(max(5.0, min(45.0, esc["temperatura"] + random.uniform(-0.5, 0.5))), 1),
                "sensor_proximidad": round(max(3.0, esc["sensor_proximidad"] + random.uniform(-2.0, 2.0)), 1),
                "camara": esc["camara"],
                "zona": f"{esc['zona']} (ESP32 Simulado)",
                "bateria": esc["bateria"],
                "origen": "robot_wifi",
            }
            resp = http_json("POST", "/api/telemetria", payload)
            analisis = resp["data"]["analisis"]
            print(
                f"[POST /api/telemetria] {payload['zona']} | "
                f"T={payload['temperatura']}°C H={payload['humedad']}% "
                f"Prox={payload['sensor_proximidad']}cm -> Riesgo: {analisis['nivel_riesgo']} ({analisis['probabilidad_general']}%)"
            )

        time.sleep(1.5)


if __name__ == "__main__":
    main()
