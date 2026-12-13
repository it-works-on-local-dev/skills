import { createContext, useContext } from "react";

export interface Session {
  userId: string;
  name: string;
}

export const SessionContext = createContext<Session | null>(null);

export function useSession() {
  return useContext(SessionContext);
}
