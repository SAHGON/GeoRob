// Carrito de mapa de humedad — ESP32 DevKit (ESP-WROOM-32)
// Recorre la zona por tramos, mide humedad/temperatura con el DHT11 y
// expone los datos por WiFi (HTTP/JSON) según el contrato de Claude.md.
//
// Red: crea su propia red "CarritoHumedad" (clave carrito123, IP 192.168.4.1)
// y la app se conecta a ella. Opcional: con USAR_HOTSPOT = true y secrets.h,
// intenta antes unirse a un hotspot/router de 2.4 GHz durante 15 s.

#include <WiFi.h>
#include <WebServer.h>
#include <ESPmDNS.h>
#include <DHT.h>
#include <math.h>

#if __has_include("secrets.h")
#include "secrets.h"
#endif
#ifndef WIFI_SSID
#define WIFI_SSID "" // sin secrets.h: arranca directo en modo AP
#endif
#ifndef WIFI_PASS
#define WIFI_PASS ""
#endif
#ifndef AP_SSID
#define AP_SSID "CarritoHumedad"
#endif
#ifndef AP_PASS
#define AP_PASS "carrito123" // mínimo 8 caracteres
#endif

// ---------- TIPOS ----------
// Van aquí arriba porque Arduino genera prototipos de funciones antes del primer uso.
enum Mov { M_PARADO, M_ADELANTE, M_ATRAS, M_GIRO_DER, M_GIRO_IZQ }; // movimiento actual
enum Modo { MODO_AUTO, MODO_MANUAL };
// Fases del modo automático (equivalen al loop() original, sin delay()).
enum Fase { F_ESPERA, F_AVANZA, F_ESQ_PARA1, F_ESQ_ATRAS, F_ESQ_PARA2, F_ESQ_GIRO, F_ESQ_PARA3, F_REPOSO };

// ---------- PINES (no cambiar) ----------
const int PINES[4] = {32, 33, 25, 26}; // IN1, IN2, IN3, IN4
const int TRIG = 18, ECHO = 19, DHT_PIN = 21;

// ---------- AJUSTES (cámbialos probando) ----------
const bool INV_IZQ = true;  // pon true si el lado izquierdo va al revés
const bool INV_DER = false; // pon true si el lado derecho va al revés
int VEL = 55;               // velocidad en % (baja de 5 en 5)       — /config "vel"
float DIST_STOP = 18.0;     // cm para detectar obstáculo             — /config "distStop"
int TRAMO_MS = 3000;        // cuánto avanza antes de medir           — /config "tramoMs"
const int RETRO_MS = 500;   // cuánto retrocede al esquivar
const int GIRO_MS = 600;    // cuánto gira al esquivar (~90°)
const int REPOSO_MS = 2500; // espera antes de leer el DHT11

// Nuevos
const float CM_POR_SEG = 30.0;        // velocidad real del carro a VEL=55 (calibrar)
const int PASO_MS = 1000;             // modo manual: duración de adelante/atrás
const int INICIO_MS = 5000;           // tiempo para dejar el carro y encender
const int DHT_MIN_MS = 2000;          // el DHT11 necesita ≥2 s entre lecturas
const int LECTURA_LIBRE_MS = 3000;    // fuera de auto, refrescar /state cada 3 s
const int SONAR_MS = 50;              // cada cuánto mide el HC-SR04
const bool ARRANCAR_EN_AUTO = false;  // false = espera quieto hasta autorización desde la app
const bool USAR_HOTSPOT = false;      // false = arranca directo en modo AP (red propia)

const int FREQ = 5000, RES = 8;
DHT dht(DHT_PIN, DHT11);
WebServer server(80);

// ---------- PWM ----------
void pwmInit() {
  for (int i = 0; i < 4; i++) {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
    ledcAttach(PINES[i], FREQ, RES);
#else
    ledcSetup(i, FREQ, RES);
    ledcAttachPin(PINES[i], i);
#endif
  }
}
void pwmOut(int i, int duty) {
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  ledcWrite(PINES[i], duty);
#else
  ledcWrite(i, duty);
#endif
}

