import test, { after } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";

const realFetch = globalThis.fetch;
globalThis.fetch = async () => {
  throw new Error("unexpected network access in ask tests");
};

const CONTACT = "inbox@example.test";
const KEY = "re_test_secret_key";
const SENDER = "Hades <invites@example.test>";
const source = readFileSync(new URL("./ask.mjs", import.meta.url), "utf8");
const code = source.replaceAll("__CONTACT__", CONTACT);
const { POST } = await import("data:text/javascript;base64," + Buffer.from(code).toString("base64"));

after(() => {
  globalThis.fetch = realFetch;
});

function sha256(text) {
  return createHash("sha256").update(text).digest("hex");
}

function formBody(fields) {
  return new URLSearchParams(fields).toString();
}

function formRequest(fields, headers = {}) {
  return new Request("https://hades.example/api/ask/", {
    method: "POST",
    headers: {
      "content-type": "application/x-www-form-urlencoded",
      ...headers,
    },
    body: formBody(fields),
  });
}

async function withSite(options, work) {
  const calls = [];
  const logs = [];
  const previousKey = process.env.RESEND_API_KEY;
  const previousSender = process.env.RESEND_FROM;
  const previousLog = console.log;
  if (options.key === undefined) {
    delete process.env.RESEND_API_KEY;
  } else {
    process.env.RESEND_API_KEY = options.key;
  }
  if (options.sender === undefined) {
    delete process.env.RESEND_FROM;
  } else {
    process.env.RESEND_FROM = options.sender;
  }
  globalThis.fetch = async (url, init) => {
    calls.push({ url: String(url), init });
    if (options.fetchImpl) return await options.fetchImpl(url, init);
    return new Response("", { status: 200 });
  };
  console.log = (...args) => {
    logs.push(args);
  };
  try {
    return await work({ calls, logs });
  } finally {
    console.log = previousLog;
    globalThis.fetch = async () => {
      throw new Error("unexpected network access in ask tests");
    };
    if (previousKey === undefined) {
      delete process.env.RESEND_API_KEY;
    } else {
      process.env.RESEND_API_KEY = previousKey;
    }
    if (previousSender === undefined) {
      delete process.env.RESEND_FROM;
    } else {
      process.env.RESEND_FROM = previousSender;
    }
  }
}

test("site/ask.mjs is a script with the contact placeholder and POST export", () => {
  assert.equal(typeof POST, "function");
  assert.match(source, /__CONTACT__/);
  assert.match(source, /export\s+async\s+function\s+POST/);
  assert.doesNotMatch(source, /^\s*import\s/m);
});

test("a valid request sends the right message through Resend", async () => {
  await withSite({ key: KEY }, async ({ calls, logs }) => {
    const body = formBody({ email: "ada@example.com", text: "Build a tide table\nwith care" });
    const request = new Request("https://hades.example/api/ask/", {
      method: "POST",
      headers: {
        "content-type": "application/x-www-form-urlencoded",
        "sec-fetch-site": "same-origin",
        "origin": "null",
      },
      body,
    });
    const response = await POST(request);
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.equal(calls.length, 1);
    const call = calls[0];
    assert.equal(call.url, "https://api.resend.com/emails");
    assert.equal(call.init.method, "POST");
    const headers = new Headers(call.init.headers);
    assert.equal(headers.get("authorization"), `Bearer ${KEY}`);
    assert.equal(headers.get("content-type"), "application/json");
    assert.equal(headers.get("idempotency-key"), `ask/${sha256(body)}`);
    assert.ok(call.init.signal instanceof AbortSignal);
    const payload = JSON.parse(call.init.body);
    assert.deepEqual(Object.keys(payload).sort(), ["from", "reply_to", "subject", "text", "to"]);
    assert.equal(payload.from, "Hades <onboarding@resend.dev>");
    assert.equal(payload.to, CONTACT);
    assert.equal(payload.reply_to, "ada@example.com");
    assert.equal(payload.subject, "An invite to Hades: ada@example.com");
    assert.ok(payload.text.includes("ada@example.com"));
    assert.ok(payload.text.includes("Build a tide table\nwith care"));
    assert.equal("html" in payload, false);
    assert.deepEqual(logs, [["invite request", 200]]);
    const logged = JSON.stringify(logs);
    assert.ok(!logged.includes("ada@example.com"));
    assert.ok(!logged.includes("tide table"));
    assert.ok(!logged.includes(KEY));
    assert.ok(!logged.includes(CONTACT));
  });
});

