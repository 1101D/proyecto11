import 'package:flutter_test/flutter_test.dart';
import 'package:salud_al_dia/modelo.dart';

void main() {
  test('cada 8 horas desde las 08:00 da 00:00, 08:00 y 16:00', () {
    expect(horasCada(8 * 60, 8).map(hhmm).toList(), ['00:00', '08:00', '16:00']);
    expect(horasCada(9 * 60, 24).map(hhmm).toList(), ['09:00']);
    expect(horasCada(7 * 60 + 30, 12).map(hhmm).toList(), ['07:30', '19:30']);
  });

  test('las horas repetidas se quitan y se ordenan', () {
    final r = Remedio(id: 1, nombre: 'X', dosis: '', horas: [1200, 480, 480]);
    expect(r.horas, [480, 1200]);
  });

  test('agenda del día: tomada, atrasada y pendiente', () {
    final r = Remedio(id: 1, nombre: 'Losartán', dosis: '1', horas: [8 * 60, 13 * 60, 20 * 60]);
    final ahora = DateTime(2026, 12, 10, 14, 0);
    final tomadas = {claveToma(1, ahora, 8 * 60)};
    final agenda = agendaDelDia([r], ahora, tomadas);
    expect(agenda.map((t) => t.estado).toList(),
        [EstadoToma.tomada, EstadoToma.atrasada, EstadoToma.pendiente]);
  });

  test('una toma no queda atrasada dentro del margen de 30 min', () {
    final r = Remedio(id: 1, nombre: 'A', dosis: '', horas: [13 * 60]);
    expect(agendaDelDia([r], DateTime(2026, 12, 10, 13, 25), {}).single.estado, EstadoToma.pendiente);
  });

  test('lo tomado ayer no cuenta hoy', () {
    final r = Remedio(id: 1, nombre: 'A', dosis: '', horas: [480]);
    final ayer = {claveToma(1, DateTime(2026, 12, 9), 480)};
    expect(agendaDelDia([r], DateTime(2026, 12, 10, 7), ayer).single.estado, EstadoToma.pendiente);
  });

  test('limpiar tomas deja solo los últimos 30 días', () {
    final hoy = DateTime(2026, 12, 10);
    final t = {claveToma(1, DateTime(2026, 12, 9), 480), claveToma(1, DateTime(2026, 10, 1), 480), 'basura'};
    expect(limpiarTomas(t, hoy), {claveToma(1, DateTime(2026, 12, 9), 480)});
  });

  test('citas próximas y pasadas', () {
    final ahora = DateTime(2026, 12, 10, 12);
    final a = Cita(id: 1, titulo: 'A', fecha: DateTime(2026, 12, 20, 9));
    final b = Cita(id: 2, titulo: 'B', fecha: DateTime(2026, 12, 11, 9));
    final c = Cita(id: 3, titulo: 'C', fecha: DateTime(2026, 12, 1, 9));
    expect(proximasCitas([a, b, c], ahora).map((x) => x.id), [2, 1]);
    expect(citasPasadas([a, b, c], ahora).map((x) => x.id), [3]);
  });

  test('textos de fecha en español', () {
    final ahora = DateTime(2026, 12, 10, 12); // jueves
    expect(fechaHora(DateTime(2026, 12, 14, 10, 30)), 'lunes 14 de diciembre, 10:30');
    expect(faltaPara(ahora, DateTime(2026, 12, 10, 12, 25)), 'en 25 min');
    expect(faltaPara(ahora, DateTime(2026, 12, 10, 17)), 'hoy en 5 h');
    expect(faltaPara(ahora, DateTime(2026, 12, 11, 9)), 'mañana');
    expect(faltaPara(ahora, DateTime(2026, 12, 15, 9)), 'en 5 días');
    expect(cuandoEs(DateTime(2026, 12, 13, 10, 30), DateTime(2026, 12, 14, 10, 30)), 'Mañana a las 10:30');
    expect(cuandoEs(DateTime(2026, 12, 14, 9, 30), DateTime(2026, 12, 14, 10, 30)), 'Hoy a las 10:30');
  });

  test('guardar y leer en JSON no pierde datos', () {
    final r = Remedio(id: 7, nombre: 'Vitamina D', dosis: '5 gotas', horas: [540], nota: 'x');
    final r2 = Remedio.fromJson(r.toJson());
    expect([r2.id, r2.nombre, r2.dosis, r2.horas, r2.nota], [7, 'Vitamina D', '5 gotas', [540], 'x']);
    final c = Cita(id: 3, titulo: 'Dentista', fecha: DateTime(2027, 1, 5, 16), avisoMin: 1440, lugar: 'L');
    final c2 = Cita.fromJson(c.toJson());
    expect([c2.titulo, c2.fecha, c2.avisoMin, c2.lugar], ['Dentista', DateTime(2027, 1, 5, 16), 1440, 'L']);
  });
}
