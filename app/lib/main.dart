import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'almacen.dart';
import 'avisos.dart';
import 'modelo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Avisos.iniciar();
  final almacen = await Almacen.abrir();
  runApp(SaludApp(almacen: almacen));
}

const verde = Color(0xFF0F9D8A);

class SaludApp extends StatelessWidget {
  final Almacen almacen;
  const SaludApp({super.key, required this.almacen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salud al día',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: verde),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      home: Inicio(almacen: almacen),
    );
  }
}

class Inicio extends StatefulWidget {
  final Almacen almacen;
  const Inicio({super.key, required this.almacen});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  late List<Remedio> remedios;
  late List<Cita> citas;
  late Set<String> tomadas;
  int pestana = 0;
  DateTime ahora = DateTime.now();
  Timer? reloj;

  Almacen get almacen => widget.almacen;

  @override
  void initState() {
    super.initState();
    remedios = almacen.remedios();
    citas = almacen.citas();
    tomadas = limpiarTomas(almacen.tomadas(), ahora);
    almacen.guardarTomadas(tomadas);
    // Refresca "atrasada"/"en 25 min" cada 30 s.
    reloj = Timer.periodic(const Duration(seconds: 30), (_) => setState(() => ahora = DateTime.now()));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Avisos.pedirPermiso();
      await Avisos.reprogramar(remedios, citas);
    });
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => ahora = DateTime.now());
    await almacen.guardarRemedios(remedios);
    await almacen.guardarCitas(citas);
    await Avisos.reprogramar(remedios, citas);
  }

  void _marcar(Toma t) {
    final clave = claveToma(t.remedio.id, ahora, t.minuto);
    setState(() => tomadas.contains(clave) ? tomadas.remove(clave) : tomadas.add(clave));
    almacen.guardarTomadas(tomadas);
  }

  Future<void> _editarRemedio([Remedio? r]) async {
    final res = await Navigator.push<_Resultado<Remedio>>(
        context, MaterialPageRoute(builder: (_) => FormRemedio(remedio: r, nuevoId: almacen.nuevoId)));
    if (res == null) return;
    remedios.removeWhere((e) => e.id == res.valor.id);
    if (!res.borrar) remedios.add(res.valor);
    remedios.sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    await _guardar();
  }

  Future<void> _editarCita([Cita? c]) async {
    final res = await Navigator.push<_Resultado<Cita>>(
        context, MaterialPageRoute(builder: (_) => FormCita(cita: c, nuevoId: almacen.nuevoId)));
    if (res == null) return;
    citas.removeWhere((e) => e.id == res.valor.id);
    if (!res.borrar) citas.add(res.valor);
    await _guardar();
  }

  Future<void> _cargarEjemplo() async {
    final hoy = DateTime.now();
    remedios.addAll([
      Remedio(id: almacen.nuevoId(), nombre: 'Losartán 50 mg', dosis: '1 comprimido', horas: [8 * 60, 20 * 60], nota: 'Presión'),
      Remedio(id: almacen.nuevoId(), nombre: 'Metformina 850 mg', dosis: '1 comprimido', horas: [13 * 60 + 30], nota: 'Con el almuerzo'),
      Remedio(id: almacen.nuevoId(), nombre: 'Vitamina D', dosis: '5 gotas', horas: [9 * 60]),
    ]);
    citas.addAll([
      Cita(id: almacen.nuevoId(), titulo: 'Control cardiólogo', lugar: 'CESFAM, box 4',
          fecha: DateTime(hoy.year, hoy.month, hoy.day + 3, 10, 30), avisoMin: 1440, nota: 'Llevar exámenes'),
      Cita(id: almacen.nuevoId(), titulo: 'Examen de sangre', lugar: 'Laboratorio central',
          fecha: DateTime(hoy.year, hoy.month, hoy.day + 9, 8, 0), avisoMin: 1440, nota: 'Ir en ayunas'),
    ]);
    await _guardar();
  }

  void _info() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        icon: const Icon(Icons.health_and_safety_outlined),
        title: const Text('Salud al día'),
        content: const Text(
            'Te recuerda tus remedios y citas médicas con avisos de macOS, aunque la app esté cerrada.\n\n'
            'Todo se guarda solo en este Mac: no hay cuentas ni servidores.\n\n'
            'Es un recordatorio: no reemplaza las indicaciones de tu médico.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido'))],
      ),
    );
  }

  static const _secciones = [
    (Icons.today_outlined, Icons.today, 'Hoy'),
    (Icons.medication_outlined, Icons.medication, 'Remedios'),
    (Icons.event_outlined, Icons.event, 'Citas'),
  ];

  @override
  Widget build(BuildContext context) {
    final paginas = [_hoy(), _listaRemedios(), _listaCitas()];
    final boton = FloatingActionButton.extended(
      onPressed: () => pestana == 1 ? _editarRemedio() : _editarCita(),
      icon: const Icon(Icons.add),
      label: Text(pestana == 1 ? 'Nuevo remedio' : 'Nueva cita'),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salud al día', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(onPressed: _info, icon: const Icon(Icons.info_outline), tooltip: 'Acerca de')],
      ),
      body: Row(children: [
        NavigationRail(
          selectedIndex: pestana,
          onDestinationSelected: (i) => setState(() => pestana = i),
          labelType: NavigationRailLabelType.all,
          leading: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: pestana == 0 ? const SizedBox(height: 56) : boton,
          ),
          destinations: [
            for (final (icono, activo, texto) in _secciones)
              NavigationRailDestination(icon: Icon(icono), selectedIcon: Icon(activo), label: Text(texto)),
          ],
        ),
        const VerticalDivider(width: 1),
        // En pantallas anchas el contenido queda centrado y legible.
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: paginas[pestana],
            ),
          ),
        ),
      ]),
    );
  }

  // ---------- Pestaña Hoy ----------

  Widget _hoy() {
    final tomas = agendaDelDia(remedios, ahora, tomadas);
    final hechas = tomas.where((t) => t.estado == EstadoToma.tomada).length;
    final proximas = proximasCitas(citas, ahora);
    final esquema = Theme.of(context).colorScheme;

    if (remedios.isEmpty && citas.isEmpty) {
      return _vacio(
        Icons.favorite_outline,
        'Agrega tus remedios y citas',
        'Te avisaremos a la hora de cada remedio y antes de cada cita.',
        extra: OutlinedButton.icon(
            onPressed: _cargarEjemplo, icon: const Icon(Icons.auto_awesome), label: const Text('Cargar un ejemplo')),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text('Hoy, ${fechaLarga(ahora)}', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (tomas.isNotEmpty) ...[
          Card(
            color: esquema.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hechas == tomas.length ? '¡Listo por hoy! 🎉' : 'Tomas de hoy: $hechas de ${tomas.length}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: hechas / tomas.length, minHeight: 10),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          for (final t in tomas) _filaToma(t),
        ],
        if (proximas.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Próxima cita', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          _tarjetaCita(proximas.first, destacada: true),
        ],
      ],
    );
  }

  Widget _filaToma(Toma t) {
    final esquema = Theme.of(context).colorScheme;
    final (color, icono, texto) = switch (t.estado) {
      EstadoToma.tomada => (Colors.green, Icons.check_circle, 'Tomado'),
      EstadoToma.atrasada => (esquema.error, Icons.error_outline, 'Atrasado'),
      EstadoToma.pendiente => (esquema.outline, Icons.radio_button_unchecked, 'Pendiente'),
    };
    final hecha = t.estado == EstadoToma.tomada;
    return Card(
      child: ListTile(
        onTap: () => _marcar(t),
        leading: Text(hhmm(t.minuto),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: hecha ? esquema.outline : null)),
        title: Text(t.remedio.nombre,
            style: TextStyle(decoration: hecha ? TextDecoration.lineThrough : null)),
        subtitle: Text([t.remedio.dosis, t.remedio.nota].where((s) => s.isNotEmpty).join(' · ')),
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icono, color: color),
          Text(texto, style: TextStyle(fontSize: 11, color: color)),
        ]),
      ),
    );
  }

  // ---------- Pestaña Remedios ----------

  Widget _listaRemedios() {
    if (remedios.isEmpty) {
      return _vacio(Icons.medication_outlined, 'Sin remedios', 'Usa "Nuevo remedio" para agregar el primero.');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final r in remedios)
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _editarRemedio(r),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.medication, color: verde),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(r.nombre, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                    const Icon(Icons.edit_outlined, size: 18),
                  ]),
                  if (r.dosis.isNotEmpty || r.nota.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 34),
                      child: Text([r.dosis, r.nota].where((s) => s.isNotEmpty).join(' · ')),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 34),
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final h in r.horas)
                        Chip(
                            avatar: const Icon(Icons.schedule, size: 16),
                            label: Text(hhmm(h)),
                            visualDensity: VisualDensity.compact),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
      ],
    );
  }

  // ---------- Pestaña Citas ----------

  Widget _listaCitas() {
    if (citas.isEmpty) {
      return _vacio(Icons.event_outlined, 'Sin citas', 'Usa "Nueva cita" para agendar un control o examen.');
    }
    final proximas = proximasCitas(citas, ahora), pasadas = citasPasadas(citas, ahora);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (proximas.isNotEmpty) ...[
          Text('Próximas', style: Theme.of(context).textTheme.titleMedium),
          for (final c in proximas) _tarjetaCita(c),
        ],
        if (pasadas.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Anteriores', style: Theme.of(context).textTheme.titleMedium),
          for (final c in pasadas) Opacity(opacity: 0.55, child: _tarjetaCita(c)),
        ],
      ],
    );
  }

  Widget _tarjetaCita(Cita c, {bool destacada = false}) {
    final esquema = Theme.of(context).colorScheme;
    final pasada = !c.fecha.isAfter(ahora);
    return Card(
      color: destacada ? esquema.secondaryContainer : null,
      child: ListTile(
        onTap: () => _editarCita(c),
        leading: CircleAvatar(
          backgroundColor: esquema.primary,
          foregroundColor: esquema.onPrimary,
          child: Text('${c.fecha.day}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        title: Text(c.titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text([fechaHora(c.fecha), c.lugar, c.nota].where((s) => s.isNotEmpty).join('\n')),
        isThreeLine: c.lugar.isNotEmpty || c.nota.isNotEmpty,
        trailing: pasada
            ? null
            : Text(faltaPara(ahora, c.fecha),
                style: TextStyle(color: esquema.primary, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _vacio(IconData icono, String titulo, String texto, {Widget? extra}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 72, color: verde),
          const SizedBox(height: 12),
          Text(titulo, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(texto, textAlign: TextAlign.center),
          if (extra != null) ...[const SizedBox(height: 20), extra],
        ]),
      ),
    );
  }
}

/// Lo que devuelve un formulario: el valor editado o la orden de borrarlo.
class _Resultado<T> {
  final T valor;
  final bool borrar;
  const _Resultado(this.valor, {this.borrar = false});
}

Future<bool> _confirmarBorrar(BuildContext context, String que) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('¿Borrar $que?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
        ],
      ),
    ) ??
    false;