// ---------- MOTORES (lógica original sin cambios) ----------
void lado(int a, int b, int dir, bool inv) {
  if (inv)
    dir = -dir;
  int duty = VEL * 255 / 100;
  pwmOut(a, dir > 0 ? duty : 0);
  pwmOut(b, dir < 0 ? duty : 0);
}
void mover(int i, int d) {
  lado(0, 1, i, INV_IZQ);
  lado(2, 3, d, INV_DER);
}
void adelante() { mover(1, 1); }
void atras() { mover(-1, -1); }
void girarDer() { mover(1, -1); }
void girarIzq() { mover(-1, 1); } // nuevo: para el modo manual
void parar() { mover(0, 0); }

// ---------- POSICIÓN ESTIMADA (sin encoders) ----------
// Rumbo tipo brújula: 0 = +y, 90 = +x, 180 = −y, 270 = −x. Girar a la derecha suma ángulo.
Mov movActual = M_PARADO;
unsigned long tMov = 0;   // inicio o último pulso del movimiento actual
unsigned long tInteg = 0; // última integración de posición
float posX = 0, posY = 0;
float rumboF = 0;
int rumbo = 0;

void integrarPosicion() {
  unsigned long ahora = millis();
  float dt = (ahora - tInteg) / 1000.0;
  tInteg = ahora;
  if (movActual == M_GIRO_DER || movActual == M_GIRO_IZQ) {
    float degPorSeg = 90000.0f / (float)GIRO_MS;
    rumboF += (movActual == M_GIRO_DER ? 1.0f : -1.0f) * degPorSeg * dt;
    rumbo = ((int)lround(rumboF) % 360 + 360) % 360;
    return;
  }
  int signo = movActual == M_ADELANTE ? 1 : movActual == M_ATRAS ? -1 : 0;
  if (signo == 0)
    return;
  float d = signo * CM_POR_SEG * dt;
  float rad = rumbo * PI / 180.0;
  posX += d * sinf(rad);
  posY += d * cosf(rad);
}

// Solo mueve los motores; no toca la posición ni el rumbo.
void accionarMotores(Mov m) {
  switch (m) {
  case M_ADELANTE: adelante(); break;
  case M_ATRAS: atras(); break;
  case M_GIRO_DER: girarDer(); break;
  case M_GIRO_IZQ: girarIzq(); break;
  default: parar(); break;
  }
}

// Todos los movimientos pasan por aquí para llevar la cuenta de la posición.
void aplicarMov(Mov m) {
  unsigned long ahora = millis();
  if (m == movActual) {
    // Mismo movimiento (pulso de control mantenido): solo renueva el watchdog sin cortes.
    tMov = ahora;
    return;
  }
  integrarPosicion();
  movActual = m;
  tMov = ahora;
  accionarMotores(m);
}

// ---------- SENSOR DE DISTANCIA ----------
float distanciaCm() {
  digitalWrite(TRIG, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG, LOW);
  long d = pulseIn(ECHO, HIGH, 30000);
  return d == 0 ? 999 : d * 0.0343 / 2;
}

// Misma regla que antes (2 de 3 lecturas bajo DIST_STOP), pero sin bloquear:
// se toma una lectura cada SONAR_MS y se vota con las 3 últimas.
float ultimaDist = 999;
bool votos[3] = {false, false, false};
int idxVoto = 0;
unsigned long tSonar = 0;

void medirSonar() {
  ultimaDist = distanciaCm();
  votos[idxVoto] = ultimaDist < DIST_STOP;
  idxVoto = (idxVoto + 1) % 3;
  tSonar = millis();
}
bool hayObstaculo() { return (votos[0] + votos[1] + votos[2]) >= 2; }
void reiniciarVotos() { votos[0] = votos[1] = votos[2] = false; }

// ---------- DHT11 ----------
float humActual = NAN, tempActual = NAN;
unsigned long tDHT = 0;
bool dhtLeido = false;

