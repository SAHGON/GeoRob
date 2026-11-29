/*
 * Firmware para Robot Agrícola - Freenove ESP32-S3 WROOM N16R8 CAM (OV3660)
 * Pines según el esquemático del proyecto:
 *  - L298N: IN1=GPIO 1, IN2=GPIO 2, IN3=GPIO 42, IN4=GPIO 41 (ENA/ENB a 5V)
 *  - DHT11: GPIO 47 (con resistencia pull-up 10k a 3.3V)
 *  - HC-SR04: TRIG=GPIO 14, ECHO=GPIO 21 (con divisor de voltaje a 3.3V)
 *
 * Librerías necesarias en Arduino IDE (Board: ESP32S3 Dev Module, PSRAM: OPI PSRAM):
 *  - DHT sensor library (Adafruit) + Adafruit Unified Sensor
 *  - WiFi, HTTPClient, esp_camera y ESP32 BLE Arduino (incluidas en el core esp32)
 */

#include <WiFi.h>
#include <HTTPClient.h>
#include <DHT.h>
#include "esp_camera.h"
#include "mbedtls/base64.h"
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

// ===================== CONFIGURACIÓN RED Y BACKEND =====================
const char* WIFI_SSID = "TU_WIFI_SSID";
const char* WIFI_PASS = "TU_WIFI_PASSWORD";
// Cambia por la IP local de tu PC donde corre HonoJS (ej. http://192.168.1.50:3000)
const char* BACKEND_URL = "http://192.168.1.50:3000";

// ===================== PINES DEL ESQUEMÁTICO =====================
#define IN1_PIN 1
#define IN2_PIN 2
#define IN3_PIN 42
#define IN4_PIN 41

#define DHT_PIN 47
#define DHT_TYPE DHT11

#define TRIG_PIN 14
#define ECHO_PIN 21

// Pines cámara Freenove ESP32-S3 WROOM CAM (OV2640 / OV3660)
#define PWDN_GPIO_NUM  -1
#define RESET_GPIO_NUM -1
#define XCLK_GPIO_NUM  15
#define SIOD_GPIO_NUM   4
#define SIOC_GPIO_NUM   5
#define Y9_GPIO_NUM    16
#define Y8_GPIO_NUM    17
#define Y7_GPIO_NUM    18
#define Y6_GPIO_NUM    12
#define Y5_GPIO_NUM    10
#define Y4_GPIO_NUM     8
#define Y3_GPIO_NUM     9
#define Y2_GPIO_NUM    11
#define VSYNC_GPIO_NUM  6
#define HREF_GPIO_NUM   7
#define PCLK_GPIO_NUM  13

// ===================== CALIBRACIÓN DE DISTANCIA =====================
// Ajusta estos milisegundos probando el robot en tu piso o tierra de cultivo:
const unsigned long MS_POR_METRO = 2200; // Tiempo aproximado para avanzar 1 metro
const unsigned long MS_GIRO_90   = 550;  // Tiempo aproximado para girar 90 grados
const float DISTANCIA_SEGURA_CM  = 22.0; // Freno automático si hay obstáculo

// ===================== UUIDs BLE (coinciden con Flutter) =====================
#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define TELEMETRY_CHAR_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"
#define COMMAND_CHAR_UUID   "6e400002-b5a3-f393-e0a9-e50e24dcca9e"

DHT dht(DHT_PIN, DHT_TYPE);
BLECharacteristic* pTelemetryChar = nullptr;
bool bleClientConnected = false;
volatile bool detenerUrgente = false;
String colaComandoBle = "";

unsigned long ultimoEnvioMs = 0;
unsigned long ultimoPollCmdMs = 0;
const unsigned long INTERVALO_TELEMETRIA_MS = 4000;
const unsigned long INTERVALO_COMANDOS_MS   = 1500;

// ===================== CONTROL DE MOTORES (L298N) =====================
void detenerMotores() {
  digitalWrite(IN1_PIN, LOW);
  digitalWrite(IN2_PIN, LOW);
  digitalWrite(IN3_PIN, LOW);
  digitalWrite(IN4_PIN, LOW);
}

