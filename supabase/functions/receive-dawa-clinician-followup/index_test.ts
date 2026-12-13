import { assertEquals } from 'jsr:@std/assert@1';
import { handleRequest, sanitize } from './index.ts';

const event = {
  event_id: '10000000-0000-4000-8000-000000000001',
  event_type: 'confidential_followup.upsert',
  source_mother_id: '22222222-3333-4444-8555-666666666666',
  mother_followup: true,
  source_updated_at: '2026-12-12T10:00:00Z',
  children: [{
    source_child_id: '33333333-3333-4444-8555-666666666666',
    followup_active: true,
    next_step_key: 'pcr_6w',
    next_visit_on: '2027-01-05',
    result: 'positive', // never forwarded
  }],
};

const post = (body: unknown, secret = 's') =>
  new Request('http://x/', { method: 'POST', headers: { 'x-dawa-sync-secret': secret }, body: JSON.stringify(body) });

Deno.test('keeps only the minimal fields', () => {
  const params = sanitize(event)!;
  const child = (params.p_payload as { children: Record<string, unknown>[] }).children[0];
  assertEquals(Object.keys(child).sort(), ['followup_active', 'next_step_key', 'next_visit_on', 'source_child_id']);
});

Deno.test('rejects other event types and bad keys', () => {
  assertEquals(sanitize({ ...event, event_type: 'child.upsert' }), null);
  assertEquals(sanitize({ ...event, children: [{ ...event.children[0], next_step_key: 'HIV test!' }] }), null);
});

Deno.test('secret required; unknown mother retryable', async () => {
  Deno.env.set('DAWA_MOM_SYNC_SECRET', 's');
  assertEquals((await handleRequest(post(event, 'nope'))).status, 401);
  const res = await handleRequest(post(event), () => Promise.resolve({ data: null, error: { code: 'P0002' } }));
  assertEquals(res.status, 409);
  const ok = await handleRequest(post(event), () => Promise.resolve({ data: { ok: true, applied: true }, error: null }));
  assertEquals((await ok.json()).applied, true);
});
