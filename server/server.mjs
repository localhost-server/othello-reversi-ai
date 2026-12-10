import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const PORT = Number(process.env.PORT || 8088);
const WEB_DIR = process.env.WEB_DIR || path.resolve(process.cwd(), '../app/build/web');

// Minimal RFC 6455 WebSocket wrapper over Node http upgrade
function encodeWsFrame(text) {
  const payload = Buffer.from(text, 'utf8');
  const len = payload.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x81;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x81;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x81;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, payload]);
}

function parseWsFrames(buffer, onMessage, onClose) {
  let offset = 0;
  while (offset + 2 <= buffer.length) {
    const b1 = buffer[offset];
    const b2 = buffer[offset + 1];
    const opcode = b1 & 0x0f;
    const masked = (b2 & 0x80) !== 0;
    let payloadLen = b2 & 0x7f;
    let headerLen = 2;
    if (payloadLen === 126) {
      if (offset + 4 > buffer.length) break;
      payloadLen = buffer.readUInt16BE(offset + 2);
      headerLen = 4;
    } else if (payloadLen === 127) {
      if (offset + 10 > buffer.length) break;
      payloadLen = Number(buffer.readBigUInt64BE(offset + 2));
      headerLen = 10;
    }
    const maskOffset = offset + headerLen;
    const dataOffset = maskOffset + (masked ? 4 : 0);
    if (dataOffset + payloadLen > buffer.length) break;

    const payload = Buffer.alloc(payloadLen);
    if (masked) {
      const mask = buffer.subarray(maskOffset, maskOffset + 4);
      for (let i = 0; i < payloadLen; i++) {
        payload[i] = buffer[dataOffset + i] ^ mask[i & 3];
      }
    } else {
      buffer.copy(payload, 0, dataOffset, dataOffset + payloadLen);
    }
    offset = dataOffset + payloadLen;

    if (opcode === 0x8) {
      onClose();
      return Buffer.alloc(0);
    } else if (opcode === 0x9) {
      // Ping handled by caller if needed
    } else if (opcode === 0x1) {
      onMessage(payload.toString('utf8'));
    }
  }
  return buffer.subarray(offset);
}

// Pure JS 64-bit bitboard Othello verifier for authoritative server matches
const NOT_A = 0xfefefefefefefefen;
const NOT_H = 0x7f7f7f7f7f7f7f7fn;
const SHIFTS = [
  (b) => (b & NOT_H) << 1n,
  (b) => (b & NOT_A) >> 1n,
  (b) => (b << 8n) & 0xffffffffffffffffn,
  (b) => b >> 8n,
  (b) => ((b & NOT_H) << 9n) & 0xffffffffffffffffn,
  (b) => ((b & NOT_A) << 7n) & 0xffffffffffffffffn,
  (b) => (b & NOT_H) >> 7n,
  (b) => (b & NOT_A) >> 9n,
];

function popcount64(n) {
  let c = 0;
  let x = n;
  while (x > 0n) {
    x &= x - 1n;
    c++;
  }
  return c;
}

function legalMoves64(me, opp) {
  const empty = ~(me | opp) & 0xffffffffffffffffn;
  let moves = 0n;
  for (const sh of SHIFTS) {
    let m = sh(me) & opp;
    for (let i = 0; i < 5; i++) m |= sh(m) & opp;
    moves |= sh(m) & empty;
  }
  return moves;
}

function applyMove64(me, opp, sq) {
  if (sq < 0 || sq >= 64) return null;
  const bit = 1n << BigInt(sq);
  if (((me | opp) & bit) !== 0n) return null;
  let flips = 0n;
  for (const sh of SHIFTS) {
    let line = 0n;
    let cur = sh(bit);
    while ((cur & opp) !== 0n) {
      line |= cur;
      cur = sh(cur);
    }
    if ((cur & me) !== 0n) flips |= line;
  }
  if (flips === 0n) return null;
  return { me: me | bit | flips, opp: opp ^ flips };
}