void avanzar() {
  digitalWrite(IN1_PIN, HIGH);
  digitalWrite(IN2_PIN, LOW);
  digitalWrite(IN3_PIN, HIGH);
  digitalWrite(IN4_PIN, LOW);
}

void retroceder() {
  digitalWrite(IN1_PIN, LOW);
  digitalWrite(IN2_PIN, HIGH);
  digitalWrite(IN3_PIN, LOW);
  digitalWrite(IN4_PIN, HIGH);
}

void girarDerecha() {
  digitalWrite(IN1_PIN, HIGH);
  digitalWrite(IN2_PIN, LOW);
  digitalWrite(IN3_PIN, LOW);
  digitalWrite(IN4_PIN, HIGH);
}

void girarIzquierda() {
  digitalWrite(IN1_PIN, LOW);
  digitalWrite(IN2_PIN, HIGH);
  digitalWrite(IN3_PIN, HIGH);
  digitalWrite(IN4_PIN, LOW);
}

float medirPulsoCm() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  long duracion = pulseIn(ECHO_PIN, HIGH, 25000); // Timeout 25 ms (~4.3 m)
  if (duracion == 0) return 200.0;
  return (duracion * 0.0343f) / 2.0f;
}

// Mediana de 3 lecturas para filtrar picos de ruido del HC-SR04
float leerProximidadCm() {
  float a = medirPulsoCm();
  delay(15);
  float b = medirPulsoCm();
  delay(15);
  float c = medirPulsoCm();
  if ((a <= b && b <= c) || (c <= b && b <= a)) return b;
  if ((b <= a && a <= c) || (c <= a && a <= b)) return a;
  return c;
}

void esperarConSeguridad(unsigned long ms, bool verificarObstaculo) {
  unsigned long inicio = millis();
  while (millis() - inicio < ms) {
    if (detenerUrgente) {
      detenerMotores();
      return;
    }
    if (verificarObstaculo && leerProximidadCm() < DISTANCIA_SEGURA_CM) {
      Serial.println("[SEGURIDAD] Obstáculo detectado < 22 cm, deteniendo robot.");
      detenerMotores();
      return;
    }
    delay(40);
  }
  detenerMotores();
}

// Ejecuta tramas como "FWD:5.00;RIGHT:2.00" o "STOP"
void ejecutarTramaMovimiento(String trama) {
  trama.trim();
  if (trama == "STOP") {
    detenerUrgente = true;
    detenerMotores();
    return;
  }

  detenerUrgente = false;
  int start = 0;
  while (start < (int)trama.length() && !detenerUrgente) {
    int sep = trama.indexOf(';', start);
    String token = (sep == -1) ? trama.substring(start) : trama.substring(start, sep);
    start = (sep == -1) ? trama.length() : sep + 1;

    int colon = token.indexOf(':');
    if (colon == -1) continue;

    String dir = token.substring(0, colon);
    float metros = token.substring(colon + 1).toFloat();
    if (metros <= 0) continue;

    unsigned long tiempoAvance = (unsigned long)(metros * MS_POR_METRO);
    Serial.printf("[MOV] %s -> %.2f m (%lu ms)\n", dir.c_str(), metros, tiempoAvance);

    if (dir == "FWD") {
      avanzar();
      esperarConSeguridad(tiempoAvance, true);
    } else if (dir == "BACK") {
      retroceder();
      esperarConSeguridad(tiempoAvance, false);
    } else if (dir == "RIGHT") {
      girarDerecha();
      esperarConSeguridad(MS_GIRO_90, false);
      delay(150);
      avanzar();
      esperarConSeguridad(tiempoAvance, true);
    } else if (dir == "LEFT") {
      girarIzquierda();
      esperarConSeguridad(MS_GIRO_90, false);
      delay(150);
      avanzar();
      esperarConSeguridad(tiempoAvance, true);
    }
    delay(200);
  }
  detenerMotores();
}

