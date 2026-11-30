/**
 * Arrow Puzzle — online 1v1 duel server.
 *
 * One Bun process, all state in memory. A room is created by quick match or by
 * a private six-digit code; the server owns the seed, who joined, progress and
 * the winner. Clients only render their own board and report progress.
 *
 * Deployed on Railway as a Function (single file, Bun runtime). Nothing here
 * touches the filesystem: restarting the service drops live rooms, which is
 * fine for casual duels.
 */

type Status = "waiting" | "playing" | "finished" | "abandoned";

interface Room {
  id: string;
  code: string;
  seed: number;
  size: number;
  status: Status;
  host_id: string;
  guest_id: string | null;
  host_cleared: number;
  guest_cleared: number;
  host_hearts: number;
  guest_hearts: number;
  winner_id: string | null;
  started_at: string | null;
  created_at: number;
  updated_at: number;
}

interface Player {
  id: string;
  socket: any;
  roomId: string | null;
  goneAt: number | null;
  messages: number;
  windowStart: number;
}

const rooms = new Map<string, Room>();
const byCode = new Map<string, string>();
const players = new Map<string, Player>();
const queue: string[] = [];
const MAX_ROOMS = 4000;

const now = () => Date.now();
const uid = () => crypto.randomUUID();

function newCode(): string {
  for (let i = 0; i < 300; i++) {
    const code = String(Math.floor(100000 + Math.random() * 900000));
    if (!byCode.has(code)) return code;
  }
  return String(Math.floor(100000 + Math.random() * 900000));
}

function publicRoom(room: Room) {
  return {
    id: room.id,
    code: room.code,
    seed: room.seed,
    size: room.size,
    status: room.status,
    host_id: room.host_id,
    guest_id: room.guest_id,
    host_cleared: room.host_cleared,
    guest_cleared: room.guest_cleared,
    host_hearts: room.host_hearts,
    guest_hearts: room.guest_hearts,
    winner_id: room.winner_id,
    started_at: room.started_at,
  };
}

function send(playerId: string, payload: unknown): void {
  const player = players.get(playerId);
  if (!player || !player.socket) return;
  try {
    player.socket.send(JSON.stringify(payload));
  } catch {
    // Socket is already gone; the close handler cleans up.
  }
}

function broadcast(room: Room): void {
  const body = JSON.stringify({ type: "room", room: publicRoom(room) });
  for (const id of [room.host_id, room.guest_id]) {
    if (!id) continue;
    const player = players.get(id);
    if (!player || !player.socket) continue;
    try {
      player.socket.send(body);
    } catch {
      // ignored, see send()
    }
  }
}

function createRoom(hostId: string, seed: number, size: number): Room {
  const room: Room = {
    id: uid(),
    code: newCode(),
    seed,
    size,
    status: "waiting",
    host_id: hostId,
    guest_id: null,
    host_cleared: 0,
    guest_cleared: 0,
    host_hearts: 3,
    guest_hearts: 3,
    winner_id: null,
    started_at: null,
    created_at: now(),
    updated_at: now(),
  };
  rooms.set(room.id, room);
  byCode.set(room.code, room.id);
  return room;
}

function startRace(room: Room): void {
  room.status = "playing";
  room.started_at = new Date().toISOString();
  room.updated_at = now();
}

function settle(room: Room, winnerId: string | null): void {
  if (room.status === "finished" || room.status === "abandoned") return;
  room.status = "finished";
  room.winner_id = winnerId;
  room.updated_at = now();
}

function clampInt(value: unknown, fallback: number, min: number, max: number) {
  const n = typeof value === "number" ? value : Number(value);
  if (!Number.isFinite(n)) return fallback;
  return Math.min(max, Math.max(min, Math.trunc(n)));
}

function roomOf(playerId: string): Room | null {
  const player = players.get(playerId);
  if (!player || !player.roomId) return null;
  return rooms.get(player.roomId) ?? null;
}

function dropRoom(room: Room): void {
  rooms.delete(room.id);
  if (room.code) byCode.delete(room.code);
}

const GRACE_MS = 10_000; // a dropped player loses the race after this long
const WAITING_TTL = 10 * 60_000;
const FINISHED_TTL = 15 * 60_000;
const GHOST_TTL = 90_000;