function generateBalancedOpening() {
  const openings = [
    [19, 18, 20, 21, 37, 45, 29, 26], // Tiger-like
    [44, 45, 37, 29, 20, 21, 18, 19],
    [26, 18, 19, 34, 43, 44, 45, 37],
    [37, 45, 44, 29, 21, 20, 19, 26],
  ];
  const seq = openings[Math.floor(Math.random() * openings.length)];
  let black = (1n << 28n) | (1n << 35n);
  let white = (1n << 27n) | (1n << 36n);
  let turn = 0;
  for (const sq of seq) {
    const res = applyMove64(turn === 0 ? black : white, turn === 0 ? white : black, sq);
    if (!res) break;
    if (turn === 0) { black = res.me; white = res.opp; }
    else { white = res.me; black = res.opp; }
    turn ^= 1;
  }
  return { black, white, turn, seq };
}

// In-memory store for players, queues, matches, tournaments, and daily puzzles
const players = new Map(); // id -> { id, name, rating, wins, losses, draws }
const queues = { reversi: [], reversi1: [], reversix: [] };
const friendRooms = new Map(); // key(password+gtype+time) -> client
const matches = new Map(); // matchId -> match state
const tournaments = new Map(); // id -> { id, name, gtype, endsAt, scores: Map<playerId, {name, pts}> }
const dailyRanking = []; // { playerId, name, scoreSec, mistakes, solvedAt }

// Seed a default active tournament
tournaments.set('open-cup', {
  id: 'open-cup',
  name: 'Othello Pro Open Cup',
  gtype: 'reversi',
  endsAt: Date.now() + 24 * 3600 * 1000,
  scores: new Map(),
});

const DAILY_PUZZLES = [
  {
    id: 'daily-easy',
    level: 'Easy',
    title: 'Corner Seizure',
    // 4 empties: A1(0) available
    blackHex: 'fffffffefeffffff',
    whiteHex: '0000000100000000',
    turn: 0,
    parSec: 15,
  },
];

function getOrCreatePlayer(id, name) {
  let p = players.get(id);
  if (!p) {
    p = { id, name: name || `Player_${id.slice(0, 4)}`, rating: 1500, wins: 0, losses: 0, draws: 0 };
    players.set(id, p);
  } else if (name) {
    p.name = name;
  }
  return p;
}

function sendJson(client, obj) {
  if (!client || client.closed) return;
  try {
    client.socket.write(encodeWsFrame(JSON.stringify(obj)));
  } catch (_) {}
}

function broadcastWatchers(match, obj) {
  sendJson(match.blackClient, obj);
  sendJson(match.whiteClient, obj);
  for (const w of match.watchers) sendJson(w, obj);
}

function matchSummary(m) {
  return {
    id: m.id,
    gtype: m.gtype,
    blackName: m.blackPlayer.name,
    blackRating: m.blackPlayer.rating,
    whiteName: m.whitePlayer.name,
    whiteRating: m.whitePlayer.rating,
    moves: m.moves.length,
    watchers: m.watchers.size,
    finished: m.finished,
  };
}

function serializeMatch(m) {
  return {
    type: 'match_state',
    matchId: m.id,
    gtype: m.gtype,
    blackHex: m.black.toString(16).padStart(16, '0'),
    whiteHex: m.white.toString(16).padStart(16, '0'),
    turn: m.turn,
    moves: m.moves,
    blackTimeMs: m.blackTimeMs,
    whiteTimeMs: m.whiteTimeMs,
    incrementMs: m.incrementMs,
    byoyomiMs: m.byoyomiMs,
    blackName: m.blackPlayer.name,
    blackRating: m.blackPlayer.rating,
    whiteName: m.whitePlayer.name,
    whiteRating: m.whitePlayer.rating,
    finished: m.finished,
    winner: m.winner,
    reason: m.reason,
  };
}