// ===================== CALLBACKS BLE =====================
class MyServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { bleClientConnected = true; }
  void onDisconnect(BLEServer* pServer) override {
    bleClientConnected = false;
    pServer->startAdvertising();
  }
};

class CommandCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* pChar) override {
    String val = pChar->getValue().c_str();
    if (val.length() > 0) {
      Serial.println("[BLE CMD] " + val);
      if (val == "STOP") {
        detenerUrgente = true;
        detenerMotores();
      } else {
        colaComandoBle = val;
      }
    }
  }
};

bool inicializarCamara() {
  camera_config_t config;
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer = LEDC_TIMER_0;
  config.pin_d0 = Y2_GPIO_NUM;
  config.pin_d1 = Y3_GPIO_NUM;
  config.pin_d2 = Y4_GPIO_NUM;
  config.pin_d3 = Y5_GPIO_NUM;
  config.pin_d4 = Y6_GPIO_NUM;
  config.pin_d5 = Y7_GPIO_NUM;
  config.pin_d6 = Y8_GPIO_NUM;
  config.pin_d7 = Y9_GPIO_NUM;
  config.pin_xclk = XCLK_GPIO_NUM;
  config.pin_pclk = PCLK_GPIO_NUM;
  config.pin_vsync = VSYNC_GPIO_NUM;
  config.pin_href = HREF_GPIO_NUM;
  config.pin_sccb_sda = SIOD_GPIO_NUM;
  config.pin_sccb_scl = SIOC_GPIO_NUM;
  config.pin_pwdn = PWDN_GPIO_NUM;
  config.pin_reset = RESET_GPIO_NUM;
  config.xclk_freq_hz = 20000000;
  config.pixel_format = PIXFORMAT_JPEG;
  config.frame_size = FRAMESIZE_QVGA; // 320x240 ligero para Base64
  config.jpeg_quality = 16;
  config.fb_count = psramFound() ? 2 : 1;
  config.grab_mode = CAMERA_GRAB_LATEST;

  esp_err_t err = esp_camera_init(&config);
  return err == ESP_OK;
}

String capturarFotoBase64() {
  camera_fb_t* fb = esp_camera_fb_get();
  if (!fb) return "";

  size_t outLen = 0;
  size_t bufSize = ((fb->len + 2) / 3) * 4 + 1;
  unsigned char* b64Buf = (unsigned char*)malloc(bufSize);
  String resultado = "";

  if (b64Buf != nullptr) {
    if (mbedtls_base64_encode(b64Buf, bufSize, &outLen, fb->buf, fb->len) == 0) {
      b64Buf[outLen] = '\0';
      resultado = String((char*)b64Buf);
    }
    free(b64Buf);
  }
  esp_camera_fb_return(fb);
  return resultado;
}

void enviarTelemetria() {
  float hum = dht.readHumidity();
  float temp = dht.readTemperature();
  if (isnan(hum) || isnan(temp)) {
    delay(250);
    hum = dht.readHumidity();
    temp = dht.readTemperature();
  }
  if (isnan(hum) || isnan(temp)) {
    Serial.println("[DHT11] Error de lectura (NaN); se omite envío para no registrar datos falsos.");
    return;
  }
  float prox = leerProximidadCm();

  // 1. Notificar sensores por Bluetooth BLE (rápido y ligero)
  if (bleClientConnected && pTelemetryChar != nullptr) {
    String bleJson = "{\"humedad\":" + String(hum, 1) +
                     ",\"temperatura\":" + String(temp, 1) +
                     ",\"sensor_proximidad\":" + String(prox, 1) + "}";
    pTelemetryChar->setValue(bleJson.c_str());
    pTelemetryChar->notify();
  }

  // 2. Enviar POST completo (incluyendo camara en Base64) al Backend HonoJS vía Wi-Fi
  if (WiFi.status() == WL_CONNECTED) {
    String fotoB64 = capturarFotoBase64();
    if (fotoB64.length() > 0) {
      HTTPClient http;
      http.begin(String(BACKEND_URL) + "/api/telemetria");
      http.addHeader("Content-Type", "application/json");

      String body;
      body.reserve(fotoB64.length() + 200);
      body = "{\"humedad\":";
      body += String(hum, 1);
      body += ",\"temperatura\":";
      body += String(temp, 1);
      body += ",\"sensor_proximidad\":";
      body += String(prox, 1);
      body += ",\"zona\":\"Robot En Campo\",\"origen\":\"robot_wifi\",\"camara\":\"";
      body += fotoB64;
      body += "\"}";

      int code = http.POST(body);
      Serial.printf("[POST /api/telemetria] HTTP %d\n", code);
      http.end();
    }
  }
}