// ---------- Formulario de remedio ----------

class FormRemedio extends StatefulWidget {
  final Remedio? remedio;
  final int Function() nuevoId;
  const FormRemedio({super.key, this.remedio, required this.nuevoId});

  @override
  State<FormRemedio> createState() => _FormRemedioState();
}

class _FormRemedioState extends State<FormRemedio> {
  late final nombre = TextEditingController(text: widget.remedio?.nombre);
  late final dosis = TextEditingController(text: widget.remedio?.dosis);
  late final nota = TextEditingController(text: widget.remedio?.nota);
  late List<int> horas = [...?widget.remedio?.horas];
  String? error;

  Future<int?> _elegirHora(int inicial) async {
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: inicial ~/ 60, minute: inicial % 60));
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _agregarHora() async {
    final h = await _elegirHora(horas.isEmpty ? 8 * 60 : (horas.last + 60) % 1440);
    if (h != null) setState(() => horas = ordenarHoras([...horas, h]));
  }

  Future<void> _cadaHoras() async {
    final cada = await showDialog<int>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('¿Cada cuántas horas?'),
        children: [
          for (final n in [4, 6, 8, 12, 24])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, n),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(n == 24 ? 'Una vez al día' : 'Cada $n horas (${24 ~/ n} veces al día)',
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
        ],
      ),
    );
    if (cada == null || !mounted) return;
    final inicio = await _elegirHora(8 * 60);
    if (inicio != null) setState(() => horas = horasCada(inicio, cada));
  }

  void _guardar() {
    if (nombre.text.trim().isEmpty) return setState(() => error = 'Escribe el nombre del remedio.');
    if (horas.isEmpty) return setState(() => error = 'Agrega al menos una hora.');
    Navigator.pop(
      context,
      _Resultado(Remedio(
        id: widget.remedio?.id ?? widget.nuevoId(),
        nombre: nombre.text.trim(),
        dosis: dosis.text.trim(),
        horas: horas,
        nota: nota.text.trim(),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.remedio != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar remedio' : 'Nuevo remedio'),
        actions: [
          if (editando)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await _confirmarBorrar(context, widget.remedio!.nombre) && context.mounted) {
                  Navigator.pop(context, _Resultado(widget.remedio!, borrar: true));
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(
            vertical: 16, horizontal: MediaQuery.sizeOf(context).width > 640 ? (MediaQuery.sizeOf(context).width - 600) / 2 : 16),
        children: [
          TextField(
            controller: nombre,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej: Paracetamol 500 mg'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: dosis,
            decoration: const InputDecoration(labelText: 'Dosis', hintText: 'Ej: 1 comprimido, 10 ml'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: nota,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nota (opcional)', hintText: 'Ej: con comida'),
          ),
          const SizedBox(height: 20),
          Text('Horario (todos los días)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final h in horas)
              InputChip(
                avatar: const Icon(Icons.schedule, size: 18),
                label: Text(hhmm(h), style: const TextStyle(fontSize: 16)),
                onDeleted: () => setState(() => horas.remove(h)),
              ),
            if (horas.isEmpty) const Text('Aún no hay horas.'),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _agregarHora, icon: const Icon(Icons.add_alarm), label: const Text('Agregar hora'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _cadaHoras, icon: const Icon(Icons.repeat), label: const Text('Cada X horas'))),
          ]),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _guardar,
            icon: const Icon(Icons.check),
            label: const Padding(padding: EdgeInsets.all(12), child: Text('Guardar')),
          ),
        ],
      ),
    );
  }
}