test("a verified sender sends a separate receipt to the requester after notifying the team", async () => {
  await withSite({ key: KEY, sender: SENDER }, async ({ calls, logs }) => {
    const email = "ada@example.com";
    const first = await POST(formRequest({ email, text: "Private project details" }));
    const second = await POST(formRequest({ email, text: "Updated project details" }));
    assert.equal(first.headers.get("location"), "/ask/sent/");
    assert.equal(second.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 4);
    const notification = JSON.parse(calls[0].init.body);
    const receipt = JSON.parse(calls[1].init.body);
    assert.equal(notification.from, SENDER);
    assert.equal(notification.to, CONTACT);
    assert.equal(notification.reply_to, email);
    assert.equal(receipt.from, SENDER);
    assert.equal(receipt.to, email);
    assert.equal(receipt.reply_to, CONTACT);
    assert.equal(receipt.subject, "We received your Hades invite request");
    assert.match(receipt.text, /review requests individually/);
    assert.doesNotMatch(receipt.text, /Private project details/);
    assert.equal(calls[1].init.headers["Idempotency-Key"], `ask-receipt/${sha256(email)}`);
    assert.equal(calls[1].init.headers["Idempotency-Key"], calls[3].init.headers["Idempotency-Key"]);
    assert.equal(calls[1].init.body, calls[3].init.body);
    assert.notEqual(calls[0].init.headers["Idempotency-Key"], calls[2].init.headers["Idempotency-Key"]);
    assert.deepEqual(logs.slice(0, 2), [["invite request", 200], ["invite receipt", 200]]);
  });
});

test("a receipt failure leaves the submitted request intact and a failed request sends no receipt", async () => {
  await withSite({
    key: KEY,
    sender: SENDER,
    fetchImpl: async (_url, init) => {
      const payload = JSON.parse(init.body);
      return new Response(null, { status: payload.to === CONTACT ? 200 : 429 });
    },
  }, async ({ calls, logs }) => {
    const response = await POST(formRequest({ email: "ada@example.com" }));
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 2);
    assert.deepEqual(logs, [["invite request", 200], ["invite receipt", 429]]);
  });
  await withSite({
    key: KEY,
    sender: SENDER,
    fetchImpl: async () => new Response(null, { status: 500 }),
  }, async ({ calls }) => {
    const response = await POST(formRequest({ email: "ada@example.com" }));
    assert.equal(response.headers.get("location"), "/ask/failed/");
    assert.equal(calls.length, 1);
  });
});

test("sec-fetch-site must be absent or same-origin, and Origin is ignored", async () => {
  for (const value of ["cross-site", "same-site", "none", "cross-origin", ""]) {
    await withSite({ key: KEY }, async ({ calls, logs }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }, { "sec-fetch-site": value }));
      assert.equal(response.status, 403);
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(response.headers.get("location"), null);
      assert.equal(calls.length, 0);
      assert.deepEqual(logs, []);
    });
  }
  for (const origin of ["https://evil.example", "null"]) {
    await withSite({ key: KEY }, async ({ calls }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }, { origin }));
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/sent/");
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(calls.length, 1);
    });
  }
});