String extraerCampoJson(const String& json, const String& campo) {
  String patron = "\"" + campo + "\":\"";
  int ini = json.indexOf(patron);
  if (ini == -1) return "";
  ini += patron.length();
  int fin = json.indexOf("\"", ini);
  if (fin == -1) return "";
  return json.substring(ini, fin);
}

void revisarComandosWifi() {
  if (WiFi.status() != WL_CONNECTED) return;

  HTTPClient http;
  http.begin(String(BACKEND_URL) + "/api/comandos?estado=pendiente");
  int code = http.GET();
  if (code == 200) {
    String payload = http.getString();
    String cmdId = extraerCampoJson(payload, "id");
    String trama = extraerCampoJson(payload, "comando_serial");
    http.end();

    if (cmdId.length() > 0 && trama.length() > 0) {
      HTTPClient patchHttp;
      patchHttp.begin(String(BACKEND_URL) + "/api/comandos/" + cmdId + "/estado");
      patchHttp.addHeader("Content-Type", "application/json");
      patchHttp.sendRequest("PATCH", "{\"estado\":\"completado\"}");
      patchHttp.end();

      ejecutarTramaMovimiento(trama);
    }
  } else {
    http.end();
  }
}

void setup() {
  Serial.begin(115200);

  pinMode(IN1_PIN, OUTPUT);
  pinMode(IN2_PIN, OUTPUT);
  pinMode(IN3_PIN, OUTPUT);
  pinMode(IN4_PIN, OUTPUT);
  detenerMotores();

  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  dht.begin();

  if (!inicializarCamara()) {
    Serial.println("[CAM] Error al inicializar cámara OV3660/OV2640");
  }

  // Iniciar BLE
  BLEDevice::init("AgroBot-ESP32S3");
  BLEServer* pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());
  BLEService* pService = pServer->createService(SERVICE_UUID);

  pTelemetryChar = pService->createCharacteristic(
    TELEMETRY_CHAR_UUID,
    BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY
  );
  pTelemetryChar->addDescriptor(new BLE2902());

  BLECharacteristic* pCommandChar = pService->createCharacteristic(
    COMMAND_CHAR_UUID,
    BLECharacteristic::PROPERTY_WRITE
  );
  pCommandChar->setCallbacks(new CommandCallbacks());

  pService->start();
  BLEAdvertising* pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->start();

  // Conectar Wi-Fi (opcional para envío de foto Base64 al backend HonoJS)
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  Serial.print("Conectando WiFi");
  int intentos = 0;
  while (WiFi.status() != WL_CONNECTED && intentos < 15) {
    delay(400);
    Serial.print(".");
    intentos++;
  }
  Serial.println();
}

void loop() {
  if (colaComandoBle.length() > 0) {
    String cmd = colaComandoBle;
    colaComandoBle = "";
    ejecutarTramaMovimiento(cmd);
  }

  if (millis() - ultimoPollCmdMs >= INTERVALO_COMANDOS_MS) {
    ultimoPollCmdMs = millis();
    revisarComandosWifi();
  }

  if (millis() - ultimoEnvioMs >= INTERVALO_TELEMETRIA_MS) {
    ultimoEnvioMs = millis();
    enviarTelemetria();
  }
}