// Devuelve true si hay un valor válido (nuevo o el último si aún no pasan 2 s).
bool leerDHT() {
  if (dhtLeido && millis() - tDHT < DHT_MIN_MS)
    return !isnan(humActual);
  float h = dht.readHumidity(), t = dht.readTemperature();
  tDHT = millis();
  dhtLeido = true;
  if (isnan(h) || isnan(t)) {
    Serial.println("Error DHT11");
    return false;
  }
  humActual = h;
  tempActual = t;
  return true;
}

// ---------- BÚFER DE LECTURAS ----------
struct Lectura {
  uint32_t id, ts;
  float x, y, hum, temp;
};
const int MAX_LECTURAS = 500; // circular: se pierden las más viejas
Lectura lecturas[MAX_LECTURAS];
uint32_t siguienteId = 1;

void guardarLectura() {
  integrarPosicion();
  Lectura &l = lecturas[siguienteId % MAX_LECTURAS];
  l = {siguienteId, millis(), posX, posY, humActual, tempActual};
  Serial.printf("#%lu Humedad: %.0f %%  Temp: %.0f C  Pos: (%.0f, %.0f) cm  Rumbo: %d\n",
                (unsigned long)l.id, l.hum, l.temp, l.x, l.y, rumbo);
  siguienteId++;
}

// ---------- MODOS ----------
Modo modo = ARRANCAR_EN_AUTO ? MODO_AUTO : MODO_MANUAL;

Fase fase = F_ESPERA;
unsigned long tFase = 0;  // inicio de la fase actual
unsigned long tTramo = 0; // inicio del tramo (como t0 en el original)

void irFase(Fase f, Mov m) {
  fase = f;
  tFase = millis();
  aplicarMov(m);
}

void iniciarTramo() {
  tTramo = millis();
  reiniciarVotos();
  irFase(F_AVANZA, M_ADELANTE);
}

void pasoAuto() {
  unsigned long enFase = millis() - tFase;
  switch (fase) {
  case F_ESPERA:
    if (millis() >= (unsigned long)INICIO_MS)
      iniciarTramo();
    break;
  case F_AVANZA:
    if (millis() - tTramo >= (unsigned long)TRAMO_MS) {
      irFase(F_REPOSO, M_PARADO);
    } else if (millis() - tSonar >= SONAR_MS) {
      medirSonar();
      if (hayObstaculo())
        irFase(F_ESQ_PARA1, M_PARADO);
    }
    break;
  // esquivar(): parar 300 → atrás RETRO_MS → parar 300 → girar GIRO_MS → parar 300
  case F_ESQ_PARA1: if (enFase >= 300) irFase(F_ESQ_ATRAS, M_ATRAS); break;
  case F_ESQ_ATRAS: if (enFase >= (unsigned long)RETRO_MS) irFase(F_ESQ_PARA2, M_PARADO); break;
  case F_ESQ_PARA2: if (enFase >= 300) irFase(F_ESQ_GIRO, M_GIRO_DER); break;
  case F_ESQ_GIRO: if (enFase >= (unsigned long)GIRO_MS) irFase(F_ESQ_PARA3, M_PARADO); break;
  case F_ESQ_PARA3:
    if (enFase >= 300) {
      reiniciarVotos();
      irFase(F_AVANZA, M_ADELANTE); // si el tramo ya terminó, F_AVANZA pasa a reposo
    }
    break;
  case F_REPOSO:
    if (enFase >= (unsigned long)REPOSO_MS && millis() - tDHT >= DHT_MIN_MS) {
      if (leerDHT())
        guardarLectura();
      iniciarTramo();
    }
    break;
  }
}

// Modo manual libre: se mueve de forma continua mientras se mantenga presionado
// (la app renueva el pulso cada ~400 ms) y se frena solo si pasa PASO_MS sin señal.
// También guarda lecturas cada LECTURA_LIBRE_MS para pintar el mapa en vivo.
void pasoManual() {
  unsigned long enMov = millis() - tMov;
  if (movActual != M_PARADO && enMov >= (unsigned long)PASO_MS)
    aplicarMov(M_PARADO);

  if (millis() - tSonar >= SONAR_MS) {
    medirSonar();
    if (movActual == M_ADELANTE && hayObstaculo()) {
      Serial.println("Obstáculo: paro en modo manual");
      aplicarMov(M_PARADO);
    }
  }
  if (millis() - tDHT >= LECTURA_LIBRE_MS) {
    if (leerDHT())
      guardarLectura();
  }
}

