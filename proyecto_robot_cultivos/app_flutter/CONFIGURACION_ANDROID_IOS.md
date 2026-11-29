# Configuración de permisos para Android e iOS (Bluetooth BLE + Red local)

Después de ejecutar `flutter create --org com.escuela.agrobot .` dentro de `app_flutter/`:

## 1. Android (`android/app/src/main/AndroidManifest.xml`)
Agrega estos permisos dentro de `<manifest ...>` antes de `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />

<!-- Permisos Bluetooth BLE (Android 12+) -->
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"
    android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />

<!-- Permisos Bluetooth BLE (Android 11 e inferiores) -->
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
```

Si pruebas contra un backend HonoJS local por HTTP (`http://192.168.x.x:3000` sin HTTPS), agrega en `<application ...>`:
```xml
android:usesCleartextTraffic="true"
```

En `android/app/build.gradle` (o `build.gradle.kts`), verifica que `minSdk` sea al menos `21` (recomendado `23` para BLE).

## 2. iOS (`ios/Runner/Info.plist`)
Agrega:
```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Necesitamos Bluetooth BLE para conectar con el robot agrícola ESP32-S3.</string>
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsLocalNetworking</key>
  <true/>
</dict>
```
