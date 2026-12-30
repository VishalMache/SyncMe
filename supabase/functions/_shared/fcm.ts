import { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

const base64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");

async function accessToken(): Promise<string> {
  const pem = Deno.env.get("FCM_SERVICE_ACCOUNT_KEY")!.replace(/\\n/g, "\n");
  const now = Math.floor(Date.now() / 1000);
  const encode = (o: object) => base64Url(new TextEncoder().encode(JSON.stringify(o)));
  const input = `${encode({ alg: "RS256", typ: "JWT" })}.${encode({
    iss: Deno.env.get("FCM_SERVICE_ACCOUNT_EMAIL")!,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    exp: now + 3600,
    iat: now,
  })}`;
  const der = Uint8Array.from(
    atob(pem.replace(/-----[A-Z ]+-----/g, "").replace(/\s/g, "")),
    (c) => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(input),
  );
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth2:grant-type:jwt-bearer&assertion=${input}.${
      base64Url(new Uint8Array(signature))
    }`,
  });
  if (!res.ok) throw new Error(`FCM sign-in failed: ${res.status}`);
  return (await res.json()).access_token;
}

export interface Push {
  title: string;
  body: string;
  /** Android channel created by the app in FcmService. */
  channel: "syncme_sos" | "syncme_general";
  /** A later push with the same tag replaces the earlier one. */
  tag: string;
  data: Record<string, string>;
}

/**
 * Pushes to every current member of the room except `exceptUser`.
 * The system draws the notification, so it shows even when the app is closed.
 * Returns how many people have at least one device that accepted it.
 */
export async function pushToRoom(
  admin: SupabaseClient, roomId: string, exceptUser: string, push: Push,
): Promise<number> {
  const { data: members, error } = await admin.from("room_members")
    .select("user_id").eq("room_id", roomId).is("left_at", null).neq("user_id", exceptUser);
  if (error) throw error;
  if (!members.length) return 0;
  const { data: devices, error: deviceError } = await admin.from("device_tokens")
    .select("token, user_id").in("user_id", members.map((m) => m.user_id));
  if (deviceError) throw deviceError;
  if (!devices.length) return 0;

  const bearer = await accessToken();
  const url = `https://fcm.googleapis.com/v1/projects/${Deno.env.get("FCM_PROJECT_ID")!}/messages:send`;
  const reached = new Set<string>();
  await Promise.allSettled(devices.map(async ({ token, user_id }) => {
    const res = await fetch(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${bearer}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: push.title, body: push.body },
          data: push.data,
          android: {
            priority: "HIGH",
            notification: { channel_id: push.channel, tag: push.tag },
          },
          apns: { payload: { aps: { sound: "default" } } },
        },
      }),
    });
    if (res.ok) reached.add(user_id);
    else if (res.status === 404) await admin.from("device_tokens").delete().eq("token", token);
    else console.error("FCM rejected a message", res.status, await res.text());
  }));
  return reached.size;
}
