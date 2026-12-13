/**
 * Scheduled workers accept their own secret or the shared platform worker
 * secret (DAWA_MOM_WORKER_SECRET, kept in Vault as `dawa_mom_worker_secret`
 * so pg_cron can send it). Comparison is constant-time.
 */
export function isAuthorizedWorker(provided: string | null, ...envNames: string[]): boolean {
  if (!provided) return false;
  for (const name of envNames) {
    const expected = Deno.env.get(name);
    if (expected && timingSafeEqual(provided, expected)) return true;
  }
  return false;
}

function timingSafeEqual(left: string, right: string): boolean {
  const a = new TextEncoder().encode(left);
  const b = new TextEncoder().encode(right);
  let diff = a.length ^ b.length;
  for (let i = 0; i < Math.max(a.length, b.length); i++) diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  return diff === 0;
}
