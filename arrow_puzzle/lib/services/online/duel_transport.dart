/// Online duel plumbing.
///
/// The game only talks to [DuelTransport], so the UI and the puzzle code stay
/// free of any specific backend. [WsDuelTransport] is the shipping
/// implementation; [MemoryDuelTransport] is an in-process pair used by tests.
library;

/// One room, as the server sees it.
class DuelRoom {
  const DuelRoom({
    required this.id,
    required this.code,
    required this.seed,
    required this.size,
    required this.status,
    required this.hostId,
    this.guestId,
    this.hostCleared = 0,
    this.guestCleared = 0,
    this.hostHearts = 3,
    this.guestHearts = 3,
    this.winnerId,
    this.startedAt,
  });

  final String id;
  final String code;
  final int seed;
  final int size;

  /// `waiting`, `playing`, `finished` or `abandoned`.
  final String status;
  final String hostId;
  final String? guestId;
  final int hostCleared;
  final int guestCleared;
  final int hostHearts;
  final int guestHearts;
  final String? winnerId;
  final DateTime? startedAt;

  bool get isWaiting => status == 'waiting';
  bool get isPlaying => status == 'playing';
  bool get isFinished => status == 'finished';

  bool hasPlayer(String userId) => hostId == userId || guestId == userId;

  /// How many arrows [userId] has cleared, or 0 if they are not in the room.
  int clearedBy(String userId) => userId == hostId
      ? hostCleared
      : userId == guestId
      ? guestCleared
      : 0;

  int heartsOf(String userId) => userId == hostId
      ? hostHearts
      : userId == guestId
      ? guestHearts
      : 0;

  String? opponentOf(String userId) {
    if (userId == hostId) return guestId;
    if (userId == guestId) return hostId;
    return null;
  }

  factory DuelRoom.fromMap(Map<String, dynamic> json) {
    return DuelRoom(
      id: json['id'] as String,
      code: (json['code'] as String?) ?? '',
      seed: (json['seed'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? 6,
      status: (json['status'] as String?) ?? 'waiting',
      hostId: json['host_id'] as String,
      guestId: json['guest_id'] as String?,
      hostCleared: (json['host_cleared'] as num?)?.toInt() ?? 0,
      guestCleared: (json['guest_cleared'] as num?)?.toInt() ?? 0,
      hostHearts: (json['host_hearts'] as num?)?.toInt() ?? 3,
      guestHearts: (json['guest_hearts'] as num?)?.toInt() ?? 3,
      winnerId: json['winner_id'] as String?,
      startedAt: json['started_at'] == null
          ? null
          : DateTime.tryParse('${json['started_at']}'),
    );
  }
}

class DuelTransportException implements Exception {
  const DuelTransportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A transport for builds with no backend: it reports itself unavailable so
/// the lobby shows an explanation instead of a crash.
class OfflineDuelTransport implements DuelTransport {
  const OfflineDuelTransport();

  static const _message = 'Online duels are not configured in this build.';

  @override
  bool get available => false;

  @override
  String? get userId => null;

  @override
  Future<String> signIn() async => throw const DuelTransportException(_message);

  @override
  Future<DuelRoom> quickMatch() async =>
      throw const DuelTransportException(_message);

  @override
  Future<DuelRoom> createRoom() async =>
      throw const DuelTransportException(_message);

  @override
  Future<DuelRoom?> joinRoom(String code) async => null;

  @override
  Future<DuelRoom?> fetch(String roomId) async => null;

  @override
  Stream<DuelRoom> watch(String roomId) => const Stream.empty();

  @override
  Future<void> reportProgress(
    String roomId, {
    required int cleared,
    required int hearts,
  }) async {}

  @override
  Future<void> finish(String roomId, {required int timeMs}) async {}

  @override
  Future<void> resign(String roomId) async {}

  @override
  Future<void> dispose() async {}
}

/// Everything the online lobby and race need from a backend.
abstract class DuelTransport {
  /// False when no backend is configured, so the UI can explain itself.
  bool get available;

  /// Signs the player in (anonymously) and returns their stable id.
  Future<String> signIn();

  String? get userId;

  /// Joins the open queue, or opens a room and waits in it.
  Future<DuelRoom> quickMatch();

  /// Opens a private room with a short code the player can share.
  Future<DuelRoom> createRoom();

  /// Joins [code], or returns null when the code is unknown or already taken.
  Future<DuelRoom?> joinRoom(String code);

  Future<DuelRoom?> fetch(String roomId);

  Stream<DuelRoom> watch(String roomId);

  Future<void> reportProgress(
    String roomId, {
    required int cleared,
    required int hearts,
  });

  /// Claims the win. The server keeps the first claim.
  Future<void> finish(String roomId, {required int timeMs});

  /// Leaves a live race, handing the win to the other player.
  Future<void> resign(String roomId);

  Future<void> dispose();
}
