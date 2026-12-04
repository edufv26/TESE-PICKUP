import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  // URL por defecto de AWS API Gateway (wss://). Se puede sobrescribir al llamar conectar(url: ...).
  static const String defaultAwsWsUrl =
      'wss://tu-api-id.execute-api.us-east-1.amazonaws.com/production';

  final StreamController> _mensajesController =
      StreamController>.broadcast();

  final StreamController<String> _estadoController =
      StreamController<String>.broadcast();

  /// Escucha mensajes JSON ya parseados en tiempo real desde la UI o el controlador del pedido.
  Stream> get mensajesStream => _mensajesController.stream;

  /// Escucha cambios del estado de conexión ($connect / conectado / $disconnect / error).
  Stream<String> get estadoStream => _estadoController.stream;

  bool get estaConectado => _channel != null;

  /// Conecta a AWS (`wss://`) o al servidor local (por ejemplo `ws://192.168.1.50:8080/ws`)
  /// y adjunta opcionalmente un token de autenticación en la query string.
  void conectar({String? url, String? token}) {
    desconectar();

    final baseUrl = (url == null || url.trim().isEmpty) ? defaultAwsWsUrl : url.trim();
    final uri = Uri.parse(baseUrl);
    final uriFinal = (token != null && token.isNotEmpty)
        ? uri.replace(queryParameters: {...uri.queryParameters, 'token': token})
        : uri;

    _estadoController.add('Conectando ($uriFinal)...');

    try {
      _channel = WebSocketChannel.connect(uriFinal);
      _estadoController.add('Conectado en tiempo real');

      _subscription = _channel!.stream.listen(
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
          _limpiarCanal();
        },
        onDone: () {
          _estadoController.add('Conexión cerrada');
          _limpiarCanal();
        },
      );
    } catch (e) {
      _estadoController.add('Excepción al conectar: $e');
      _limpiarCanal();
    }
  }

  /// Envía un JSON crudo por el canal WebSocket.
  void enviarMensaje(String mensajeJson) {
    if (_channel != null) {
      _channel!.sink.add(mensajeJson);
    } else {
      _estadoController.add('Sin conexión activa para enviar mensaje');
    }
  }

  /// Envía un evento estructurado con `action` para enrutamiento en API Gateway (`$request.body.action`).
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

  /// Cierra la suscripción y el socket de forma segura (dispara `$disconnect` en AWS).
  void desconectar() {
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _limpiarCanal();
    _estadoController.add('Desconectado');
  }

  void _limpiarCanal() {
    _channel = null;
  }

  void dispose() {
    desconectar();
    _mensajesController.close();
    _estadoController.close();
  }
}
//feat(websockets): actualizar WebSocketService para AWS y eventos JSON