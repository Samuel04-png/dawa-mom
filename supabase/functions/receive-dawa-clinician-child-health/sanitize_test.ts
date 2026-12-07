import { assert, assertEquals } from 'jsr:@std/assert@1';
import { sanitizeChildHealthEvent, sanitizeChildScheduleEvent } from './sanitize.ts';

const ids = {
  event: '5a1c7d0e-1b2c-4d3e-8f40-000000000001',
  child: '5a1c7d0e-1b2c-4d3e-8f40-000000000002',
  record: '5a1c7d0e-1b2c-4d3e-8f40-000000000003',
};

Deno.test('accepts a recorded dose and normalises the vaccine code', () => {
  const event = sanitizeChildHealthEvent({
    event_id: ids.event,
    event_type: 'child_immunization.upsert',
    clinician_child_id: ids.child,
    record_id: ids.record,
    vaccine_code: 'bcg',
    dose_number: 1,
    date_given: '2026-11-30',
    facility_name: 'Synthetic Health Post',
    unexpected_field: 'dropped',
  });
  assert(event);
  assertEquals(event.payload.vaccine_code, 'BCG');
  assertEquals(event.payload.unexpected_field, undefined);
});

Deno.test('rejects a void without a meaningful reason', () => {
  assertEquals(
    sanitizeChildHealthEvent({
      event_id: ids.event,
      event_type: 'child_growth.voided',
      clinician_child_id: ids.child,
      record_id: ids.record,
      measured_on: '2026-11-30',
      weight_kg: 4,
      void_reason: 'oops',
    }),
    null,
  );
});

Deno.test('rejects out-of-range measurements instead of dropping them', () => {
  assertEquals(
    sanitizeChildHealthEvent({
      event_id: ids.event,
      event_type: 'child_growth.upsert',
      clinician_child_id: ids.child,
      record_id: ids.record,
      measured_on: '2026-11-30',
      weight_kg: 4,
      muac_cm: 40,
    }),
    null,
  );
});

Deno.test('carries head circumference and rejects an implausible one', () => {
  const base = {
    event_id: ids.event,
    event_type: 'child_growth.upsert',
    clinician_child_id: ids.child,
    record_id: ids.record,
    measured_on: '2026-11-30',
  };
  const headOnly = sanitizeChildHealthEvent({ ...base, head_circumference_cm: '38.5' });
  assertEquals(headOnly?.payload.head_circumference_cm, 38.5);
  assertEquals(headOnly?.payload.weight_kg, null);
  assertEquals(sanitizeChildHealthEvent({ ...base, weight_kg: 4 })?.payload.head_circumference_cm, null);
  assertEquals(sanitizeChildHealthEvent({ ...base, weight_kg: 4, head_circumference_cm: 85 }), null);
});

Deno.test('rejects unknown event types and malformed identifiers', () => {
  assertEquals(
    sanitizeChildHealthEvent({
      event_id: ids.event,
      event_type: 'child.deleted',
      clinician_child_id: ids.child,
    }),
    null,
  );
  assertEquals(
    sanitizeChildHealthEvent({
      event_id: 'not-a-uuid',
      event_type: 'child.upsert',
      clinician_child_id: ids.child,
    }),
    null,
  );
});

Deno.test('accepts a clinician-created child for a known mother', () => {
  const event = sanitizeChildHealthEvent({
    event_id: ids.event,
    event_type: 'child.upsert',
    clinician_child_id: ids.child,
    source_mother_id: ids.record,
    name: 'Synthetic Baby',
    sex: 'Female',
    date_of_birth: '2026-11-01',
    birth_weight_kg: 3.2,
  });
  assert(event);
  assertEquals(event.payload.sex, 'female');
});

Deno.test('passes a valid Child Health ID and drops a malformed one', () => {
  const base = {
    event_id: ids.event,
    event_type: 'child.upsert',
    clinician_child_id: ids.child,
    source_mother_id: ids.record,
    name: 'Synthetic Baby',
    sex: 'female',
    date_of_birth: '2026-11-01',
  };
  assertEquals(
    sanitizeChildHealthEvent({ ...base, child_health_id: 'dwc-7kqm-x3pa' })?.payload.child_health_id,
    'DWC-7KQM-X3PA',
  );
  assertEquals(
    sanitizeChildHealthEvent({ ...base, child_health_id: 'Jane Banda 2026' })?.payload.child_health_id,
    null,
  );
});

Deno.test('accepts a schedule change and keeps only schedule fields', () => {
  const event = sanitizeChildScheduleEvent({
    event_id: ids.event,
    event_type: 'child_schedule.upsert',
    vaccine_code: 'ipv',
    dose_number: 2,
    active: true,
    age_in_days: 270,
    max_age_in_days: 365,
    source_updated_at: '2026-12-06T10:00:00Z',
    reason: 'never forwarded',
  });
  assert(event);
  assertEquals(event.payload, {
    vaccine_code: 'IPV',
    dose_number: 2,
    active: true,
    age_in_days: 270,
    max_age_in_days: 365,
    source_updated_at: '2026-12-06T10:00:00.000Z',
  });
});

Deno.test('rejects invalid schedule changes', () => {
  const base = {
    event_id: ids.event,
    event_type: 'child_schedule.upsert',
    vaccine_code: 'IPV',
    dose_number: 2,
    active: true,
    age_in_days: 270,
    max_age_in_days: null,
    source_updated_at: '2026-12-06T10:00:00Z',
  };
  assert(sanitizeChildScheduleEvent(base));
  for (const change of [
    { active: 'yes' },
    { age_in_days: null },
    { age_in_days: 2000 },
    { age_in_days: 12.5 },
    { max_age_in_days: 100 },
    { vaccine_code: 'ipv 2; drop' },
    { dose_number: 11 },
    { source_updated_at: 'yesterday' },
    { event_type: 'child.upsert' },
  ]) {
    assertEquals(sanitizeChildScheduleEvent({ ...base, ...change }), null, JSON.stringify(change));
  }
  // Switching a dose off without a due age is allowed.
  assert(sanitizeChildScheduleEvent({ ...base, active: false, age_in_days: null }));
});
