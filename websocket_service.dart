import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  // URL por defecto de AWS API Gateway (wss://). Se puede cambiar al llamar conectar().
  static const String defaultAwsWsUrl =
      'wss://tu-api-id.execute-api.us-east-1.amazonaws.com/production';

  final StreamController> _mensajesController =
      StreamController>.broadcast();

  final StreamController<String> _estadoController =
      StreamController<String>.broadcast();

  Stream> get mensajesStream => _mensajesController.stream;
  Stream<String> get estadoStream => _estadoController.stream;

  bool get estaConectado => _channel != null;

  void conectar({String? url, String? token}) {
    desconectar();

    final baseUrl =
        (url == null || url.trim().isEmpty) ? defaultAwsWsUrl : url.trim();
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

  void enviarMensaje(String mensajeJson) {
    if (_channel != null) {
      _channel!.sink.add(mensajeJson);
    } else {
      _estadoController.add('Sin conexión activa para enviar mensaje');
    }
  }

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