import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

async function getAccessToken(): Promise<string> {
  const serviceAccountEmail = Deno.env.get("FCM_SERVICE_ACCOUNT_EMAIL")!;
  const privateKey = Deno.env.get("FCM_SERVICE_ACCOUNT_KEY")!
    .replace(/\\n/g, "\n");

  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const payload = {
    iss: serviceAccountEmail,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    exp: now + 3600,
    iat: now,
  };

  const encode = (obj: object) =>
    btoa(JSON.stringify(obj))
      .replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");

  const signingInput = `${encode(header)}.${encode(payload)}`;

  const keyData = privateKey
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");

  const binaryKey = Uint8Array.from(atob(keyData), (c) => c.charCodeAt(0));
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8", binaryKey,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false, ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", cryptoKey,
    new TextEncoder().encode(signingInput)
  );

  const jwt = `${signingInput}.${btoa(
    String.fromCharCode(...new Uint8Array(signature))
  ).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_")}`;

  const tokenResponse = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth2:grant-type:jwt-bearer&assertion=${jwt}`,
  });

  const { access_token } = await tokenResponse.json();
  return access_token;
}

async function sendFcmNotification(
  tokens: string[],
  data: Record<string, string>
): Promise<number> {
  if (tokens.length === 0) return 0;
  const accessToken = await getAccessToken();
  const projectId = Deno.env.get("FCM_PROJECT_ID")!;

  const results = await Promise.allSettled(
    tokens.map((token) =>
      fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
        {
          method: "POST",
          headers: {
            "Authorization": `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: { token, data, android: { priority: "HIGH" } },
          }),
        }
      )
    )
  );

  return results.filter((r) => r.status === "fulfilled").length;
}

serve(async (req) => {
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return new Response("Unauthorized", { status: 401 });

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    const jwt = authHeader.replace("Bearer ", "");
    const { data: { user }, error: authError } = await supabase.auth.getUser(jwt);
    if (authError || !user) return new Response("Unauthorized", { status: 401 });

    const { room_id, latitude, longitude } = await req.json();
    if (!room_id || !latitude || !longitude)
      return new Response("Missing fields", { status: 400 });

    // Rate limit — no SOS in same room within 60 seconds
    const oneMinuteAgo = new Date(Date.now() - 60000).toISOString();
    const { data: recentSos } = await supabase
      .from("sos_events")
      .select("id")
      .eq("room_id", room_id)
      .eq("is_cancelled", false)
      .gte("triggered_at", oneMinuteAgo)
      .maybeSingle();

    if (recentSos) {
      return new Response(
        JSON.stringify({ error: "SOS already active in this room" }),
        { status: 429, headers: { "Content-Type": "application/json" } }
      );
    }

    const { data: sosEvent, error: insertError } = await supabase
      .from("sos_events")
      .insert({ room_id, triggered_by: user.id, latitude, longitude })
      .select()
      .single();

    if (insertError) throw insertError;

    const { data: members } = await supabase
      .from("room_members")
      .select("users(fcm_token)")
      .eq("room_id", room_id)
      .neq("user_id", user.id);

    const tokens = members
      ?.map((m: any) => m.users?.fcm_token)
      .filter(Boolean) ?? [];

    const notifiedCount = await sendFcmNotification(tokens, {
      type: "sos_alert",
      sos_event_id: sosEvent.id,
      room_id,
      triggered_by_name: user.user_metadata?.full_name ?? "A member",
      latitude: latitude.toString(),
      longitude: longitude.toString(),
      triggered_at: sosEvent.triggered_at,
    });

    await supabase
      .from("sos_events")
      .update({ notified_count: notifiedCount })
      .eq("id", sosEvent.id);

    return new Response(
      JSON.stringify({ sos_event_id: sosEvent.id, notified_count: notifiedCount }),
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});