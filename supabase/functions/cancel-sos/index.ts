import { json, serveAuthed } from "../_shared/http.ts";
import { pushToRoom } from "../_shared/fcm.ts";

serveAuthed(async ({ user, asUser, admin }, body) => {
  const { data, error } = await asUser.rpc("cancel_sos", {
    p_id: body.id, p_room_id: body.room_id,
  });
  if (error) throw error;
  if (data.error) return json(data, 403);

  if (data.sos.notified_at) {
    try {
      await pushToRoom(admin, data.sos.room_id, user.id, {
        title: `${data.name} is safe`,
        body: "The SOS was cancelled.",
        channel: "syncme_general",
        tag: `sos-${data.sos.id}`,
        data: { type: "sos_cancelled", room_id: data.sos.room_id, sos_event_id: data.sos.id },
      });
    } catch (e) {
      console.error("All-clear push failed", e);
    }
  }
  return json({ ok: true });
});
