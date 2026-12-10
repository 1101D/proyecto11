import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'modelo.dart';

/// Notificaciones de macOS: el sistema las muestra en la esquina de la
/// pantalla a la hora indicada, aunque la app esté cerrada.
class Avisos {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  static MacOSFlutterLocalNotificationsPlugin? get _mac =>
      _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();

  static const _darwin = DarwinNotificationDetails(
      presentAlert: true, presentBanner: true, presentList: true, presentSound: true);

  static const _remedio = NotificationDetails(
    android: AndroidNotificationDetails('remedios', 'Remedios',
        channelDescription: 'Aviso a la hora de cada remedio',
        importance: Importance.max, priority: Priority.high),
    macOS: _darwin,
  );
  static const _cita = NotificationDetails(
    android: AndroidNotificationDetails('citas', 'Citas médicas',
        channelDescription: 'Aviso antes de cada cita',
        importance: Importance.max, priority: Priority.high),
    macOS: _darwin,
  );

  static Future<void> iniciar() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final zona = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zona.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('America/Santiago'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // El permiso se pide después, cuando la ventana ya está abierta.
          macOS: DarwinInitializationSettings(
              requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
        ),
      );
      _listo = true;
    } catch (_) {
      _listo = false; // la app sigue funcionando, solo sin avisos
    }
  }

  static Future<void> pedirPermiso() async {
    if (_listo) await _mac?.requestPermissions(alert: true, sound: true);
  }

  /// Borra todos los avisos y los vuelve a crear con los datos actuales.
  static Future<void> reprogramar(List<Remedio> remedios, List<Cita> citas) async {
    if (!_listo) return;
    const modo = AndroidScheduleMode.exactAllowWhileIdle; // solo lo usa Android
    await _plugin.cancelAll();
    final ahora = tz.TZDateTime.now(tz.local);

    for (final r in remedios) {
      for (var i = 0; i < r.horas.length; i++) {
        final h = r.horas[i];
        var t = tz.TZDateTime(tz.local, ahora.year, ahora.month, ahora.day, h ~/ 60, h % 60);
        if (!t.isAfter(ahora)) {
          t = tz.TZDateTime(tz.local, ahora.year, ahora.month, ahora.day + 1, h ~/ 60, h % 60);
        }
        await _plugin.zonedSchedule(
          id: r.id * 100 + i,
          scheduledDate: t,
          notificationDetails: _remedio,
          androidScheduleMode: modo,
          title: '💊 Hora de: ${r.nombre}',
          body: [r.dosis, r.nota].where((s) => s.isNotEmpty).join(' · '),
          matchDateTimeComponents: DateTimeComponents.time, // todos los días
        );
      }
    }

    for (final c in citas) {
      final aviso = tz.TZDateTime.from(c.momentoAviso, tz.local);
      if (!aviso.isAfter(ahora)) continue;
      await _plugin.zonedSchedule(
        id: 1000000 + c.id,
        scheduledDate: aviso,
        notificationDetails: _cita,
        androidScheduleMode: modo,
        title: '🩺 ${c.titulo}',
        body: [cuandoEs(c.momentoAviso, c.fecha), c.lugar, c.nota].where((s) => s.isNotEmpty).join(' · '),
      );
    }
  }
}
