import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'modelo.dart';

/// Guarda todo en el propio teléfono (sin servidor ni cuenta).
class Almacen {
  static const _kRemedios = 'remedios', _kCitas = 'citas', _kTomadas = 'tomadas', _kId = 'ultimo_id';

  final SharedPreferences _p;
  Almacen._(this._p);

  static Future<Almacen> abrir() async => Almacen._(await SharedPreferences.getInstance());

  List<Remedio> remedios() => _lista(_kRemedios).map(Remedio.fromJson).toList();
  List<Cita> citas() => _lista(_kCitas).map(Cita.fromJson).toList();
  Set<String> tomadas() => (_p.getStringList(_kTomadas) ?? []).toSet();

  Future<void> guardarRemedios(List<Remedio> r) =>
      _p.setString(_kRemedios, jsonEncode(r.map((e) => e.toJson()).toList()));
  Future<void> guardarCitas(List<Cita> c) =>
      _p.setString(_kCitas, jsonEncode(c.map((e) => e.toJson()).toList()));
  Future<void> guardarTomadas(Set<String> t) => _p.setStringList(_kTomadas, t.toList());

  /// Ids pequeños y únicos (sirven también como id de las notificaciones).
  int nuevoId() {
    final id = (_p.getInt(_kId) ?? 0) + 1;
    _p.setInt(_kId, id);
    return id;
  }

  List<Map<String, dynamic>> _lista(String clave) {
    final texto = _p.getString(clave);
    if (texto == null) return [];
    try {
      return (jsonDecode(texto) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
