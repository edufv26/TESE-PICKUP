import 'package:flutter_test/flutter_test.dart';

class AuthServiceQa {
  static const String dominioPermitido = '@tese.edu.mx';

  static bool validarCorreoInstitucional(String correo) {
    final normalizado = correo.trim().toLowerCase();
    return normalizado.endsWith(dominioPermitido) &&
        normalizado.length > dominioPermitido.length;
  }

  static String resolverRol(String correo) {
    final normalizado = correo.trim().toLowerCase();
    if (!validarCorreoInstitucional(normalizado)) {
      throw FormatException('Solo se permiten correos institucionales $dominioPermitido');
    }
    if (normalizado.startsWith('cocina.') || normalizado.startsWith('kds.')) {
      return 'operador_cafeteria';
    }
    if (normalizado.startsWith('admin.')) {
      return 'administrador';
    }
    return 'estudiante';
  }
}

class SlotPickupManager {
  final int capacidadMaximaPorSlot;
  final Map<String, int> _reservasPorSlot = {};

  SlotPickupManager({this.capacidadMaximaPorSlot = 15});

  int disponiblesEnSlot(String horarioSlot) {
    final ocupados = _reservasPorSlot[horarioSlot] ?? 0;
    final restantes = capacidadMaximaPorSlot - ocupados;
    return restantes < 0 ? 0 : restantes;
  }

  bool intentarReservar(String horarioSlot, int cantidad) {
    if (cantidad <= 0) return false;
    final disponibles = disponiblesEnSlot(horarioSlot);
    if (cantidad > disponibles) {
      return false;
    }
    _reservasPorSlot[horarioSlot] =
        (_reservasPorSlot[horarioSlot] ?? 0) + cantidad;
    return true;
  }
}

void main() {
  group('RF01 - Validacion de acceso institucional TESE', () {
    test('Acepta correo de alumno y asigna rol estudiante', () {
      expect(AuthServiceQa.validarCorreoInstitucional('202310123@tese.edu.mx'), isTrue);
      expect(AuthServiceQa.resolverRol('202310123@tese.edu.mx'), equals('estudiante'));
    });

    test('Asigna rol operador_cafeteria a cuentas de cocina', () {
      expect(AuthServiceQa.resolverRol('cocina.edificio_a@tese.edu.mx'), equals('operador_cafeteria'));
    });

    test('Rechaza correos externos y lanza FormatException', () {
      expect(AuthServiceQa.validarCorreoInstitucional('usuario@gmail.com'), isFalse);
      expect(
        () => AuthServiceQa.resolverRol('usuario@gmail.com'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('RF03 - Control de cupo por franja horaria Pickup', () {
    test('Permite reservas hasta llenar el cupo y bloquea excedentes', () {
      final manager = SlotPickupManager(capacidadMaximaPorSlot: 3);

      expect(manager.intentarReservar('11:20', 2), isTrue);
      expect(manager.disponiblesEnSlot('11:20'), equals(1));

      expect(manager.intentarReservar('11:20', 2), isFalse);
      expect(manager.disponiblesEnSlot('11:20'), equals(1));

      expect(manager.intentarReservar('11:20', 1), isTrue);
      expect(manager.disponiblesEnSlot('11:20'), equals(0));
    });
  });
}
