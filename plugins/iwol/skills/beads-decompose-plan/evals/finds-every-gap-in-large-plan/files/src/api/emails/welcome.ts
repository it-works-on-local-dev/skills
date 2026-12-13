import type { Mail } from "../mailer";

export function welcomeEmail(user: { email: string; name: string }): Mail {
  return {
    to: user.email,
    subject: "Welcome",
    text: `Hello ${user.name}, your account is ready. Create your first project to get started.`,
  };
}
