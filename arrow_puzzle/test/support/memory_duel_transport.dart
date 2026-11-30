import 'dart:async';

import 'package:arrow_puzzle/services/online/duel_transport.dart';

/// In-process stand-in for the Supabase project, used by tests.
///
/// Two [MemoryDuelTransport] clients on one [MemoryDuelServer] behave like two
/// phones: matchmaking, room codes, progress and the winner are all shared.
class MemoryDuelServer {
  final Map<String, DuelRoom> rooms = {};
  final Map<String, StreamController<DuelRoom>> _sinks = {};
  int _created = 0;

  DuelTransport client(String userId) => MemoryDuelTransport._(this, userId);

  DuelRoom _put(DuelRoom room) {
    rooms[room.id] = room;
    _sinks[room.id]?.add(room);
    return room;
  }

  Stream<DuelRoom> watch(String roomId) {
    final sink = _sinks.putIfAbsent(
      roomId,
      () => StreamController<DuelRoom>.broadcast(),
    );
    return Stream<DuelRoom>.multi((listener) {
      final current = rooms[roomId];
      if (current != null) listener.add(current);
      final sub = sink.stream.listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  DuelRoom _open(String hostId, int size, int seed) {
    _created++;
    final code = (100000 + _created * 1237 % 900000).toString();
    return _put(
      DuelRoom(
        id: 'room$_created',
        code: code,
        seed: seed,
        size: size,
        status: 'waiting',
        hostId: hostId,
        startedAt: null,
      ),
    );
  }

  DuelRoom _join(DuelRoom room, String guestId) => _put(
    DuelRoom(
      id: room.id,
      code: room.code,
      seed: room.seed,
      size: room.size,
      status: 'playing',
      hostId: room.hostId,
      guestId: guestId,
      hostCleared: room.hostCleared,
      guestCleared: room.guestCleared,
      hostHearts: room.hostHearts,
      guestHearts: room.guestHearts,
      startedAt: DateTime.now(),
    ),
  );

  DuelRoom _update(
    DuelRoom room, {
    int? hostCleared,
    int? guestCleared,
    int? hostHearts,
    int? guestHearts,
    String? winnerId,
    String? status,
  }) => _put(
    DuelRoom(
      id: room.id,
      code: room.code,
      seed: room.seed,
      size: room.size,
      status: status ?? room.status,
      hostId: room.hostId,
      guestId: room.guestId,
      hostCleared: hostCleared ?? room.hostCleared,
      guestCleared: guestCleared ?? room.guestCleared,
      hostHearts: hostHearts ?? room.hostHearts,
      guestHearts: guestHearts ?? room.guestHearts,
      winnerId: winnerId ?? room.winnerId,
      startedAt: room.startedAt,
    ),
  );
}

class MemoryDuelTransport implements DuelTransport {
  MemoryDuelTransport._(this.server, this._id);

  final MemoryDuelServer server;
  final String _id;
  int _seedCounter = 1000;

  @override
  bool get available => true;

  @override
  String? get userId => _id;

  @override
  Future<String> signIn() async => _id;

  @override
  Future<DuelRoom> quickMatch() async {
    for (final room in server.rooms.values.toList()) {
      if (room.isWaiting && room.hostId != _id) {
        return server._join(room, _id);
      }
    }
    server.rooms.removeWhere((_, room) => room.isWaiting && room.hostId == _id);
    return server._open(_id, 6, _seedCounter++);
  }

  @override
  Future<DuelRoom> createRoom() async {
    server.rooms.removeWhere((_, room) => room.isWaiting && room.hostId == _id);
    return server._open(_id, 6, _seedCounter++);
  }

  @override
  Future<DuelRoom?> joinRoom(String code) async {
    for (final room in server.rooms.values.toList()) {
      if (room.isWaiting && room.code == code && room.hostId != _id) {
        return server._join(room, _id);
      }
    }
    return null;
  }

  @override
  Future<DuelRoom?> fetch(String roomId) async => server.rooms[roomId];

  @override
  Stream<DuelRoom> watch(String roomId) => server.watch(roomId);

  @override
  Future<void> reportProgress(
    String roomId, {
    required int cleared,
    required int hearts,
  }) async {
    final room = server.rooms[roomId];
    if (room == null || !room.isPlaying) return;
    final mine = room.hostId == _id;
    server._update(
      room,
      hostCleared: mine ? cleared : null,
      guestCleared: mine ? null : cleared,
      hostHearts: mine ? hearts : null,
      guestHearts: mine ? null : hearts,
    );
  }

  @override
  Future<void> finish(String roomId, {required int timeMs}) async {
    final room = server.rooms[roomId];
    if (room == null) return;
    server._update(room, winnerId: room.winnerId ?? _id, status: 'finished');
  }

  @override
  Future<void> resign(String roomId) async {
    final room = server.rooms[roomId];
    if (room == null) return;
    if (room.isWaiting) {
      server._update(room, status: 'abandoned');
      return;
    }
    server._update(
      room,
      winnerId: room.winnerId ?? room.opponentOf(_id),
      status: 'finished',
    );
  }

  @override
  Future<void> dispose() async {}
}
