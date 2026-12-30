import { json, serveAuthed } from "../_shared/http.ts";
import { pushToRoom } from "../_shared/fcm.ts";

// Called by the sender's phone once the message is saved.
serveAuthed(async ({ user, admin }, body) => {
  // Claims the message, so retries cannot notify twice.
  const { data: message, error } = await admin.from("room_messages")
    .update({ push_sent_at: new Date().toISOString() })
    .eq("id", body.message_id).eq("sender_id", user.id).is("push_sent_at", null)
    .select("room_id, sender_name, content, rooms(name)").maybeSingle();
  if (error) throw error;
  if (!message) return json({ ok: true });

  await pushToRoom(admin, message.room_id, user.id, {
    title: `${message.sender_name} in ${(message.rooms as any)?.name ?? "your trip"}`,
    body: message.content.slice(0, 200),
    channel: "syncme_general",
    tag: `chat-${message.room_id}`,
    data: { type: "chat", room_id: message.room_id },
  });
  return json({ ok: true });
});
