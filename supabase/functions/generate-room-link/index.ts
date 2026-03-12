import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function generateCode(length: number): string {
  const chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
  return Array.from({ length }, () =>
    chars[Math.floor(Math.random() * chars.length)]
  ).join("");
}

serve(async (req: Request) => {
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return new Response("Unauthorized", { status: 401 });

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const jwt = authHeader.replace("Bearer ", "");
    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser(jwt);
    if (authError || !user) return new Response("Unauthorized", { status: 401 });

    const body = await req.json();
    const room_id: string = body.room_id;
    if (!room_id) return new Response("Missing room_id", { status: 400 });

    const { data: room } = await supabase
      .from("rooms")
      .select("*")
      .eq("id", room_id)
      .eq("created_by", user.id)
      .single();

    if (!room) return new Response("Not authorized", { status: 403 });

    const roomCode = generateCode(6);
    const roomLinkToken = crypto.randomUUID();

    await supabase
      .from("rooms")
      .update({
        room_code: roomCode,
        room_link_token: roomLinkToken,
      })
      .eq("id", room_id);

    return new Response(
      JSON.stringify({
        room_code: roomCode,
        room_url: `https://syncup.app/join/room/${roomLinkToken}`,
      }),
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (e: unknown) {
    const message = e instanceof Error ? e.message : "Unknown error";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});