void cambiarModo(Modo m) {
  modo = m;
  if (m == MODO_AUTO)
    iniciarTramo();
  else
    aplicarMov(M_PARADO);
}

// ---------- RED ----------
char bootId[9];
bool enModoAP = false;
String ipActual;

// Si no se pudo conectar al hotspot, explica por qué y lista las redes visibles.
void diagnosticarWiFi() {
  wl_status_t st = WiFi.status();
  const char *motivo = st == WL_NO_SSID_AVAIL   ? "no se ve la red (¿5 GHz, apagada o nombre distinto?)"
                       : st == WL_CONNECT_FAILED ? "la red rechazó la conexión (¿clave incorrecta o solo WPA3?)"
                       : st == WL_DISCONNECTED   ? "sin respuesta (¿clave incorrecta o señal débil?)"
                                                 : "desconocido";
  Serial.printf("No se pudo conectar a \"%s\" (estado %d): %s\n", WIFI_SSID, st, motivo);
  WiFi.disconnect();
  int n = WiFi.scanNetworks();
  Serial.printf("Redes 2.4 GHz visibles (%d):\n", n);
  bool visible = false;
  for (int i = 0; i < n; i++) {
    Serial.printf("  \"%s\"  %d dBm\n", WiFi.SSID(i).c_str(), (int)WiFi.RSSI(i));
    if (WiFi.SSID(i) == WIFI_SSID)
      visible = true;
  }
  WiFi.scanDelete();
  if (visible)
    Serial.println("=> El hotspot SÍ se ve: revisa la clave y que la seguridad sea WPA2.");
  else
    Serial.println("=> El hotspot NO se ve: ponlo en banda 2.4 GHz y revisa que esté encendido.");
}

void iniciarWiFi() {
  bool conectado = false;
  if (USAR_HOTSPOT && strlen(WIFI_SSID) > 0) {
    WiFi.mode(WIFI_STA);
    WiFi.setSleep(false);
    WiFi.setAutoReconnect(true);
    WiFi.begin(WIFI_SSID, WIFI_PASS);
    Serial.printf("Conectando a \"%s\"", WIFI_SSID);
    unsigned long t = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - t < 15000) {
      delay(250);
      Serial.print('.');
    }
    Serial.println();
    conectado = WiFi.status() == WL_CONNECTED;
    if (!conectado)
      diagnosticarWiFi();
  }
  if (conectado) {
    ipActual = WiFi.localIP().toString();
    Serial.printf("Conectado. IP del carro: %s\n", ipActual.c_str());
  } else {
    WiFi.disconnect(true);
    WiFi.mode(WIFI_AP);
    WiFi.softAP(AP_SSID, AP_PASS);
    enModoAP = true;
    ipActual = WiFi.softAPIP().toString();
    Serial.printf("Modo AP: red \"%s\", clave \"%s\", IP %s\n", AP_SSID, AP_PASS, ipActual.c_str());
  }
  if (MDNS.begin("carrito")) {
    MDNS.addService("http", "tcp", 80);
    Serial.println("También responde en http://carrito.local");
  }
}

// En modo hotspot la IP puede cambiar al reconectar: avisar por serie.
void vigilarIP() {
  static unsigned long t = 0;
  if (enModoAP || millis() - t < 2000)
    return;
  t = millis();
  if (WiFi.status() != WL_CONNECTED)
    return;
  String ip = WiFi.localIP().toString();
  if (ip != ipActual) {
    ipActual = ip;
    Serial.printf("Nueva IP del carro: %s\n", ip.c_str());
  }
}