function cleanup(): void {
  const t = now();
  for (const room of [...rooms.values()]) {
    if (room.status === "waiting" && t - room.created_at > WAITING_TTL) {
      room.status = "abandoned";
      byCode.delete(room.code);
    }
    if (room.status === "playing") {
      const sides: [string, string | null][] = [
        [room.host_id, room.guest_id],
        [room.guest_id ?? "", room.host_id],
      ];
      for (const [id, other] of sides) {
        if (!id) continue;
        const player = players.get(id);
        if (player && player.goneAt === null) continue;
        const goneSince = player?.goneAt ?? room.updated_at;
        if (t - goneSince > GRACE_MS) settle(room, other);
      }
    }
    const finishedLongAgo =
      room.status === "finished" && t - room.updated_at > FINISHED_TTL;
    const abandoned = room.status === "abandoned";
    const empty =
      !players.get(room.host_id) &&
      (!room.guest_id || !players.get(room.guest_id));
    if (finishedLongAgo || abandoned || (empty && t - room.updated_at > 30_000)) {
      dropRoom(room);
      broadcast(room);
    }
  }
  for (const [id, player] of [...players.entries()]) {
    if (player.goneAt !== null && t - player.goneAt > GHOST_TTL) {
      players.delete(id);
    }
  }
  if (rooms.size > MAX_ROOMS) {
    // Under a flood: drop the oldest finished rooms first.
    const finished = [...rooms.values()]
      .filter((r) => r.status === "finished" || r.status === "abandoned")
      .sort((a, b) => a.updated_at - b.updated_at);
    for (const room of finished) {
      if (rooms.size <= MAX_ROOMS) break;
      dropRoom(room);
    }
  }
}

setInterval(cleanup, 3_000);

/** Handles one client message. Never throws: every failure is a reply. */
function handle(playerId: string, raw: string): void {
  const player = players.get(playerId);
  if (!player) return;

  const t = now();
  if (t - player.windowStart > 10_000) {
    player.windowStart = t;
    player.messages = 0;
  }
  if (++player.messages > 250) return;

  let msg: any;
  try {
    msg = JSON.parse(raw);
  } catch {
    return send(playerId, { type: "error", message: "Malformed message" });
  }
  if (!msg || typeof msg.type !== "string") return;
  const reqId = typeof msg.id === "string" ? msg.id : null;
  const ok = (extra: Record<string, unknown>) =>
    send(playerId, { type: "ok", id: reqId, ...extra });
  const fail = (message: string) =>
    send(playerId, { type: "error", id: reqId, message });

  switch (msg.type) {
    case "ping":
      return send(playerId, { type: "pong" });

    case "quick": {
      const seed = clampInt(
        msg.seed,
        Math.floor(Math.random() * 1e9),
        0,
        2 ** 31 - 1,
      );
      const size = clampInt(msg.size, 6, 4, 9);

      let partnerIndex = -1;
      for (let i = 0; i < queue.length; i++) {
        const qid = queue[i];
        if (qid === playerId) continue;
        const other = players.get(qid);
        const otherRoom = other?.roomId ? rooms.get(other.roomId) : undefined;
        if (
          other &&
          other.goneAt === null &&
          otherRoom &&
          otherRoom.status === "waiting"
        ) {
          partnerIndex = i;
          break;
        }
      }

      if (partnerIndex >= 0) {
        const partnerId = queue[partnerIndex];
        queue.splice(partnerIndex, 1);
        const mine = queue.indexOf(playerId);
        if (mine >= 0) queue.splice(mine, 1);
        const partner = players.get(partnerId)!;
        const room = rooms.get(partner.roomId!)!;
        room.guest_id = playerId;
        startRace(room);
        player.roomId = room.id;
        broadcast(room);
        return ok({ room: publicRoom(room) });
      }

      if (player.roomId) {
        const existing = rooms.get(player.roomId);
        if (existing && existing.status === "waiting") {
          if (!queue.includes(playerId)) queue.push(playerId);
          return ok({ room: publicRoom(existing) });
        }
        player.roomId = null;
      }

      const room = createRoom(playerId, seed, size);
      player.roomId = room.id;
      queue.push(playerId);
      broadcast(room);
      return ok({ room: publicRoom(room) });
    }

    case "create": {
      if (player.roomId) {
        const existing = rooms.get(player.roomId);
        if (existing && existing.status === "waiting") {
          return ok({ room: publicRoom(existing) });
        }
        player.roomId = null;
      }
      const seed = clampInt(
        msg.seed,
        Math.floor(Math.random() * 1e9),
        0,
        2 ** 31 - 1,
      );
      const size = clampInt(msg.size, 6, 4, 9);
      const room = createRoom(playerId, seed, size);
      player.roomId = room.id;
      broadcast(room);
      return ok({ room: publicRoom(room) });
    }

    case "join": {
      const code = String(msg.code ?? "").trim();
      const roomId = byCode.get(code);
      const room = roomId ? rooms.get(roomId) : undefined;
      const host = room ? players.get(room.host_id) : undefined;
      if (!room || room.status !== "waiting" || !host || host.goneAt !== null) {
        return ok({ room: null });
      }
      if (room.host_id === playerId) return ok({ room: publicRoom(room) });

      if (player.roomId) {
        const old = rooms.get(player.roomId);
        if (old && old.host_id === playerId && old.status === "waiting") {
          old.status = "abandoned";
          byCode.delete(old.code);
          old.updated_at = now();
          broadcast(old);
        }
      }
      const qi = queue.indexOf(playerId);
      if (qi >= 0) queue.splice(qi, 1);

      room.guest_id = playerId;
      startRace(room);
      player.roomId = room.id;
      broadcast(room);
      return ok({ room: publicRoom(room) });
    }

    case "fetch": {
      const room = rooms.get(String(msg.room_id ?? ""));
      return ok({ room: room ? publicRoom(room) : null });
    }

    case "progress": {
      const room = roomOf(playerId);
      if (!room || room.status !== "playing") return;
      const cleared = clampInt(msg.cleared, 0, 0, 400);
      const hearts = clampInt(msg.hearts, 3, 0, 3);
      if (room.host_id === playerId) {
        room.host_cleared = cleared;
        room.host_hearts = hearts;
      } else if (room.guest_id === playerId) {
        room.guest_cleared = cleared;
        room.guest_hearts = hearts;
      } else {
        return;
      }
      room.updated_at = now();
      broadcast(room);
      return;
    }

    case "finish": {
      const room = roomOf(playerId);
      if (!room || room.status !== "playing") return;
      if (!room.guest_id) return fail("No opponent yet");
      settle(room, playerId); // first claim wins
      broadcast(room);
      return;
    }

    case "resign": {
      const room = roomOf(playerId);
      if (!room) return;
      if (room.status === "waiting") {
        room.status = "abandoned";
        byCode.delete(room.code);
        room.updated_at = now();
        player.roomId = null;
        broadcast(room);
        return;
      }
      if (room.status !== "playing") return;
      const opponent =
        room.host_id === playerId ? room.guest_id : room.host_id;
      settle(room, opponent);
      broadcast(room);
      return;
    }

    case "leave": {
      const room = roomOf(playerId);
      if (!room) return;
      if (room.status === "waiting" && room.host_id === playerId) {
        room.status = "abandoned";
        byCode.delete(room.code);
        room.updated_at = now();
        broadcast(room);
      }
      player.roomId = null;
      return;
    }

    default:
      return fail("Unknown message type: " + String(msg.type));
  }
}

