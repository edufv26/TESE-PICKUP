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
  String _ultimoEstado = 'Desconectado';
  String? _pedidoSuscrito;

  final List> _historialEventos = [];
  static const int _maxHistorial = 50;

  static const String defaultAwsWsUrl =
      'wss://tu-api-id.execute-api.us-east-1.amazonaws.com/production';

  final StreamController> _mensajesController =
      StreamController>.broadcast();

  final StreamController<String> _estadoController =
      StreamController<String>.broadcast();

  Stream> get mensajesStream => _mensajesController.stream;
  Stream<String> get estadoStream => _estadoController.stream;

  bool get estaConectado => _socket != null;
  String get ultimoEstado => _ultimoEstado;
  String? get pedidoSuscrito => _pedidoSuscrito;
  List> get historialEventos =>
      List.unmodifiable(_historialEventos);

  void _emitirEstado(String estado) {
    _ultimoEstado = estado;
    if (!_estadoController.isClosed) {
      _estadoController.add(estado);
    }
  }

  void _registrarEvento(Map<String, dynamic> evento) {
    final enriquecido = {
      ...evento,
      'recibidoEn': DateTime.now().toIso8601String(),
    };
    _historialEventos.add(enriquecido);
    if (_historialEventos.length > _maxHistorial) {
      _historialEventos.removeAt(0);
    }
    if (!_mensajesController.isClosed) {
      _mensajesController.add(enriquecido);
    }
  }

  /// Conecta a AWS (`wss://`) o al servidor local (`ws://IP:PUERTO/ruta`).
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

    _emitirEstado('Conectando a $uriFinal...');

    try {
      _socket = await WebSocket.connect(uriFinal.toString());
      _emitirEstado('Conectado en tiempo real');

      if (_pedidoSuscrito != null && _pedidoSuscrito!.isNotEmpty) {
        suscribirPedido(_pedidoSuscrito!);
      }

      _subscription = _socket!.listen(
        (rawMessage) {
          final text = rawMessage.toString();
          try {
            final decoded = jsonDecode(text);
            if (decoded is Map<String, dynamic>) {
              _registrarEvento(decoded);
            } else {
              _registrarEvento({'tipo': 'RAW', 'payload': decoded});
            }
          } catch (_) {
            _registrarEvento({'tipo': 'TEXTO', 'mensaje': text});
          }
        },
        onError: (error) {
          _emitirEstado('Error en WebSocket: $error');
          _socket = null;
          _programarReconexion();
        },
        onDone: () {
          _socket = null;
          if (_cierreManual) {
            _emitirEstado('Desconectado');
          } else {
            _emitirEstado('Conexión cerrada por el servidor');
            _programarReconexion();
          }
        },
      );
    } catch (e) {
      _emitirEstado('Error al conectar: $e');
      _socket = null;
      _programarReconexion();
    }
  }

  void _programarReconexion() {
    if (_cierreManual || !_reconectarAutomaticamente) return;
    _reconnectTimer?.cancel();
    _emitirEstado('Reintentando conexión en 3 segundos...');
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
      _emitirEstado('No hay conexión activa para enviar mensaje');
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

  /// Suscribe el cliente actual a cambios de un pedido específico y re-envía si reconecta.
  void suscribirPedido(String pedidoId, {String action = 'suscribirPedido'}) {
    _pedidoSuscrito = pedidoId;
    enviarEvento(
      action: action,
      datos: {'pedidoId': pedidoId},
    );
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
      _emitirEstado('Desconectado');
    }
  }

  Future<void> dispose() async {
    await desconectar();
    await _mensajesController.close();
    await _estadoController.close();
  }
}//