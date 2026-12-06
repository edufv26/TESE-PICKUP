import 'dart:async';
import 'dart:convert';
import 'dart:io';

class WebSocketService {
  WebSocket? _socket;
  StreamSubscription? _subscription;
  Timer? _reconnectTimer;

  bool _cierreManual = false;
  bool _reconectarAutomaticamente = false;
  String? _ultimaUrl;
  String? _ultimoToken;

  static const String defaultAwsWsUrl =
      'wss://tu-api-id.execute-api.us-east-1.amazonaws.com/production';

  final StreamController> _mensajesController =
      StreamController>.broadcast();

  final StreamController<String> _estadoController =
      StreamController<String>.broadcast();

  Stream> get mensajesStream => _mensajesController.stream;
  Stream<String> get estadoStream => _estadoController.stream;

  bool get estaConectado => _socket != null;

  /// Conecta a AWS (`wss://`) o al servidor local (`ws://IP:PUERTO/ruta`).
  /// Usa [autoReconnect: true] si quieres que reintente solo ante cortes de red.
  Future<void> conectar({
    String? url,
    String? token,
    bool autoReconnect = false,
  }) async {
    _cierreManual = false;
    _reconectarAutomaticamente = autoReconnect;
    _reconnectTimer?.cancel();

    final baseUrl =
        (url == null || url.trim().isEmpty) ? defaultAwsWsUrl : url.trim();
    _ultimaUrl = baseUrl;
    _ultimoToken = token;

    await _cerrarSocketActual(emitirEstado: false);

    final uri = Uri.parse(baseUrl);
    final uriFinal = (token != null && token.isNotEmpty)
        ? uri.replace(queryParameters: {...uri.queryParameters, 'token': token})
        : uri;

    _estadoController.add('Conectando a $uriFinal...');

    try {
      _socket = await WebSocket.connect(uriFinal.toString());
      _estadoController.add('Conectado en tiempo real');

      _subscription = _socket!.listen(
        (rawMessage) {
          final text = rawMessage.toString();
          try {
            final decoded = jsonDecode(text);
            if (decoded is Map<String, dynamic>) {
              _mensajesController.add(decoded);
            } else {
              _mensajesController.add({'tipo': 'RAW', 'payload': decoded});
            }
          } catch (_) {
            _mensajesController.add({'tipo': 'TEXTO', 'mensaje': text});
          }
        },
        onError: (error) {
          _estadoController.add('Error en WebSocket: $error');
          _socket = null;
          _programarReconexion();
        },
        onDone: () {
          _socket = null;
          if (_cierreManual) {
            _estadoController.add('Desconectado');
          } else {
            _estadoController.add('Conexión cerrada por el servidor');
            _programarReconexion();
          }
        },
      );
    } catch (e) {
      _estadoController.add('Error al conectar: $e');
      _socket = null;
      _programarReconexion();
    }
  }

  void _programarReconexion() {
    if (_cierreManual || !_reconectarAutomaticamente) return;
    _reconnectTimer?.cancel();
    _estadoController.add('Reintentando conexión en 3 segundos...');
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (!_cierreManual && _reconectarAutomaticamente) {
        conectar(
          url: _ultimaUrl,
          token: _ultimoToken,
          autoReconnect: true,
        );
      }
    });
  }

  /// Envía un JSON crudo por el socket abierto.
  void enviarMensaje(String mensajeJson) {
    if (_socket != null) {
      _socket!.add(mensajeJson);
    } else {
      _estadoController.add('No hay conexión activa para enviar mensaje');
    }
  }

  /// Envía un evento con `action` (compatible con `$request.body.action` en AWS API Gateway).
  void enviarEvento({
    required String action,
    Map<String, dynamic> datos = const {},
  }) {
    final payload = jsonEncode({
      'action': action,
      ...datos,
      'timestamp': DateTime.now().toIso8601String(),
    });
    enviarMensaje(payload);
  }

  /// Atajo para actualizar el estado de un pedido en tiempo real.
  void actualizarEstadoPedido({
    required String pedidoId,
    required String estado,
    String action = 'actualizarEstado',
  }) {
    enviarEvento(
      action: action,
      datos: {
        'pedidoId': pedidoId,
        'estado': estado,
      },
    );
  }

  /// Cierra la conexión de forma intencional (no dispara reconexión automática).
  Future<void> desconectar() async {
    _cierreManual = true;
    _reconnectTimer?.cancel();
    await _cerrarSocketActual(emitirEstado: true);
  }

  Future<void> _cerrarSocketActual({required bool emitirEstado}) async {
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    if (emitirEstado) {
      _estadoController.add('Desconectado');
    }
  }

  Future<void> dispose() async {
    await desconectar();
    await _mensajesController.close();
    await _estadoController.close();
  }
} //nuevo