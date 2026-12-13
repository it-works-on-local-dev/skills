import { useSearchParams } from "react-router-dom";

export function SignInPage() {
  const [params] = useSearchParams();
  return (
    <main>
      <h1>Sign in</h1>
      <form method="post" action={`/api/sign-in?next=${encodeURIComponent(params.get("next") ?? "/projects")}`}>
        <label>
          Email <input type="email" name="email" required />
        </label>
        <label>
          Password <input type="password" name="password" required />
        </label>
        <button type="submit">Sign in</button>
      </form>
    </main>
  );
}
