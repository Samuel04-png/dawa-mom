import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'npm:@supabase/supabase-js@2';

/**
 * Receives Dawa Clinician's minimal confidential follow-up state for one
 * mother: whether her own follow-up is active, and for each child whether
 * follow-up is active plus the next step key and date. Nothing else.
 * Same shared secret as the other Dawa Clinician receivers. Ignored (200,
 * applied: false) while the server flag is off.
 */
type JsonRecord = Record<string, unknown>;
type Rpc = (params: JsonRecord) => Promise<{ data: unknown; error: { code?: string } | null }>;

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const stepKey = /^[a-z0-9_]{1,40}$/;
const isoDate = /^\d{4}-\d{2}-\d{2}$/;

export function sanitize(body: unknown): JsonRecord | null {
  if (!isRecord(body)) return null;
  if (body.event_type !== 'confidential_followup.upsert') return null;
  const eventId = String(body.event_id ?? '');
  const motherId = String(body.source_mother_id ?? '');
  if (!uuid.test(eventId) || !uuid.test(motherId)) return null;
  if (!Array.isArray(body.children) || body.children.length > 20) return null;
  const children: JsonRecord[] = [];
  for (const c of body.children) {
    if (!isRecord(c) || !uuid.test(String(c.source_child_id ?? ''))) return null;
    const key = c.next_step_key == null ? null : String(c.next_step_key);
    const date = c.next_visit_on == null ? null : String(c.next_visit_on);
    if ((key && !stepKey.test(key)) || (date && !isoDate.test(date))) return null;
    children.push({
      source_child_id: String(c.source_child_id).toLowerCase(),
      followup_active: c.followup_active === true,
      next_step_key: key,
      next_visit_on: date,
    });
  }
  const updatedAt = typeof body.source_updated_at === 'string' &&
      !Number.isNaN(Date.parse(body.source_updated_at))
    ? new Date(body.source_updated_at).toISOString()
    : null;
  return {
    p_event_id: eventId.toLowerCase(),
    p_payload: {
      source_mother_id: motherId.toLowerCase(),
      mother_followup: body.mother_followup === true,
      children,
      source_updated_at: updatedAt,
    },
  };
}

export async function handleRequest(req: Request, rpc?: Rpc): Promise<Response> {
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);
  const expected = Deno.env.get('DAWA_MOM_SYNC_SECRET') ?? '';
  if (!expected) return json({ error: 'Sync secret is not configured.' }, 500);
  if (!timingSafeEqual(req.headers.get('x-dawa-sync-secret') ?? '', expected)) {
    return json({ error: 'Unauthorized.' }, 401);
  }
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json({ code: 'INVALID_FOLLOWUP_EVENT', retryable: false }, 400);
  }
  const params = sanitize(body);
  if (!params) return json({ code: 'INVALID_FOLLOWUP_EVENT', retryable: false }, 400);

  const call = rpc ?? defaultRpc();
  if (!call) return json({ error: 'Service credentials missing.' }, 500);
  const { data, error } = await call(params);
  if (error?.code === 'P0002') {
    return json({ code: 'PATIENT_NOT_SYNCED', retryable: true }, 409);
  }
  if (error?.code === '22023') {
    return json({ code: 'INVALID_FOLLOWUP_EVENT', retryable: false }, 400);
  }
  if (error) {
    console.error('[receive-dawa-clinician-followup] apply failed');
    return json({ code: 'FOLLOWUP_APPLY_FAILED', retryable: true }, 500);
  }
  return json(isRecord(data) ? data : { ok: true });
}

function defaultRpc(): Rpc | null {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) return null;
  const supabase = createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  return async (params) => await supabase.rpc('apply_confidential_followup', params);
}

if (import.meta.main) Deno.serve((req) => handleRequest(req));

function isRecord(value: unknown): value is JsonRecord {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function timingSafeEqual(left: string, right: string): boolean {
  const a = new TextEncoder().encode(left);
  const b = new TextEncoder().encode(right);
  let diff = a.length ^ b.length;
  for (let i = 0; i < Math.max(a.length, b.length); i++) diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  return diff === 0;
}

function json(body: JsonRecord, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}
