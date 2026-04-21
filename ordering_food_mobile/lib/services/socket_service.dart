import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import 'token_storage.dart';

class SocketService {
  SocketService({required TokenStorage tokenStorage})
    : _tokenStorage = tokenStorage;

  final TokenStorage _tokenStorage;
  io.Socket? _socket;

  final _events = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _events.stream;

  Future<void> connect() async {
    if (_socket?.connected == true) return;
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) return;

    _socket?.dispose();

    _socket = io.io(AppConfig.socketUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
      'reconnectionAttempts': 10,
      'reconnectionDelay': 2000,
      'auth': {'token': token},
    });

    _socket!.on('connect', (_) {
      _events.add({'type': 'connect'});
    });

    _socket!.on('connect_error', (err) {
      _events.add({'type': 'connect_error', 'error': err.toString()});
    });

    _socket!.on('order.updated', (data) {
      _events.add({'type': 'order.updated', 'data': data});
    });

    _socket!.on('order.created', (data) {
      _events.add({'type': 'order.created', 'data': data});
    });

    _socket!.on('payment.updated', (data) {
      _events.add({'type': 'payment.updated', 'data': data});
    });

    _socket!.on('delivery.updated', (data) {
      _events.add({'type': 'delivery.updated', 'data': data});
    });

    _socket!.on('menu.stock_updated', (data) {
      _events.add({'type': 'menu.stock_updated', 'data': data});
    });

    _socket!.connect();
  }

  void joinOrder(String orderId) {
    _socket?.emit('join.order', orderId);
  }

  void leaveOrder(String orderId) {
    _socket?.emit('leave.order', orderId);
  }

  Future<void> disconnect() async {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
  }
}