const port = Number(Bun.env.PORT ?? 8080);

const server = Bun.serve({
  port,
  // Long-lived sockets: we ping below to keep the proxy from idling us out.
  idleTimeout: 60,
  fetch(req, srv) {
    const url = new URL(req.url);
    if (url.pathname === "/ws") {
      const id = uid();
      const upgraded = srv.upgrade(req, { data: { id } });
      if (upgraded) return undefined;
      return new Response("Expected a WebSocket upgrade", { status: 426 });
    }
    if (url.pathname === "/health") {
      return Response.json({
        ok: true,
        rooms: rooms.size,
        players: players.size,
        queue: queue.length,
        uptime: Math.round(process.uptime()),
      });
    }
    return new Response(
      "Arrow Puzzle duel server. Connect to /ws for the duel protocol.\n",
      { headers: { "content-type": "text/plain" } },
    );
  },
  websocket: {
    open(ws) {
      const id = (ws.data as any).id as string;
      const player: Player = {
        id,
        socket: ws,
        roomId: null,
        goneAt: null,
        messages: 0,
        windowStart: now(),
      };
      players.set(id, player);
      ws.send(JSON.stringify({ type: "welcome", player_id: id }));
    },
    message(ws, message) {
      const id = (ws.data as any).id as string;
      handle(id, typeof message === "string" ? message : message.toString());
    },
    close(ws) {
      const id = (ws.data as any).id as string;
      const player = players.get(id);
      if (!player) return;
      player.goneAt = now();
      player.socket = null;
      const qi = queue.indexOf(id);
      if (qi >= 0) queue.splice(qi, 1);
      const room = player.roomId ? rooms.get(player.roomId) : null;
      if (room && room.status === "waiting" && room.host_id === id) {
        room.status = "abandoned";
        room.updated_at = now();
        byCode.delete(room.code);
        broadcast(room);
      }
    },
  },
});

// Keep sockets warm behind Railway's proxy; also detects half-open sockets.
setInterval(() => {
  for (const id of players.keys()) send(id, { type: "ping" });
}, 20_000);

console.log("duel server listening on :" + port);
