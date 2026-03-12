import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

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

    // Fetch groups where user is a member - bypass RLS using service role
    const { data: groupMembers, error: membersError } = await supabase
      .from("group_members")
      .select("group_id, groups(*)")
      .eq("user_id", user.id);

    if (membersError) throw membersError;

    const groups = groupMembers
      ?.map((row: any) => row.groups)
      .filter((g: any) => g !== null) ?? [];

    return new Response(
      JSON.stringify(groups),
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});