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
    exp: now + 3600, iat: now,
  };
  const encode = (obj: object) =>
    btoa(JSON.stringify(obj)).replace(/=/g,"").replace(/\+/g,"-").replace(/\//g,"_");
  const signingInput = `${encode(header)}.${encode(payload)}`;
  const keyData = privateKey
    .replace("-----BEGIN PRIVATE KEY-----","")
    .replace("-----END PRIVATE KEY-----","")
    .replace(/\s/g,"");
  const binaryKey = Uint8Array.from(atob(keyData),(c)=>c.charCodeAt(0));
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8", binaryKey,
    { name:"RSASSA-PKCS1-v1_5", hash:"SHA-256" },
    false, ["sign"]
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", cryptoKey,
    new TextEncoder().encode(signingInput)
  );
  const jwt = `${signingInput}.${btoa(
    String.fromCharCode(...new Uint8Array(signature))
  ).replace(/=/g,"").replace(/\+/g,"-").replace(/\//g,"_")}`;
  const tokenResponse = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth2:grant-type:jwt-bearer&assertion=${jwt}`,
  });
  const { access_token } = await tokenResponse.json();
  return access_token;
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

    const { sos_event_id } = await req.json();
    if (!sos_event_id) return new Response("Missing sos_event_id", { status: 400 });

    const { data: sosEvent } = await supabase
      .from("sos_events")
      .select("*")
      .eq("id", sos_event_id)
      .eq("triggered_by", user.id)
      .single();

    if (!sosEvent) return new Response("Not found or not authorized", { status: 403 });

    await supabase
      .from("sos_events")
      .update({ is_cancelled: true, cancelled_at: new Date().toISOString() })
      .eq("id", sos_event_id);

    const { data: members } = await supabase
      .from("room_members")
      .select("users(fcm_token)")
      .eq("room_id", sosEvent.room_id)
      .neq("user_id", user.id);

    const tokens = members
      ?.map((m: any) => m.users?.fcm_token)
      .filter(Boolean) ?? [];

    if (tokens.length > 0) {
      const accessToken = await getAccessToken();
      const projectId = Deno.env.get("FCM_PROJECT_ID")!;
      await Promise.allSettled(
        tokens.map((token) =>
          fetch(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
            method: "POST",
            headers: {
              "Authorization": `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token,
                data: { type: "SOS_CANCELLED", sos_event_id, room_id: sosEvent.room_id },
                android: { priority: "HIGH" },
              },
            }),
          })
        )
      );
    }

    return new Response(JSON.stringify({ success: true }), {
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500, headers: { "Content-Type": "application/json" },
    });
  }
});