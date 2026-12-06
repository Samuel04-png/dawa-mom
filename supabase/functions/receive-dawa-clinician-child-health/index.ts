import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'npm:@supabase/supabase-js@2';
import { corsHeaders } from '../_shared/cors.ts';
import {
  type JsonRecord,
  isRecord,
  sanitizeChildHealthEvent,
  sanitizeChildScheduleEvent,
} from './sanitize.ts';

/**
 * Server-to-server receiver for child, immunisation and growth events recorded
 * in Dawa Clinician, and for admin changes to the child schedule. Authenticated exactly like
 * `receive-dawa-clinician-appointment-status` (shared `DAWA_MOM_SYNC_SECRET`).
 * Idempotency lives in `apply_dawa_clinician_child_health_event`.
 */
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return response({ error: 'Method not allowed.' }, 405, { Allow: 'POST' });
  }

  const expectedSecret = Deno.env.get('DAWA_MOM_SYNC_SECRET') ?? '';
  const providedSecret = req.headers.get('x-dawa-sync-secret') ?? '';
  if (!expectedSecret) {
    return response({ error: 'Child health sync secret is not configured.' }, 500);
  }
  if (!timingSafeEqual(providedSecret, expectedSecret)) {
    return response({ error: 'Unauthorized.' }, 401);
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return response({ error: 'Invalid JSON payload.' }, 400);
  }

  const scheduleEvent = isRecord(body) && body.event_type === 'child_schedule.upsert';
  const event = scheduleEvent
    ? sanitizeChildScheduleEvent(body)
    : sanitizeChildHealthEvent(body);
  if (!event) {
    return response({
      code: 'INVALID_CHILD_HEALTH_EVENT',
      error: 'Invalid child health event.',
      retryable: false,
    }, 400);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceRoleKey) {
    return response({ error: 'Supabase service credentials are missing.' }, 500);
  }
  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data, error } = scheduleEvent
    ? await supabase.rpc('apply_dawa_clinician_schedule_event', {
      p_event_id: event.eventId,
      p_payload: event.payload,
    })
    : await supabase.rpc('apply_dawa_clinician_child_health_event', {
      p_event_id: event.eventId,
      p_event_type: event.eventType,
      p_payload: event.payload,
    });

  if (!error && isRecord(data)) {
    return response(data);
  }
  if (error?.code === 'P0002') {
    // The child (or mother) has not reached DawaMom yet. The clinician worker
    // retries; per-child ordering means this resolves on a later attempt.
    return response({
      code: 'CHILD_NOT_FOUND',
      error: 'The child is not available in DawaMom yet.',
      retryable: true,
    }, 404);
  }
  if (error?.code === '22023' || error?.code === '23514' || error?.code === '22P02') {
    return response({
      code: 'INVALID_CHILD_HEALTH_EVENT',
      error: 'The child health event is not valid.',
      retryable: false,
    }, 409);
  }

  console.error('[receive-dawa-clinician-child-health] Event could not be applied.');
  return response({
    code: 'CHILD_HEALTH_SYNC_FAILED',
    error: 'The child health update could not be applied right now.',
    retryable: true,
  }, 500);
});

function timingSafeEqual(left: string, right: string): boolean {
  const encoder = new TextEncoder();
  const leftBytes = encoder.encode(left);
  const rightBytes = encoder.encode(right);
  const length = Math.max(leftBytes.length, rightBytes.length);
  let difference = leftBytes.length ^ rightBytes.length;
  for (let index = 0; index < length; index++) {
    difference |= (leftBytes[index] ?? 0) ^ (rightBytes[index] ?? 0);
  }
  return difference === 0;
}

function response(
  body: JsonRecord,
  status = 200,
  extraHeaders: HeadersInit = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Access-Control-Allow-Headers':
        'authorization, x-client-info, apikey, content-type, x-dawa-sync-secret',
      'Content-Type': 'application/json',
      ...extraHeaders,
    },
  });
}