// ---------- HTTP ----------
void cors() {
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.sendHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  server.sendHeader("Access-Control-Allow-Headers", "Content-Type");
}
void enviarJson(int codigo, const String &json) {
  cors();
  server.send(codigo, "application/json", json);
}
void enviarError(int codigo, const char *msg) {
  enviarJson(codigo, String("{\"error\":\"") + msg + "\"}");
}

// Número JSON o null si es NaN (p. ej. el DHT11 aún no ha leído).
String num(float v, int decimales = 1) { return isnan(v) ? String("null") : String(v, decimales); }

// Lector mínimo de JSON plano: suficiente para los cuerpos del contrato.
// Busca "clave": y devuelve el valor (sin comillas). Vacío si no está.
String valorJson(const String &cuerpo, const char *clave) {
  String patron = String("\"") + clave + "\"";
  int i = cuerpo.indexOf(patron);
  if (i < 0)
    return "";
  i = cuerpo.indexOf(':', i + patron.length());
  if (i < 0)
    return "";
  i++;
  while (i < (int)cuerpo.length() && cuerpo[i] == ' ')
    i++;
  if (i < (int)cuerpo.length() && cuerpo[i] == '"') {
    int fin = cuerpo.indexOf('"', i + 1);
    return fin < 0 ? "" : cuerpo.substring(i + 1, fin);
  }
  int fin = i;
  while (fin < (int)cuerpo.length() && cuerpo[fin] != ',' && cuerpo[fin] != '}')
    fin++;
  String v = cuerpo.substring(i, fin);
  v.trim();
  return v;
}

const char *nombreModo() {
  if (modo == MODO_AUTO)
    return "auto";
  return movActual == M_PARADO ? "parado" : "manual";
}

void rutaRaiz() {
  enviarJson(200, String("{\"nombre\":\"CarritoHumedad\",\"boot_id\":\"") + bootId +
                      "\",\"red\":\"" + (enModoAP ? "ap" : "hotspot") + "\",\"ip\":\"" + ipActual +
                      "\",\"endpoints\":[\"/state\",\"/readings\",\"/cmd\",\"/mode\",\"/config\"]}");
}

void rutaState() {
  integrarPosicion();
  String j;
  j.reserve(256);
  j += "{\"ts\":" + String(millis());
  j += ",\"boot_id\":\"" + String(bootId) + "\"";
  j += ",\"modo\":\"" + String(nombreModo()) + "\"";
  j += ",\"pos\":{\"x\":" + String(posX, 0) + ",\"y\":" + String(posY, 0) + "}";
  j += ",\"rumbo\":" + String(rumbo);
  j += ",\"humedad\":" + num(humActual);
  j += ",\"temp\":" + num(tempActual);
  j += ",\"distancia\":" + String(ultimaDist, 1);
  j += ",\"obstaculo\":" + String(hayObstaculo() ? "true" : "false");
  j += "}";
  enviarJson(200, j);
}

void rutaReadings() {
  long desde = server.hasArg("desde") ? server.arg("desde").toInt() : 0;
  if (desde < 0)
    desde = 0;
  uint32_t masVieja = siguienteId > MAX_LECTURAS ? siguienteId - MAX_LECTURAS : 1;
  uint32_t inicio = max((uint32_t)desde + 1, masVieja);
  const uint32_t LIMITE = 100; // por respuesta; la app pide de nuevo con el último id
  String j;
  j.reserve(80 * LIMITE);
  j += "[";
  uint32_t n = 0;
  for (uint32_t id = inicio; id < siguienteId && n < LIMITE; id++, n++) {
    const Lectura &l = lecturas[id % MAX_LECTURAS];
    if (n)
      j += ",";
    j += "{\"id\":" + String(l.id) + ",\"ts\":" + String(l.ts) + ",\"x\":" + String(l.x, 0) +
         ",\"y\":" + String(l.y, 0) + ",\"humedad\":" + num(l.hum) + ",\"temp\":" + num(l.temp) + "}";
  }
  j += "]";
  enviarJson(200, j);
}

