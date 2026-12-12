import { assertEquals } from 'jsr:@std/assert@1';
import { clinicVisitPayload, handleRequest } from './index.ts';

const base = {
  event_id: '0b8f7b3e-3c55-4a8e-9f1e-2d7c9a1b4e01',
  event_type: 'clinic_visit.upsert',
  visit_id: 'encounter:SYN1',
  source_mother_id: 'c9000000-0000-4000-8000-00000000000a',
  visit_date: '2027-01-05',
  start_time: '09:30',
  clinic_name: 'Synthetic Clinic',
  visit_kind: 'clinic_visit',
  status: 'scheduled',
  comment: 'clinical text that must not pass',
};

Deno.test('keeps only the visit fields', () => {
  const visit = clinicVisitPayload(base)!;
  assertEquals(visit.visit_date, '2027-01-05');
  assertEquals(visit.clinic_name, 'Synthetic Clinic');
  assertEquals('comment' in visit, false);
});

Deno.test('rejects bad visits', () => {
  assertEquals(clinicVisitPayload({ ...base, status: 'deleted' }), null);
  assertEquals(clinicVisitPayload({ ...base, visit_kind: 'surgery' }), null);
  assertEquals(clinicVisitPayload({ ...base, source_mother_id: 'not-a-uuid' }), null);
  assertEquals(clinicVisitPayload({ ...base, visit_date: 'soon' }), null);
});

Deno.test('requires the shared sync secret', async () => {
  Deno.env.set('DAWA_MOM_SYNC_SECRET', 'synthetic-secret');
  const res = await handleRequest(new Request('http://x', {
    method: 'POST',
    headers: { 'x-dawa-sync-secret': 'wrong' },
    body: JSON.stringify(base),
  }));
  assertEquals(res.status, 401);
});

Deno.test('invalid visit is a permanent 400', async () => {
  Deno.env.set('DAWA_MOM_SYNC_SECRET', 'synthetic-secret');
  const res = await handleRequest(new Request('http://x', {
    method: 'POST',
    headers: { 'x-dawa-sync-secret': 'synthetic-secret' },
    body: JSON.stringify({ ...base, visit_date: 'soon' }),
  }));
  assertEquals(res.status, 400);
  assertEquals((await res.json()).retryable, false);
});