test("only application/x-www-form-urlencoded is taken", async () => {
  for (const contentType of [undefined, "application/json", "text/plain", "multipart/form-data; boundary=x"]) {
    await withSite({ key: KEY }, async ({ calls, logs }) => {
      const headers = new Headers();
      if (contentType !== undefined) headers.set("content-type", contentType);
      const request = { headers, body: null };
      const response = await POST(request);
      assert.equal(response.status, 415);
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(calls.length, 0);
      assert.deepEqual(logs, []);
    });
  }
  await withSite({ key: KEY }, async ({ calls }) => {
    const request = formRequest({ email: "ada@example.com" }, { "content-type": "application/x-www-form-urlencoded; charset=UTF-8" });
    const response = await POST(request);
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 1);
  });
});

test("bodies over 8,000 bytes are refused and reading stops at the limit", async () => {
  await withSite({ key: KEY }, async ({ calls, logs }) => {
    let read = false;
    const request = {
      headers: new Headers({
        "content-type": "application/x-www-form-urlencoded",
        "content-length": "8001",
      }),
      body: {
        getReader() {
          read = true;
          throw new Error("the body should not be read");
        },
      },
    };
    const response = await POST(request);
    assert.equal(response.status, 413);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.equal(calls.length, 0);
    assert.equal(read, false);
    assert.deepEqual(logs, []);
  });

  await withSite({ key: KEY }, async ({ calls }) => {
    const prefix = "email=ada%40example.com&pad=";
    const body = prefix + "a".repeat(8000 - prefix.length);
    assert.equal(body.length, 8000);
    const response = await POST(new Request("https://hades.example/api/ask/", {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body,
    }));
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 1);
  });

  await withSite({ key: KEY }, async ({ calls, logs }) => {
    const encoder = new TextEncoder();
    const full = encoder.encode("email=ada%40example.com&pad=" + "a".repeat(50000));
    let sent = 0;
    const stream = new ReadableStream({
      type: "bytes",
      pull(controller) {
        if (sent >= full.length) {
          controller.close();
          return;
        }
        const view = controller.byobRequest.view;
        const n = Math.min(view.byteLength, full.length - sent);
        view.set(full.subarray(sent, sent + n));
        sent += n;
        controller.byobRequest.respond(n);
      },
    });
    const request = {
      headers: new Headers({
        "content-type": "application/x-www-form-urlencoded",
        "content-length": "10",
      }),
      body: stream,
    };
    const response = await POST(request);
    assert.equal(response.status, 413);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.ok(sent <= 8001);
    assert.ok(sent < full.length);
    assert.equal(calls.length, 0);
    assert.deepEqual(logs, []);
  });
});

test("a filled website trap answers sent and sends nothing", async () => {
  await withSite({ key: KEY, sender: SENDER }, async ({ calls, logs }) => {
    const response = await POST(formRequest({
      email: "not-an-email",
      text: "spam",
      website: "http://spam.example",
    }));
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.equal(calls.length, 0);
    assert.deepEqual(logs, []);
  });
});

test("email must meet the rules and invalid email goes to the failed page", async () => {
  const invalid = [
    "a".repeat(251) + "@b.c",
    "ab.c",
    "a@@b.c",
    "a@b@c.d",
    "a@b",
    "a.b@c",
    " a@b.c",
    "a@b.c ",
    "a b@c.d",
    "a@b.c\n",
    "a\u0000@b.c",
    "@b.c",
    "a@",
    "a@.b",
    "a@b.",
    "a@b..c",
    "a<b@c.d",
    "a>b@c.d",
    "a,b@c.d",
    "a;b@c.d",
    "a\"b@c.d",
  ];
  await withSite({ key: KEY }, async ({ calls, logs }) => {
    for (const email of invalid) {
      const response = await POST(formRequest({ email }));
      assert.equal(response.status, 303, email);
      assert.equal(response.headers.get("location"), "/ask/failed/", email);
      assert.equal(response.headers.get("cache-control"), "no-store", email);
    }
    assert.equal(calls.length, 0);
    assert.deepEqual(logs, []);
  });
});

