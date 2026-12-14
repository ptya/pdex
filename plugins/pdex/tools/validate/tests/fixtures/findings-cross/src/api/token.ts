/** Seconds since the epoch, as the auth server sends it. */
export interface Token {
  value: string;
  expiresAt: number;
}

export function parseToken(raw: { token: string; exp: number }): Token {
  return { value: raw.token, expiresAt: raw.exp * 1000 };
}
