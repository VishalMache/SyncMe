import { json, serveAuthed } from "../_shared/http.ts";

serveAuthed(async ({ user, admin }) => {
  const { data: files } = await admin.storage.from("avatars").list(user.id);
  if (files?.length) {
    const { error } = await admin.storage.from("avatars")
      .remove(files.map((f) => `${user.id}/${f.name}`));
    if (error) throw error;
  }
  const { error } = await admin.rpc("purge_user", { p_user_id: user.id });
  if (error) throw error;
  const { error: authError } = await admin.auth.admin.deleteUser(user.id);
  if (authError) throw authError;
  return json({ ok: true });
});