function startMatch(c1, c2, gtype, opts = {}) {
  const swap = Math.random() < 0.5;
  const blackClient = swap ? c2 : c1;
  const whiteClient = swap ? c1 : c2;
  const baseMs = opts.baseMs ?? (gtype === 'reversi1' ? 60_000 : 300_000);
  const incrementMs = opts.incrementMs ?? 0;
  const byoyomiMs = opts.byoyomiMs ?? 0;

  let black = (1n << 28n) | (1n << 35n);
  let white = (1n << 27n) | (1n << 36n);
  let turn = 0;
  let moves = [];
  if (gtype === 'reversix') {
    const x = generateBalancedOpening();
    black = x.black;
    white = x.white;
    turn = x.turn;
    moves = [...x.seq];
  }

  const m = {
    id: crypto.randomBytes(6).toString('hex'),
    gtype,
    rated: !opts.isFriend,
    blackClient,
    whiteClient,
    blackPlayer: blackClient.player,
    whitePlayer: whiteClient.player,
    black,
    white,
    turn,
    moves,
    blackTimeMs: baseMs,
    whiteTimeMs: baseMs,
    incrementMs,
    byoyomiMs,
    lastTick: Date.now(),
    watchers: new Set(),
    finished: false,
    winner: null,
    reason: null,
  };
  matches.set(m.id, m);
  blackClient.matchId = m.id;
  whiteClient.matchId = m.id;

  sendJson(blackClient, { ...serializeMatch(m), yourColor: 0 });
  sendJson(whiteClient, { ...serializeMatch(m), yourColor: 1 });
}

function finishMatch(m, winner, reason) {
  if (m.finished) return;
  m.finished = true;
  m.winner = winner; // 0 = black, 1 = white, 2 = draw
  m.reason = reason;

  if (m.rated) {
    const b = m.blackPlayer;
    const w = m.whitePlayer;
    const eb = 1 / (1 + Math.pow(10, (w.rating - b.rating) / 400));
    const sb = winner === 0 ? 1 : (winner === 2 ? 0.5 : 0);
    const k = 32;
    b.rating = Math.round(b.rating + k * (sb - eb));
    w.rating = Math.round(w.rating + k * ((1 - sb) - (1 - eb)));
    if (winner === 0) { b.wins++; w.losses++; }
    else if (winner === 1) { w.wins++; b.losses++; }
    else { b.draws++; w.draws++; }

    for (const t of tournaments.values()) {
      if (t.gtype === m.gtype && Date.now() < t.endsAt) {
        const addScore = (p, pts) => {
          const cur = t.scores.get(p.id) || { name: p.name, pts: 0 };
          cur.pts += pts;
          t.scores.set(p.id, cur);
        };
        if (winner === 0) addScore(b, 3);
        else if (winner === 1) addScore(w, 3);
        else { addScore(b, 1); addScore(w, 1); }
      }
    }
  }
  broadcastWatchers(m, serializeMatch(m));
}

function handleMove(client, msg) {
  const m = matches.get(msg.matchId || client.matchId);
  if (!m || m.finished) return;
  const color = client === m.blackClient ? 0 : (client === m.whiteClient ? 1 : -1);
  if (color !== m.turn) return;

  const now = Date.now();
  const elapsed = now - m.lastTick;
  m.lastTick = now;
  if (color === 0) {
    m.blackTimeMs = Math.max(0, m.blackTimeMs - elapsed) + m.incrementMs;
    if (m.blackTimeMs === 0 && m.byoyomiMs === 0) {
      finishMatch(m, 1, 'timeout');
      return;
    }
  } else {
    m.whiteTimeMs = Math.max(0, m.whiteTimeMs - elapsed) + m.incrementMs;
    if (m.whiteTimeMs === 0 && m.byoyomiMs === 0) {
      finishMatch(m, 0, 'timeout');
      return;
    }
  }

  const me = color === 0 ? m.black : m.white;
  const opp = color === 0 ? m.white : m.black;
  const res = applyMove64(me, opp, msg.sq);
  if (!res) {
    sendJson(client, { type: 'error', message: 'Illegal move' });
    return;
  }
  if (color === 0) { m.black = res.me; m.white = res.opp; }
  else { m.white = res.me; m.black = res.opp; }
  m.moves.push(msg.sq);

  let nextTurn = color ^ 1;
  const nextMe = nextTurn === 0 ? m.black : m.white;
  const nextOpp = nextTurn === 0 ? m.white : m.black;
  if (legalMoves64(nextMe, nextOpp) === 0n) {
    if (legalMoves64(nextOpp, nextMe) === 0n) {
      const bc = popcount64(m.black);
      const wc = popcount64(m.white);
      const w = bc > wc ? 0 : (wc > bc ? 1 : 2);
      finishMatch(m, w, 'completed');
      return;
    }
    nextTurn = color; // Forced pass
  }
  m.turn = nextTurn;
  broadcastWatchers(m, serializeMatch(m));
}

