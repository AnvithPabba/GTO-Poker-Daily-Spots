import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";

const baseUrl = process.env.VERIFY_BASE_URL ?? "http://127.0.0.1:4173";
let cookie = "";

async function request(path, options = {}) {
  const headers = new Headers(options.headers);
  if (cookie) headers.set("cookie", cookie);
  const response = await fetch(`${baseUrl}${path}`, { ...options, headers });
  const setCookie = response.headers.get("set-cookie");
  if (setCookie) cookie = setCookie.split(";", 1)[0];
  return response;
}

function assertNoSolutionLeak(value, location = "response") {
  const forbidden = new Set([
    "actionOrder",
    "byCombo",
    "frequencies",
    "privateSolutionPayload",
    "reachWeight",
    "reachedRanges",
    "solution",
    "strategy",
  ]);
  if (Array.isArray(value)) {
    value.forEach((child, index) => assertNoSolutionLeak(child, `${location}[${index}]`));
    return;
  }
  if (!value || typeof value !== "object") return;
  for (const [key, child] of Object.entries(value)) {
    assert(!forbidden.has(key), `${location} leaked private key ${key}`);
    assertNoSolutionLeak(child, `${location}.${key}`);
  }
}

const dailyResponse = await request("/api/v1/daily-games/today");
assert.equal(dailyResponse.status, 200, "daily game should be available");
const daily = await dailyResponse.json();
assert.equal(daily.spots.length, 1, "demo snapshot should publish one spot");

const spotId = daily.spots[0].spotId;
const spotResponse = await request(`/api/v1/spots/${spotId}`);
assert.equal(spotResponse.status, 200, "public spot should be available");
const spot = await spotResponse.json();
assertNoSolutionLeak(spot);
assert.deepEqual(spot.selectableCombos.map(({ combo }) => combo), ["8s8h", "AcKc"]);

const equalAllocations = Object.fromEntries(spot.legalActions.map(({ id }) => [id, 5_000]));
const attemptResponse = await request(`/api/v1/spots/${spotId}/attempts`, {
  method: "POST",
  headers: {
    "content-type": "application/json",
    "idempotency-key": `repro-${randomUUID()}`,
  },
  body: JSON.stringify({
    spotVersionId: spot.spotVersionId,
    hands: spot.selectableCombos.map(({ combo }) => ({ combo, allocations: equalAllocations })),
  }),
});
assert.equal(attemptResponse.status, 201, "attempt should be created");
const attempt = await attemptResponse.json();

const resultResponse = await request(`/api/v1/attempts/${attempt.attemptId}`);
assert.equal(resultResponse.status, 200, "attempt result should be refreshable by its owner");
const result = await resultResponse.json();
assert.equal(result.hands.length, 2, "both submitted exact combos should be scored");
assert.notDeepEqual(
  result.hands[0].actions.map(({ gtoBasisPoints }) => gtoBasisPoints),
  result.hands[1].actions.map(({ gtoBasisPoints }) => gtoBasisPoints),
  "distinct exact combos must use distinct stored GTO vectors",
);

const strangerResponse = await fetch(`${baseUrl}/api/v1/attempts/${attempt.attemptId}`);
assert([403, 404].includes(strangerResponse.status), "another guest must not read the result");

console.log("full-stack flow passed: daily -> spot -> attempt -> owned result");
