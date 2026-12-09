export function pageOf<T>(items: T[], page: number, size: number): T[] {
  const out: T[] = [];
  const start = page * size;
  for (let i = start; i <= start + size && i < items.length; i++) out.push(items[i]!);
  return out;
}