test("valid unusual addresses and 254 characters are accepted", async () => {
  const valid = [
    "a@b.c",
    "first.last+tag@sub.example.com",
    "a".repeat(250) + "@b.c",
  ];
  for (const email of valid) {
    await withSite({ key: KEY }, async ({ calls }) => {
      const response = await POST(formRequest({ email }));
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/sent/");
      assert.equal(calls.length, 1);
      const payload = JSON.parse(calls[0].init.body);
      assert.equal(payload.reply_to, email);
      assert.equal(payload.subject, `An invite to Hades: ${email}`);
    });
  }
});

test("text control characters are removed except line breaks and text is cut at 1000 characters", async () => {
  await withSite({ key: KEY }, async ({ calls }) => {
    const response = await POST(formRequest({
      email: "ada@example.com",
      text: "one\u0000\u0007\u001f\ttwo\r\nthree\u007f\u0085",
    }));
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 1);
    const payload = JSON.parse(calls[0].init.body);
    assert.ok(payload.text.includes("one"));
    assert.ok(payload.text.includes("two\r\nthree"));
    assert.doesNotMatch(payload.text, /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f]/);
  });

  await withSite({ key: KEY }, async ({ calls }) => {
    const longText = "x".repeat(1500);
    const response = await POST(formRequest({ email: "ada@example.com", text: longText }));
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/sent/");
    assert.equal(calls.length, 1);
    const payload = JSON.parse(calls[0].init.body);
    assert.ok(payload.text.includes("x".repeat(1000)));
    assert.ok(!payload.text.includes("x".repeat(1001)));
  });
});

test("Resend 2xx answers sent, and anything else answers failed", async () => {
  for (const status of [200, 201, 204, 299]) {
    await withSite({
      key: KEY,
      fetchImpl: async () => new Response(null, { status }),
    }, async ({ calls, logs }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }));
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/sent/");
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(calls.length, 1);
      assert.deepEqual(logs, [["invite request", status]]);
      assert.equal(JSON.stringify(logs).includes("ada@example.com"), false);
    });
  }
  for (const status of [300, 400, 429, 500]) {
    await withSite({
      key: KEY,
      fetchImpl: async () => new Response("", { status }),
    }, async ({ calls, logs }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }));
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/failed/");
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(calls.length, 1);
      assert.deepEqual(logs, [["invite request", status]]);
      assert.equal(JSON.stringify(logs).includes("ada@example.com"), false);
    });
  }
  await withSite({
    key: KEY,
    fetchImpl: async () => {
      throw new Error("network down with ada@example.com and " + KEY);
    },
  }, async ({ calls, logs }) => {
    const response = await POST(formRequest({ email: "ada@example.com", text: "secret text" }));
    assert.equal(response.status, 303);
    assert.equal(response.headers.get("location"), "/ask/failed/");
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.equal(calls.length, 1);
    assert.deepEqual(logs, [["invite request", "unavailable"]]);
  });
});

test("without a key the request answers failed and sends nothing", async () => {
  for (const key of [undefined, ""]) {
    await withSite({ key }, async ({ calls, logs }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }));
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/failed/");
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.equal(calls.length, 0);
      assert.deepEqual(logs, []);
    });
  }
});

test("the Resend call has an 8 second timeout and a timeout answers failed", async () => {
  const originalTimeout = AbortSignal.timeout;
  let asked = null;
  const controller = new AbortController();
  AbortSignal.timeout = (ms) => {
    asked = ms;
    controller.abort();
    return controller.signal;
  };
  try {
    await withSite({
      key: KEY,
      fetchImpl: async (url, init) => {
        assert.equal(init.signal, controller.signal);
        if (init.signal.aborted) throw new Error("aborted");
        return new Response("", { status: 200 });
      },
    }, async ({ calls, logs }) => {
      const response = await POST(formRequest({ email: "ada@example.com" }));
      assert.equal(asked, 8000);
      assert.equal(calls.length, 1);
      assert.equal(response.status, 303);
      assert.equal(response.headers.get("location"), "/ask/failed/");
      assert.equal(response.headers.get("cache-control"), "no-store");
      assert.deepEqual(logs, [["invite request", "unavailable"]]);
    });
  } finally {
    AbortSignal.timeout = originalTimeout;
  }
});
