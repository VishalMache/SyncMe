import { createClient, SupabaseClient, User } from "https://esm.sh/@supabase/supabase-js@2";

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

export interface Caller {
  user: User;
  /** Acts as the caller, so row level security and auth.uid() apply. */
  asUser: SupabaseClient;
  /** Bypasses row level security. Use only after the caller is authorised. */
  admin: SupabaseClient;
}

/** Runs `handler` for signed-in callers and turns every failure into JSON. */
export const serveAuthed = (handler: (caller: Caller, body: any) => Promise<Response>) =>
  Deno.serve(async (req) => {
    try {
      const authorization = req.headers.get("Authorization");
      if (!authorization) return json({ error: "not_signed_in" }, 401);
      const url = Deno.env.get("SUPABASE_URL")!;
      const noSession = { auth: { persistSession: false } };
      const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, noSession);
      const { data, error } = await admin.auth.getUser(authorization.replace("Bearer ", ""));
      if (error || !data.user) return json({ error: "not_signed_in" }, 401);
      const asUser = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
        ...noSession,
        global: { headers: { Authorization: authorization } },
      });
      const body = await req.json().catch(() => ({}));
      return await handler({ user: data.user, asUser, admin }, body);
    } catch (e) {
      console.error(e);
      return json({ error: "server_error" }, 500);
    }
  });