// ---------- Formulario de cita ----------

class FormCita extends StatefulWidget {
  final Cita? cita;
  final int Function() nuevoId;
  const FormCita({super.key, this.cita, required this.nuevoId});

  @override
  State<FormCita> createState() => _FormCitaState();
}

class _FormCitaState extends State<FormCita> {
  late final titulo = TextEditingController(text: widget.cita?.titulo);
  late final lugar = TextEditingController(text: widget.cita?.lugar);
  late final nota = TextEditingController(text: widget.cita?.nota);
  late DateTime fecha = widget.cita?.fecha ?? _manana();
  late int avisoMin = widget.cita?.avisoMin ?? 60;
  String? error;

  static DateTime _manana() {
    final h = DateTime.now();
    return DateTime(h.year, h.month, h.day + 1, 9, 0);
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: fecha,
      firstDate: DateTime(hoy.year - 1),
      lastDate: DateTime(hoy.year + 3),
    );
    if (d != null) setState(() => fecha = DateTime(d.year, d.month, d.day, fecha.hour, fecha.minute));
  }

  Future<void> _elegirHora() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(fecha));
    if (t != null) setState(() => fecha = DateTime(fecha.year, fecha.month, fecha.day, t.hour, t.minute));
  }

  void _guardar() {
    if (titulo.text.trim().isEmpty) return setState(() => error = 'Escribe qué cita es.');
    Navigator.pop(
      context,
      _Resultado(Cita(
        id: widget.cita?.id ?? widget.nuevoId(),
        titulo: titulo.text.trim(),
        lugar: lugar.text.trim(),
        fecha: fecha,
        avisoMin: avisoMin,
        nota: nota.text.trim(),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.cita != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar cita' : 'Nueva cita'),
        actions: [
          if (editando)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await _confirmarBorrar(context, 'la cita') && context.mounted) {
                  Navigator.pop(context, _Resultado(widget.cita!, borrar: true));
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(
            vertical: 16, horizontal: MediaQuery.sizeOf(context).width > 640 ? (MediaQuery.sizeOf(context).width - 600) / 2 : 16),
        children: [
          TextField(
            controller: titulo,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: '¿Qué cita es?', hintText: 'Ej: Control cardiólogo'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: lugar,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Lugar (opcional)', hintText: 'Ej: CESFAM, box 4'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _elegirFecha,
                icon: const Icon(Icons.calendar_month),
                label: Text('${fecha.day}/${fecha.month}/${fecha.year}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _elegirHora,
                icon: const Icon(Icons.schedule),
                label: Text(hhmm(minutosDelDia(fecha))),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(fechaHora(fecha), style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: avisoMin,
            decoration: const InputDecoration(labelText: 'Avisarme', prefixIcon: Icon(Icons.notifications_outlined)),
            items: [
              for (final e in opcionesAviso.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => avisoMin = v ?? 60),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: nota,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nota (opcional)', hintText: 'Ej: ir en ayunas'),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _guardar,
            icon: const Icon(Icons.check),
            label: const Padding(padding: EdgeInsets.all(12), child: Text('Guardar')),
          ),
        ],
      ),
    );
  }
}
