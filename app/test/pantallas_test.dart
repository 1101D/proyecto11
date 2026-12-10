import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_al_dia/almacen.dart';
import 'package:salud_al_dia/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final tamano in [const Size(1000, 720), const Size(640, 520)]) {
    testWidgets('ventana ${tamano.width.toInt()}x${tamano.height.toInt()}: ejemplo y 3 pestañas', (t) async {
      t.view.physicalSize = tamano;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final almacen = await Almacen.abrir();
      await t.pumpWidget(SaludApp(almacen: almacen));
      await t.pump();

      await t.tap(find.text('Cargar un ejemplo'));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Tomas de hoy'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Control cardiólogo'), 200,
          scrollable: find.byType(Scrollable).last);
      expect(find.text('Control cardiólogo'), findsOneWidget);

      await t.tap(find.text('Remedios'));
      await t.pump();
      expect(find.text('Metformina 850 mg'), findsOneWidget);
      await t.tap(find.text('Nuevo remedio'));
      await t.pumpAndSettle();
      expect(find.text('Cada X horas'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();

      await t.tap(find.text('Citas'));
      await t.pump();
      expect(find.text('Examen de sangre'), findsOneWidget);
      await t.tap(find.text('Examen de sangre'));
      await t.pumpAndSettle();
      expect(find.text('Editar cita'), findsOneWidget);
    });
  }
}
