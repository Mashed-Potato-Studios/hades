const CONTACT = "__CONTACT__";
const RESEND_URL = "https://api.resend.com/emails";
const TEST_SENDER = "Hades <onboarding@resend.dev>";
const CONFIRMATION_TEXT = "We received your request for an invite to Hades. We review requests individually and will email you if we can offer you a place in the preview.\n\nThanks,\nThe Hades team";
const MAX_BODY_BYTES = 8000;
const MAX_EMAIL_CHARS = 254;
const MAX_TEXT_CHARS = 1000;

function answer(status, location = null) {
  const headers = { "Cache-Control": "no-store" };
  if (location) headers.Location = location;
  return new Response(null, { status, headers });
}

function emailOk(email) {
  const length = Array.from(email).length;
  if (length === 0 || length > MAX_EMAIL_CHARS) return false;
  if (/[\s\u0000-\u001f\u007f-\u009f]/.test(email)) return false;
  if (/[<>,;"]/.test(email)) return false;
  const parts = email.split("@");
  if (parts.length !== 2) return false;
  const local = parts[0];
  const domain = parts[1];
  if (local.length === 0 || domain.length === 0) return false;
  if (!domain.includes(".")) return false;
  if (domain.startsWith(".") || domain.endsWith(".") || domain.includes("..")) return false;
  return true;
}

function cleanText(raw) {
  const withoutControls = raw.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f]/g, "");
  const chars = Array.from(withoutControls);
  if (chars.length <= MAX_TEXT_CHARS) return withoutControls;
  return chars.slice(0, MAX_TEXT_CHARS).join("");
}

function mailText(email, text) {
  return `A request for an invite to Hades.\n\nEmail: ${email}\n\nWhat they want to build:\n${text}`;
}

async function sha256Hex(bytes) {
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

async function sendMail(key, idempotencyKey, payload, kind) {
  try {
    const response = await fetch(RESEND_URL, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${key}`,
        "Content-Type": "application/json",
        "Idempotency-Key": idempotencyKey,
      },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(8000),
    });
    console.log(kind, response.status);
    return response.ok;
  } catch {
    console.log(kind, "unavailable");
    return false;
  }
}

async function readBody(request) {
  const body = request.body;
  if (!body) return new Uint8Array(0);
  let reader;
  let byob = false;
  try {
    reader = body.getReader({ mode: "byob" });
    byob = true;
  } catch {
    reader = body.getReader();
  }
  const chunks = [];
  let total = 0;
  try {
    if (byob) {
      while (total <= MAX_BODY_BYTES) {
        const want = MAX_BODY_BYTES + 1 - total;
        const { value, done } = await reader.read(new Uint8Array(want));
        if (value && value.byteLength > 0) {
          const copy = value.slice();
          chunks.push(copy);
          total += copy.byteLength;
          if (total > MAX_BODY_BYTES) {
            try { await reader.cancel(); } catch {}
            return null;
          }
        }
        if (done) break;
      }
    } else {
      while (total <= MAX_BODY_BYTES) {
        const { value, done } = await reader.read();
        if (done) break;
        if (!value) continue;
        const copy = value instanceof Uint8Array ? value.slice() : new Uint8Array(value);
        chunks.push(copy);
        total += copy.byteLength;
        if (total > MAX_BODY_BYTES) {
          try { await reader.cancel(); } catch {}
          return null;
        }
      }
    }
  } finally {
    try { reader.releaseLock(); } catch {}
  }
  if (total > MAX_BODY_BYTES) return null;
  const out = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    out.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return out;
}

export async function POST(request) {
  const fetchSite = request.headers.get("sec-fetch-site");
  if (fetchSite !== null && fetchSite !== "same-origin") {
    return answer(403);
  }
  const type = (request.headers.get("content-type") || "").split(";")[0].trim().toLowerCase();
  if (type !== "application/x-www-form-urlencoded") {
    return answer(415);
  }
  const declared = request.headers.get("content-length");
  if (declared !== null) {
    const length = Number(declared);
    if (Number.isFinite(length) && length > MAX_BODY_BYTES) {
      return answer(413);
    }
  }
  let body;
  try {
    body = await readBody(request);
  } catch {
    return answer(400);
  }
  if (body === null) return answer(413);

  const params = new URLSearchParams(new TextDecoder().decode(body));
  if ((params.get("website") || "").trim() !== "") {
    return answer(303, "/ask/sent/");
  }
  const email = params.get("email") || "";
  if (!emailOk(email)) {
    return answer(303, "/ask/failed/");
  }
  const text = cleanText(params.get("text") || "");
  const key = process.env.RESEND_API_KEY;
  if (!key) {
    return answer(303, "/ask/failed/");
  }

  const sender = process.env.RESEND_FROM?.trim();
  const from = sender || TEST_SENDER;
  const requestId = await sha256Hex(body);
  const notified = await sendMail(key, `ask/${requestId}`, {
    from,
    to: CONTACT,
    reply_to: email,
    subject: `An invite to Hades: ${email}`,
    text: mailText(email, text),
  }, "invite request");
  if (!notified) return answer(303, "/ask/failed/");

  if (sender) {
    // A changed form message should not send another confirmation to the same address.
    const receiptId = await sha256Hex(new TextEncoder().encode(email));
    await sendMail(key, `ask-receipt/${receiptId}`, {
      from,
      to: email,
      reply_to: CONTACT,
      subject: "We received your Hades invite request",
      text: CONFIRMATION_TEXT,
    }, "invite receipt");
  }
  return answer(303, "/ask/sent/");
}
