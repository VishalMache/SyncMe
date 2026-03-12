import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function generateCode(length: number): string {
  const chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
  return Array.from({ length }, () =>
    chars[Math.floor(Math.random() * chars.length)]
  ).join("");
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

    const { group_id } = await req.json();
    if (!group_id) return new Response("Missing group_id", { status: 400 });

    // Verify user is group owner
    const { data: group } = await supabase
      .from("groups")
      .select("*")
      .eq("id", group_id)
      .eq("owner_id", user.id)
      .single();

    if (!group) return new Response("Not authorized", { status: 403 });

    const inviteCode = generateCode(6);
    const inviteLinkToken = crypto.randomUUID();

    await supabase
      .from("groups")
      .update({
        invite_code: inviteCode,
        invite_link_token: inviteLinkToken,
      })
      .eq("id", group_id);

    return new Response(
      JSON.stringify({
        invite_code: inviteCode,
        invite_url: `https://syncup.app/join/group/${inviteLinkToken}`,
      }),
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});