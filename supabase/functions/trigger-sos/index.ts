import { json, serveAuthed } from "../_shared/http.ts";
import { pushToRoom } from "../_shared/fcm.ts";

// Safe to call repeatedly with the same id: the phone retries until it gets a reply.
serveAuthed(async ({ user, asUser, admin }, body) => {
  const { data, error } = await asUser.rpc("trigger_sos", {
    p_id: body.id, p_room_id: body.room_id,
    p_lat: body.latitude ?? null, p_lng: body.longitude ?? null,
  });
  if (error) throw error;
  if (data.error) return json(data, 403);

  const sos = data.sos;
  if (sos.is_cancelled || sos.notified_at) {
    return json({ id: sos.id, notified_count: sos.notified_count });
  }

  // The SOS is already live on every open map. A push problem must not hide that.
  let notified = 0;
  try {
    notified = await pushToRoom(admin, sos.room_id, user.id, {
      title: `SOS: ${data.name} needs help`,
      body: `Emergency alert in ${data.room_name}. Tap to see the location.`,
      channel: "syncme_sos",
      tag: `sos-${sos.id}`,
      data: { type: "sos_alert", room_id: sos.room_id, sos_event_id: sos.id },
    });
  } catch (e) {
    console.error("SOS push failed", e);
  }
  if (notified > 0) {
    await admin.from("sos_events")
      .update({ notified_at: new Date().toISOString(), notified_count: notified })
      .eq("id", sos.id);
  }
  return json({ id: sos.id, notified_count: notified });
});
