import { assertEquals } from "jsr:@std/assert@1";
import { isAuthorizedWorker } from "./worker_auth.ts";

Deno.test("accepts either configured secret, nothing else", () => {
  Deno.env.set("TEST_OWN_SECRET", "own");
  Deno.env.set("TEST_SHARED_SECRET", "shared");
  const names = ["TEST_OWN_SECRET", "TEST_SHARED_SECRET", "TEST_UNSET_SECRET"];
  assertEquals(isAuthorizedWorker("own", ...names), true);
  assertEquals(isAuthorizedWorker("shared", ...names), true);
  assertEquals(isAuthorizedWorker("wrong", ...names), false);
  assertEquals(isAuthorizedWorker("", ...names), false);
  assertEquals(isAuthorizedWorker(null, ...names), false);
});
