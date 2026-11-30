import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'duel_transport.dart';

/// Talks to the duel server over one WebSocket.
///
/// The server is the only authority: it owns the room, the board seed, who
/// joined, and the first claim on the win. This class just relays the game's
/// messages and turns the room snapshots back into [DuelRoom]s.
class WsDuelTransport implements DuelTransport {
  WsDuelTransport(this.url, {this.roomSize = 6});

  /// Full socket URL, e.g. `wss://host/ws`.
  final String url;
  final int roomSize;

  final _random = Random();
  final Map<String, Completer<Map<String, dynamic>?>> _pending = {};
  final Map<String, StreamController<DuelRoom>> _rooms = {};
  final Map<String, DuelRoom> _latest = {};

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Completer<String>? _welcome;
  Timer? _keepAlive;
  String? _userId;
  int _nextRequest = 0;
  bool _disposed = false;

  static const _timeout = Duration(seconds: 12);

  @override
  bool get available => url.isNotEmpty;

  @override
  String? get userId => _userId;

  @override
  Future<String> signIn() async {
    if (_userId != null) return _userId!;
    await _connect();
    final id = await _welcome!.future.timeout(
      _timeout,
      onTimeout: () => throw const DuelTransportException(
        'The duel server did not answer. Check your connection and try again.',
      ),
    );
    _userId = id;
    return id;
  }

  Future<void> _connect() async {
    if (_disposed) {
      throw const DuelTransportException('This duel session was closed.');
    }
    if (_channel != null) return;
    if (url.isEmpty) {
      throw const DuelTransportException(
        'Online duels are not configured in this build.',
      );
    }
    final channel = WebSocketChannel.connect(Uri.parse(url));
    try {
      await channel.ready.timeout(_timeout);
    } on TimeoutException {
      throw const DuelTransportException(
        'Could not reach the duel server. Check your connection and try again.',
      );
    } catch (error) {
      throw DuelTransportException('Could not reach the duel server: $error');
    }
    _channel = channel;
    _welcome = Completer<String>();
    _sub = channel.stream.listen(
      _onMessage,
      onError: (Object error) => _dropConnection('$error'),
      onDone: () => _dropConnection('The connection to the duel server closed.'),
      cancelOnError: false,
    );
    // Keeps proxies from closing an idle socket mid-lobby.
    _keepAlive = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _sendRaw({'type': 'ping'}),
    );
  }

  void _onMessage(dynamic data) {
    if (data is! String) return;
    Map<String, dynamic> message;
    try {
      message = jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (message['type']) {
      case 'welcome':
        final id = message['player_id'];
        if (id is String && _welcome != null && !_welcome!.isCompleted) {
          _welcome!.complete(id);
        }
      case 'room':
        final raw = message['room'];
        if (raw is Map<String, dynamic>) {
          final room = DuelRoom.fromMap(raw);
          _latest[room.id] = room;
          _rooms[room.id]?.add(room);
        }
      case 'ok':
        final id = message['id'];
        if (id is String) {
          _pending.remove(id)?.complete(message);
        }
      case 'error':
        final id = message['id'];
        final text = '${message['message'] ?? 'The server rejected that.'}';
        if (id is String) {
          _pending.remove(id)?.completeError(DuelTransportException(text));
        }
      case 'ping':
        _sendRaw({'type': 'pong'});
      case 'pong':
        break;
    }
  }

  void _dropConnection(String reason) {
    _keepAlive?.cancel();
    _keepAlive = null;
    _channel = null;
    _userId = null;
    _welcome = null;
    final error = DuelTransportException(reason);
    for (final completer in _pending.values) {
      if (!completer.isCompleted) completer.completeError(error);
    }
    _pending.clear();
    for (final controller in _rooms.values) {
      if (!controller.isClosed) controller.addError(error);
    }
    _sub?.cancel();
    _sub = null;
  }

  void _sendRaw(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null) return;
    channel.sink.add(jsonEncode(message));
  }

  Future<Map<String, dynamic>> _request(
    String type, [
    Map<String, dynamic> fields = const {},
  ]) async {
    await _connect();
    final id = 'r${_nextRequest++}';
    final completer = Completer<Map<String, dynamic>?>();
    _pending[id] = completer;
    _sendRaw({'type': type, 'id': id, ...fields});
    try {
      final reply = await completer.future.timeout(_timeout);
      return reply ?? const {};
    } on TimeoutException {
      _pending.remove(id);
      throw DuelTransportException(
        'The duel server did not answer the $type request.',
      );
    }
  }

  DuelRoom _roomFrom(Map<String, dynamic> reply) {
    final raw = reply['room'];
    if (raw is Map<String, dynamic>) {
      final room = DuelRoom.fromMap(raw);
      _latest[room.id] = room;
      return room;
    }
    if (raw is Map) {
      final room = DuelRoom.fromMap(
        raw.map((key, value) => MapEntry('$key', value)),
      );
      _latest[room.id] = room;
      return room;
    }
    throw const DuelTransportException('The server returned no room.');
  }

  int get _seed => _random.nextInt(1 << 31);

  @override
  Future<DuelRoom> quickMatch() async {
    final reply = await _request('quick', {
      'seed': _seed,
      'size': roomSize,
    });
    return _roomFrom(reply);
  }

  @override
  Future<DuelRoom> createRoom() async {
    final reply = await _request('create', {
      'seed': _seed,
      'size': roomSize,
    });
    return _roomFrom(reply);
  }

  @override
  Future<DuelRoom?> joinRoom(String code) async {
    final reply = await _request('join', {'code': code.trim()});
    final raw = reply['room'];
    if (raw == null) return null;
    return _roomFrom(reply);
  }

  @override
  Future<DuelRoom?> fetch(String roomId) async {
    final reply = await _request('fetch', {'room_id': roomId});
    final raw = reply['room'];
    if (raw == null) return null;
    return _roomFrom(reply);
  }

  @override
  Stream<DuelRoom> watch(String roomId) {
    return _rooms
        .putIfAbsent(roomId, () {
          final controller = StreamController<DuelRoom>.broadcast();
          controller.onListen = () {
            final latest = _latest[roomId];
            if (latest != null) {
              controller.add(latest);
            } else {
              unawaited(
                fetch(roomId).then((room) {
                  if (room != null && !controller.isClosed) {
                    controller.add(room);
                  }
                }).catchError((Object error) {
                  if (!controller.isClosed) controller.addError(error);
                }),
              );
            }
          };
          return controller;
        })
        .stream;
  }

  @override
  Future<void> reportProgress(
    String roomId, {
    required int cleared,
    required int hearts,
  }) async {
    _sendRaw({
      'type': 'progress',
      'room_id': roomId,
      'cleared': cleared,
      'hearts': hearts,
    });
  }

  @override
  Future<void> finish(String roomId, {required int timeMs}) async {
    _sendRaw({'type': 'finish', 'room_id': roomId, 'time_ms': timeMs});
  }

  @override
  Future<void> resign(String roomId) async {
    _sendRaw({'type': 'resign', 'room_id': roomId});
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _keepAlive?.cancel();
    _keepAlive = null;
    final room = _latest.values.where((r) => r.isWaiting).toList();
    for (final entry in room) {
      _sendRaw({'type': 'leave', 'room_id': entry.id});
    }
    await _sub?.cancel();
    _sub = null;
    for (final controller in _rooms.values) {
      if (!controller.isClosed) await controller.close();
    }
    _rooms.clear();
    await _channel?.sink.close();
    _channel = null;
  }
}
