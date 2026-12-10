// Modelo y lógica pura de "Salud al día": remedios con horarios diarios
// y citas médicas con aviso previo. Sin dependencias de Flutter, para
// poder probarlo con tests simples.

/// Un remedio que se toma todos los días a ciertas horas.
class Remedio {
  final int id;
  String nombre;
  String dosis; // "1 comprimido", "10 ml", "2 gotas"...
  List<int> horas; // minutos desde medianoche, ordenados
  String nota; // "con comida", "en ayunas"...

  Remedio({
    required this.id,
    required this.nombre,
    required this.dosis,
    required List<int> horas,
    this.nota = '',
  }) : horas = ordenarHoras(horas);

  Map<String, dynamic> toJson() =>
      {'id': id, 'nombre': nombre, 'dosis': dosis, 'horas': horas, 'nota': nota};

  factory Remedio.fromJson(Map<String, dynamic> j) => Remedio(
        id: j['id'] as int,
        nombre: j['nombre'] as String,
        dosis: (j['dosis'] ?? '') as String,
        horas: (j['horas'] as List).cast<int>(),
        nota: (j['nota'] ?? '') as String,
      );
}

/// Una cita médica (control, examen, dentista...) con aviso previo.
class Cita {
  final int id;
  String titulo; // "Control cardiólogo", "Examen de sangre"
  String lugar; // "CESFAM", "Clínica, box 12"
  DateTime fecha;
  int avisoMin; // minutos antes para avisar
  String nota; // "ir en ayunas", "llevar exámenes"

  Cita({
    required this.id,
    required this.titulo,
    required this.fecha,
    this.lugar = '',
    this.avisoMin = 60,
    this.nota = '',
  });

  DateTime get momentoAviso => fecha.subtract(Duration(minutes: avisoMin));

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'lugar': lugar,
        'fecha': fecha.toIso8601String(),
        'avisoMin': avisoMin,
        'nota': nota,
      };

  factory Cita.fromJson(Map<String, dynamic> j) => Cita(
        id: j['id'] as int,
        titulo: j['titulo'] as String,
        lugar: (j['lugar'] ?? '') as String,
        fecha: DateTime.parse(j['fecha'] as String),
        avisoMin: (j['avisoMin'] ?? 60) as int,
        nota: (j['nota'] ?? '') as String,
      );
}

/// Opciones de aviso para las citas (minutos antes → texto).
const opcionesAviso = <int, String>{
  30: '30 minutos antes',
  60: '1 hora antes',
  120: '2 horas antes',
  1440: '1 día antes',
};

/// Quita repetidas y ordena.
List<int> ordenarHoras(List<int> horas) =>
    (horas.map((h) => h % 1440).toSet().toList()..sort());

/// "Cada N horas" desde una hora de inicio: cada 8 h desde las 08:00
/// da 00:00, 08:00 y 16:00.
List<int> horasCada(int inicio, int cadaHoras) {
  if (cadaHoras <= 0 || cadaHoras > 24) return [inicio % 1440];
  final veces = 24 ~/ cadaHoras;
  return ordenarHoras([for (var i = 0; i < veces; i++) inicio + i * cadaHoras * 60]);
}

/// 480 → "08:00"
String hhmm(int minutos) {
  final h = (minutos ~/ 60) % 24, m = minutos % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

int minutosDelDia(DateTime t) => t.hour * 60 + t.minute;

/// Clave única de una toma: remedio + día + hora.
String claveToma(int remedioId, DateTime dia, int minuto) =>
    '$remedioId@${dia.year}-${dia.month}-${dia.day}@$minuto';

/// Fecha de una clave de toma (para limpiar las antiguas).
DateTime? fechaDeClave(String clave) {
  final partes = clave.split('@');
  if (partes.length != 3) return null;
  final f = partes[1].split('-').map(int.tryParse).toList();
  if (f.length != 3 || f.contains(null)) return null;
  return DateTime(f[0]!, f[1]!, f[2]!);
}

/// Deja solo las tomas de los últimos [dias] días.
Set<String> limpiarTomas(Set<String> tomadas, DateTime hoy, {int dias = 30}) {
  final limite = DateTime(hoy.year, hoy.month, hoy.day - dias);
  return tomadas.where((k) {
    final f = fechaDeClave(k);
    return f != null && !f.isBefore(limite);
  }).toSet();
}

enum EstadoToma { tomada, atrasada, pendiente }

/// Una toma concreta de hoy.
class Toma {
  final Remedio remedio;
  final int minuto;
  final EstadoToma estado;
  const Toma(this.remedio, this.minuto, this.estado);
}

/// Margen antes de marcar una toma como atrasada.
const margenAtraso = 30;

/// Todas las tomas del día, ordenadas por hora.
List<Toma> agendaDelDia(List<Remedio> remedios, DateTime ahora, Set<String> tomadas) {
  final actual = minutosDelDia(ahora);
  final tomas = <Toma>[
    for (final r in remedios)
      for (final h in r.horas)
        Toma(
          r,
          h,
          tomadas.contains(claveToma(r.id, ahora, h))
              ? EstadoToma.tomada
              : (actual > h + margenAtraso ? EstadoToma.atrasada : EstadoToma.pendiente),
        ),
  ];
  tomas.sort((a, b) => a.minuto != b.minuto
      ? a.minuto.compareTo(b.minuto)
      : a.remedio.nombre.compareTo(b.remedio.nombre));
  return tomas;
}

/// Citas que aún no pasan, de la más cercana a la más lejana.
List<Cita> proximasCitas(List<Cita> citas, DateTime ahora) =>
    citas.where((c) => c.fecha.isAfter(ahora)).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));

/// Citas que ya pasaron, de la más reciente a la más antigua.
List<Cita> citasPasadas(List<Cita> citas, DateTime ahora) =>
    citas.where((c) => !c.fecha.isAfter(ahora)).toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));

const _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];

/// "lunes 14 de diciembre"
String fechaLarga(DateTime f) => '${_dias[f.weekday - 1]} ${f.day} de ${_meses[f.month - 1]}';

/// "lunes 14 de diciembre, 10:30"
String fechaHora(DateTime f) => '${fechaLarga(f)}, ${hhmm(minutosDelDia(f))}';

/// Cuánto falta, en palabras: "en 25 min", "hoy en 3 h", "mañana", "en 5 días".
String faltaPara(DateTime ahora, DateTime f) {
  final diff = f.difference(ahora);
  if (diff.isNegative) return 'ya pasó';
  if (diff.inMinutes < 60) return 'en ${diff.inMinutes} min';
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(f.year, f.month, f.day);
  final dias = (dia.difference(hoy).inHours / 24).round();
  if (dias == 0) return 'hoy en ${diff.inHours} h';
  if (dias == 1) return 'mañana';
  if (dias < 7) return 'en $dias días';
  if (dias < 14) return 'en 1 semana';
  if (dias < 60) return 'en ${dias ~/ 7} semanas';
  return 'en ${dias ~/ 30} meses';
}

/// Para el texto del aviso: "Hoy a las 10:30", "Mañana a las 08:00"
/// o la fecha completa si falta más.
String cuandoEs(DateTime desde, DateTime f) {
  final a = DateTime(desde.year, desde.month, desde.day);
  final dias = (DateTime(f.year, f.month, f.day).difference(a).inHours / 24).round();
  final hora = hhmm(minutosDelDia(f));
  if (dias == 0) return 'Hoy a las $hora';
  if (dias == 1) return 'Mañana a las $hora';
  return 'El ${fechaHora(f)}';
}
