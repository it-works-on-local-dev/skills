import { createHmac, timingSafeEqual } from "node:crypto";

const secret = process.env.SESSION_SECRET ?? "";

function mac(value: string) {
  return createHmac("sha256", secret).update(value).digest("hex");
}

export function sign(value: string) {
  return `${value}.${mac(value)}`;
}

export function verify(signed: string | undefined) {
  if (!signed) return null;
  const at = signed.lastIndexOf(".");
  const value = signed.slice(0, at);
  const given = Buffer.from(signed.slice(at + 1));
  const wanted = Buffer.from(mac(value));
  return given.length === wanted.length && timingSafeEqual(given, wanted) ? value : null;
}