function handleWsMessage(client, raw) {
  let msg;
  try { msg = JSON.parse(raw); } catch { return; }

  switch (msg.type) {
    case 'hello': {
      const pid = msg.playerId || crypto.randomBytes(6).toString('hex');
      client.player = getOrCreatePlayer(pid, msg.name);
      sendJson(client, { type: 'welcome', player: client.player });
      break;
    }
    case 'queue': {
      const gtype = queues[msg.gtype] ? msg.gtype : 'reversi';
      // Remove from all queues first
      for (const k of Object.keys(queues)) {
        queues[k] = queues[k].filter((c) => c !== client);
      }
      if (queues[gtype].length > 0) {
        const opp = queues[gtype].shift();
        startMatch(opp, client, gtype);
      } else {
        queues[gtype].push(client);
        sendJson(client, { type: 'waiting', gtype, waiting: queues[gtype].length });
      }
      break;
    }
    case 'cancel_queue': {
      for (const k of Object.keys(queues)) {
        queues[k] = queues[k].filter((c) => c !== client);
      }
      sendJson(client, { type: 'queue_cancelled' });
      break;
    }
    case 'friend_join': {
      const key = `${msg.password || ''}:${msg.gtype || 'reversi'}:${msg.baseMs || 300000}:${msg.incrementMs || 0}:${msg.byoyomiMs || 0}`;
      const waiting = friendRooms.get(key);
      if (waiting && waiting !== client && !waiting.closed) {
        friendRooms.delete(key);
        startMatch(waiting, client, msg.gtype || 'reversi', {
          isFriend: true,
          baseMs: msg.baseMs,
          incrementMs: msg.incrementMs,
          byoyomiMs: msg.byoyomiMs,
        });
      } else {
        friendRooms.set(key, client);
        sendJson(client, { type: 'waiting_friend', key });
      }
      break;
    }
    case 'move':
      handleMove(client, msg);
      break;
    case 'resign': {
      const m = matches.get(msg.matchId || client.matchId);
      if (m && !m.finished) {
        const winner = client === m.blackClient ? 1 : 0;
        finishMatch(m, winner, 'resign');
      }
      break;
    }
    case 'list_live': {
      const live = [...matches.values()].filter((m) => !m.finished).map(matchSummary);
      sendJson(client, { type: 'live_matches', matches: live });
      break;
    }
    case 'watch': {
      const m = matches.get(msg.matchId);
      if (m) {
        m.watchers.add(client);
        sendJson(client, { ...serializeMatch(m), yourColor: -1 });
      }
      break;
    }
  }
}

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
};

