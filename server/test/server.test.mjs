import assert from 'node:assert/strict';
import test from 'node:test';
import { createServer } from '../server.mjs';

test('server health and tournament endpoints work', async () => {
  const srv = createServer();
  await new Promise((resolve) => srv.listen(0, '127.0.0.1', resolve));
  const { port } = srv.address();
  const base = `http://127.0.0.1:${port}`;

  const h = await fetch(`${base}/api/health`).then((r) => r.json());
  assert.equal(h.ok, true);

  const created = await fetch(`${base}/api/tournaments`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ name: 'Weekend Blitz', gtype: 'reversi1', durationHours: 12 }),
  }).then((r) => r.json());
  assert.equal(created.name, 'Weekend Blitz');

  const list = await fetch(`${base}/api/tournaments`).then((r) => r.json());
  assert.ok(list.tournaments.some((t) => t.name === 'Weekend Blitz'));

  await new Promise((resolve) => srv.close(resolve));
});
