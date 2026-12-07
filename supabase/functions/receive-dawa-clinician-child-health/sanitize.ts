// Pure validation for inbound Dawa Clinician child-health events. Kept free of
// Deno/Supabase imports so it can be unit tested with `deno test`.

export type JsonRecord = Record<string, unknown>;

export const childHealthEventTypes = new Set([
  'child.upsert',
  'child_immunization.upsert',
  'child_immunization.voided',
  'child_growth.upsert',
  'child_growth.voided',
]);

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export type SanitizedEvent = {
  eventId: string;
  eventType: string;
  payload: JsonRecord;
};

/**
 * Returns a minimal, allow-listed payload or `null` when the event is not a
 * valid child-health event. Range and date rules are enforced again by the
 * database RPC; this layer rejects malformed input before it reaches SQL.
 */
export function sanitizeChildHealthEvent(input: unknown): SanitizedEvent | null {
  if (!isRecord(input)) return null;
  const eventId = uuid(input.event_id);
  const eventType = text(input.event_type)?.toLowerCase() ?? null;
  const clinicianChildId = uuid(input.clinician_child_id);
  if (!eventId || !eventType || !childHealthEventTypes.has(eventType) || !clinicianChildId) {
    return null;
  }

  const base: JsonRecord = {
    clinician_child_id: clinicianChildId,
    source_child_id: uuid(input.source_child_id),
    source_mother_id: uuid(input.source_mother_id),
    source_updated_at: timestamp(input.source_updated_at),
  };

  if (eventType === 'child.upsert') {
    const name = bounded(input.name, 80);
    const sex = text(input.sex)?.toLowerCase() ?? null;
    const dateOfBirth = date(input.date_of_birth);
    if (!name || !dateOfBirth || (sex !== 'female' && sex !== 'male')) return null;
    if (!base.source_child_id && !base.source_mother_id) return null;
    return {
      eventId,
      eventType,
      payload: {
        ...base,
        name,
        sex,
        date_of_birth: dateOfBirth,
        birth_weight_kg: number(input.birth_weight_kg, 0.3, 7),
        birth_length_cm: number(input.birth_length_cm, 20, 65),
        place_of_birth: bounded(input.place_of_birth, 120),
        child_health_id: childHealthId(input.child_health_id),
      },
    };
  }

  const recordId = uuid(input.record_id);
  if (!recordId) return null;
  const voided = eventType.endsWith('.voided');
  const voidReason = bounded(input.void_reason, 500);
  if (voided && (!voidReason || voidReason.length < 5)) return null;
  const common: JsonRecord = {
    ...base,
    record_id: recordId,
    facility_name: bounded(input.facility_name, 160),
    recorded_by_name: bounded(input.recorded_by_name, 160),
    void_reason: voided ? voidReason : null,
    voided_at: voided ? timestamp(input.voided_at) : null,
    voided_by_name: voided ? bounded(input.voided_by_name, 160) : null,
  };

  if (eventType.startsWith('child_immunization.')) {
    const vaccineCode = text(input.vaccine_code)?.toUpperCase() ?? null;
    const doseNumber = Number(input.dose_number);
    const dateGiven = date(input.date_given);
    if (!vaccineCode || !/^[A-Z0-9_]{2,20}$/.test(vaccineCode) ||
      !Number.isInteger(doseNumber) || doseNumber < 0 || doseNumber > 10 ||
      !dateGiven) {
      return null;
    }
    return {
      eventId,
      eventType,
      payload: {
        ...common,
        vaccine_code: vaccineCode,
        dose_number: doseNumber,
        date_given: dateGiven,
        batch_number: bounded(input.batch_number, 60),
      },
    };
  }

  const measuredOn = date(input.measured_on);
  const weight = number(input.weight_kg, 0.5, 30);
  const length = number(input.length_height_cm, 30, 125);
  const muac = number(input.muac_cm, 5, 25);
  const head = number(input.head_circumference_cm, 20, 60);
  const position = text(input.measurement_position)?.toLowerCase() ?? null;
  if (
    !measuredOn ||
    (weight === null && length === null && muac === null && head === null)
  ) return null;
  // A supplied value that is outside the plausible range is an error, not a
  // silent omission.
  for (const [raw, parsed] of [
    [input.weight_kg, weight],
    [input.length_height_cm, length],
    [input.muac_cm, muac],
    [input.head_circumference_cm, head],
  ] as const) {
    if (raw !== null && raw !== undefined && raw !== '' && parsed === null) return null;
  }
  if (position !== null && position !== 'lying' && position !== 'standing') return null;
  return {
    eventId,
    eventType,
    payload: {
      ...common,
      measured_on: measuredOn,
      weight_kg: weight,
      length_height_cm: length,
      muac_cm: muac,
      head_circumference_cm: head,
      measurement_position: position,
    },
  };
}

