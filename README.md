# Salud al día para Mac 💊🩺

App de escritorio para **macOS** (Flutter) que recuerda **remedios** y **citas médicas**.
Es la versión para Mac de [Salud al día para Android](https://github.com/1101D/proyecto10).

**[⬇️ Descargar para Mac](https://github.com/1101D/proyecto11/releases/latest/download/SaludAlDia-Mac.zip)**
(Apple Silicon e Intel, macOS 10.15 o más nuevo)

## Qué hace

- **Remedios con horario diario:** nombre, dosis, nota y horas, o *"Cada X horas"*.
- **Avisos de macOS:** la notificación aparece en la esquina de la pantalla
  a la hora de cada remedio y antes de cada cita, aunque la app esté cerrada.
- **Hoy:** las tomas del día; un clic las marca como tomadas, y se ven las atrasadas.
- **Citas:** próximas y anteriores, con lugar, nota y cuánto falta.
- **Ventana de escritorio:** menú lateral y contenido centrado en pantallas anchas.
- **Todo queda en el Mac:** sin cuentas, sin internet.

> Es un recordatorio: no reemplaza las indicaciones de tu médico.

## Instalar

1. Descarga y abre `SaludAlDia-Mac.zip`, y arrastra **SaludAlDia** a *Aplicaciones*.
2. La primera vez macOS avisa que no puede verificar al desarrollador
   (la app no está firmada con una cuenta de Apple Developer).
   Ve a **Ajustes del Sistema → Privacidad y seguridad** y presiona **"Abrir igualmente"**.
3. Acepta el permiso de **notificaciones**.

## Cómo está hecha

| Archivo | Qué contiene |
|---|---|
| `app/lib/modelo.dart` | Remedios, citas, agenda del día, "cada X horas", fechas en español |
| `app/lib/avisos.dart` | Notificaciones de macOS programadas con zona horaria local |
| `app/lib/almacen.dart` | Guardado local con `shared_preferences` |
| `app/lib/main.dart` | Ventana con menú lateral: Hoy, Remedios, Citas y formularios |
| `app/macos/` | Proyecto de Xcode (tamaño de ventana, nombre, permisos) |
| `app/test/` | 11 tests: lógica + pantallas en ventana grande y chica |

Los plugins se integran con **Swift Package Manager** (no hace falta CocoaPods).

```bash
cd app
flutter test
flutter build macos --release
```