export function createServer() {
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }

    if (url.pathname === '/api/health') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ ok: true, players: players.size, liveMatches: [...matches.values()].filter((m) => !m.finished).length }));
      return;
    }
    if (url.pathname === '/api/leaderboard') {
      const list = [...players.values()].sort((a, b) => b.rating - a.rating).slice(0, 50);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ leaderboard: list }));
      return;
    }
    if (url.pathname === '/api/tournaments' && req.method === 'GET') {
      const list = [...tournaments.values()].map((t) => ({
        id: t.id,
        name: t.name,
        gtype: t.gtype,
        endsAt: t.endsAt,
        standings: [...t.scores.entries()].map(([id, s]) => ({ id, ...s })).sort((a, b) => b.pts - a.pts),
      }));
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ tournaments: list }));
      return;
    }
    if (url.pathname === '/api/tournaments' && req.method === 'POST') {
      let body = '';
      req.on('data', (c) => (body += c));
      req.on('end', () => {
        try {
          const data = JSON.parse(body || '{}');
          const id = crypto.randomBytes(4).toString('hex');
          const hours = Math.max(2, Math.min(168, Number(data.durationHours || 24)));
          const t = {
            id,
            name: String(data.name || 'Custom Cup').slice(0, 24),
            gtype: data.gtype || 'reversi',
            endsAt: Date.now() + hours * 3600 * 1000,
            scores: new Map(),
          };
          tournaments.set(id, t);
          res.writeHead(201, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ id, name: t.name, gtype: t.gtype, endsAt: t.endsAt }));
        } catch {
          res.writeHead(400);
          res.end('Bad Request');
        }
      });
      return;
    }
    if (url.pathname === '/api/daily-ranking') {
      if (req.method === 'POST') {
        let body = '';
        req.on('data', (c) => (body += c));
        req.on('end', () => {
          try {
            const d = JSON.parse(body || '{}');
            dailyRanking.push({
              name: String(d.name || 'Guest').slice(0, 24),
              scoreSec: Number(d.scoreSec || 0),
              mistakes: Number(d.mistakes || 0),
              solvedAt: Date.now(),
            });
            dailyRanking.sort((a, b) => a.scoreSec - b.scoreSec);
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({ ranking: dailyRanking.slice(0, 50) }));
          } catch {
            res.writeHead(400);
            res.end('Bad Request');
          }
        });
        return;
      }
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ ranking: dailyRanking.slice(0, 50), puzzles: DAILY_PUZZLES }));
      return;
    }

    // Serve Flutter Web build if present
    if (fs.existsSync(WEB_DIR)) {
      let filePath = path.join(WEB_DIR, url.pathname === '/' ? 'index.html' : url.pathname);
      if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
        filePath = path.join(WEB_DIR, 'index.html');
      }
      if (fs.existsSync(filePath)) {
        const ext = path.extname(filePath);
        res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream' });
        fs.createReadStream(filePath).pipe(res);
        return;
      }
    }

    res.writeHead(404);
    res.end('Not found');
  });

  server.on('upgrade', (req, socket) => {
    const key = req.headers['sec-websocket-key'];
    if (!key) {
      socket.destroy();
      return;
    }
    const accept = crypto
      .createHash('sha1')
      .update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')
      .digest('base64');
    socket.write(
      'HTTP/1.1 101 Switching Protocols\r\n' +
        'Upgrade: websocket\r\n' +
        'Connection: Upgrade\r\n' +
        `Sec-WebSocket-Accept: ${accept}\r\n\r\n`,
    );

    const client = {
      socket,
      closed: false,
      player: getOrCreatePlayer(crypto.randomBytes(4).toString('hex')),
      matchId: null,
    };
    let rxBuf = Buffer.alloc(0);
    socket.on('data', (chunk) => {
      rxBuf = Buffer.concat([rxBuf, chunk]);
      rxBuf = parseWsFrames(
        rxBuf,
        (text) => handleWsMessage(client, text),
        () => {
          client.closed = true;
          socket.end();
        },
      );
    });
    socket.on('close', () => {
      client.closed = true;
      for (const k of Object.keys(queues)) {
        queues[k] = queues[k].filter((c) => c !== client);
      }
    });
  });

  return server;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const srv = createServer();
  srv.listen(PORT, '0.0.0.0', () => {
    console.log(`Othello Pro server listening on http://0.0.0.0:${PORT}`);
  });
}
