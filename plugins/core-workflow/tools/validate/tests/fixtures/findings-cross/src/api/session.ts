export function isExpired(expiresAt: number, now = Date.now()): boolean {
  return now > expiresAt;
}

export function remainingSeconds(expiresAt: number, now = Date.now()): number {
  return Math.round(expiresAt - now / 1000);
}