void rutaCmd() {
  String cmd = valorJson(server.arg("plain"), "cmd");
  Mov m;
  if (cmd == "adelante") m = M_ADELANTE;
  else if (cmd == "atras") m = M_ATRAS;
  else if (cmd == "izq") m = M_GIRO_IZQ;
  else if (cmd == "der") m = M_GIRO_DER;
  else if (cmd == "parar") m = M_PARADO;
  else return enviarError(400, "cmd debe ser adelante|atras|izq|der|parar");

  if (modo == MODO_AUTO)
    modo = MODO_MANUAL; // cualquier orden manual toma el control
  if (m == M_ADELANTE) {
    if (millis() - tSonar >= SONAR_MS)
      medirSonar();
    if (hayObstaculo() || ultimaDist < DIST_STOP) {
      aplicarMov(M_PARADO);
      return enviarError(409, "obstaculo delante");
    }
  }
  aplicarMov(m);
  enviarJson(200, String("{\"ok\":true,\"modo\":\"") + nombreModo() + "\"}");
}

void rutaMode() {
  String m = valorJson(server.arg("plain"), "modo");
  if (m == "auto") cambiarModo(MODO_AUTO);
  else if (m == "manual") cambiarModo(MODO_MANUAL);
  else return enviarError(400, "modo debe ser auto|manual");
  enviarJson(200, String("{\"ok\":true,\"modo\":\"") + nombreModo() + "\"}");
}

void rutaConfig() {
  String cuerpo = server.arg("plain");
  String v;
  if ((v = valorJson(cuerpo, "vel")) != "") {
    int x = v.toInt();
    if (x < 20 || x > 100) return enviarError(400, "vel debe estar entre 20 y 100");
    VEL = x;
  }
  if ((v = valorJson(cuerpo, "distStop")) != "") {
    float x = v.toFloat();
    if (x < 5 || x > 200) return enviarError(400, "distStop debe estar entre 5 y 200");
    DIST_STOP = x;
  }
  if ((v = valorJson(cuerpo, "tramoMs")) != "") {
    int x = v.toInt();
    if (x < 500 || x > 20000) return enviarError(400, "tramoMs debe estar entre 500 y 20000");
    TRAMO_MS = x;
  }
  // Reaplicar el movimiento actual para que el cambio de velocidad se note ya.
  accionarMotores(movActual);
  enviarJson(200, "{\"vel\":" + String(VEL) + ",\"distStop\":" + String(DIST_STOP, 1) +
                      ",\"tramoMs\":" + String(TRAMO_MS) + "}");
}

void rutaNoEncontrada() {
  if (server.method() == HTTP_OPTIONS) { // preflight CORS
    cors();
    server.send(204);
    return;
  }
  enviarError(404, "ruta no encontrada");
}

void iniciarServidor() {
  server.on("/", HTTP_GET, rutaRaiz);
  server.on("/state", HTTP_GET, rutaState);
  server.on("/readings", HTTP_GET, rutaReadings);
  server.on("/cmd", HTTP_POST, rutaCmd);
  server.on("/mode", HTTP_POST, rutaMode);
  server.on("/config", HTTP_POST, rutaConfig);
  server.onNotFound(rutaNoEncontrada);
  server.begin();
  Serial.println("Servidor HTTP listo en el puerto 80");
}

// ---------- PROGRAMA ----------
void setup() {
  Serial.begin(115200);
  pinMode(TRIG, OUTPUT);
  pinMode(ECHO, INPUT);
  dht.begin();
  pwmInit();
  parar();
  snprintf(bootId, sizeof(bootId), "%08lx", (unsigned long)esp_random());
  Serial.printf("\nCarritoHumedad — boot_id %s\n", bootId);
  iniciarWiFi();
  iniciarServidor();
  tInteg = millis();
  if (modo == MODO_MANUAL)
    Serial.println("Arranca en modo manual (parado)");
  // En modo auto, F_ESPERA mantiene el carro quieto hasta INICIO_MS.
}

void loop() {
  server.handleClient();
  vigilarIP();
  if (modo == MODO_AUTO)
    pasoAuto();
  else
    pasoManual();
  integrarPosicion();
  delay(2);
}
