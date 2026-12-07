import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class TarjetaPlatilloKds extends StatefulWidget {
  final String nombre;
  final int precioCentavos;
  final ValueChanged<bool>? onCambioDisponibilidad;

  const TarjetaPlatilloKds({
    super.key,
    required this.nombre,
    required this.precioCentavos,
    this.onCambioDisponibilidad,
  });

  @override
  State<TarjetaPlatilloKds> createState() => _TarjetaPlatilloKdsState();
}

class _TarjetaPlatilloKdsState extends State<TarjetaPlatilloKds> {
  bool _disponible = true;

  void _alternarAgotado() {
    setState(() {
      _disponible = !_disponible;
    });
    widget.onCambioDisponibilidad?.call(_disponible);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(widget.nombre),
        subtitle: Text(_disponible ? 'ESTADO: DISPONIBLE' : 'ESTADO: AGOTADO'),
        trailing: FilledButton(
          onPressed: _alternarAgotado,
          child: Text(_disponible ? 'Marcar Agotado' : 'Reactivar'),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('HU-F02: Cambiar platillo a AGOTADO en 1 tap y permitir reactivarlo',
      (WidgetTester tester) async {
    bool? ultimoEstado;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TarjetaPlatilloKds(
            nombre: 'Chilaquiles Verdes con Pollo',
            precioCentavos: 4500,
            onCambioDisponibilidad: (disponible) {
              ultimoEstado = disponible;
            },
          ),
        ),
      ),
    );

    expect(find.text('ESTADO: DISPONIBLE'), findsOneWidget);
    expect(find.text('Marcar Agotado'), findsOneWidget);

    await tester.tap(find.text('Marcar Agotado'));
    await tester.pump();

    expect(find.text('ESTADO: AGOTADO'), findsOneWidget);
    expect(find.text('Reactivar'), findsOneWidget);
    expect(ultimoEstado, isFalse);

    await tester.tap(find.text('Reactivar'));
    await tester.pump();

    expect(find.text('ESTADO: DISPONIBLE'), findsOneWidget);
    expect(ultimoEstado, isTrue);
  });
}