/**
 * A schedule change made by a DawaClinician admin: a dose switched on or off,
 * or its due age changed. Carries no child or personal data.
 */
export function sanitizeChildScheduleEvent(input: unknown): SanitizedEvent | null {
  if (!isRecord(input)) return null;
  const eventId = uuid(input.event_id);
  const eventType = text(input.event_type)?.toLowerCase() ?? null;
  if (!eventId || eventType !== 'child_schedule.upsert') return null;
  const vaccineCode = text(input.vaccine_code)?.toUpperCase() ?? null;
  const doseNumber = Number(input.dose_number);
  if (!vaccineCode || !/^[A-Z0-9_]{2,20}$/.test(vaccineCode) ||
    !Number.isInteger(doseNumber) || doseNumber < 0 || doseNumber > 10) {
    return null;
  }
  if (typeof input.active !== 'boolean') return null;
  const age = optionalDays(input.age_in_days);
  const maxAge = optionalDays(input.max_age_in_days);
  if (age === undefined || maxAge === undefined) return null;
  if (input.active && age === null) return null;
  if (maxAge !== null && (age === null || maxAge < age)) return null;
  const sourceUpdatedAt = timestamp(input.source_updated_at);
  if (!sourceUpdatedAt) return null;
  return {
    eventId,
    eventType,
    payload: {
      vaccine_code: vaccineCode,
      dose_number: doseNumber,
      active: input.active,
      age_in_days: age,
      max_age_in_days: maxAge,
      source_updated_at: sourceUpdatedAt,
    },
  };
}

/** Whole days 0 to 1826, `null` when absent, `undefined` when invalid. */
function optionalDays(value: unknown): number | null | undefined {
  if (value === null || value === undefined) return null;
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed >= 0 && parsed <= 1826 ? parsed : undefined;
}

export function isRecord(value: unknown): value is JsonRecord {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function text(value: unknown): string | null {
  if (value === null || value === undefined) return null;
  const candidate = String(value).trim();
  return candidate.length === 0 ? null : candidate;
}

function bounded(value: unknown, max: number): string | null {
  return text(value)?.slice(0, max) ?? null;
}

function uuid(value: unknown): string | null {
  const candidate = text(value);
  return candidate && uuidPattern.test(candidate) ? candidate.toLowerCase() : null;
}

function date(value: unknown): string | null {
  const candidate = text(value);
  if (!candidate || !/^\d{4}-\d{2}-\d{2}$/.test(candidate)) return null;
  const parsed = new Date(`${candidate}T00:00:00Z`);
  return !Number.isNaN(parsed.getTime()) &&
      parsed.toISOString().slice(0, 10) === candidate
    ? candidate
    : null;
}

function timestamp(value: unknown): string | null {
  const candidate = text(value);
  if (!candidate) return null;
  const parsed = new Date(candidate);
  return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
}

function number(value: unknown, min: number, max: number): number | null {
  if (value === null || value === undefined || value === '') return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed >= min && parsed <= max ? parsed : null;
}

/** Opaque Child Health ID (no personal data), e.g. DWC-7KQM-X3PA. */
export function childHealthId(value: unknown): string | null {
  const candidate = text(value)?.toUpperCase() ?? null;
  return candidate && /^DWC-[A-HJKMNP-Z2-9]{4}-[A-HJKMNP-Z2-9]{4}$/.test(candidate)
    ? candidate
    : null;
}
