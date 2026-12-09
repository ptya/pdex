import { useEffect, useState } from 'react';

export function Feed() {
  const [items, setItems] = useState<{ id: string; title: string }[]>([]);
  const [next, setNext] = useState<string | null>(null);

  const load = async (after?: string) => {
    const res = await fetch('/feed' + (after ? `?after=${after}` : ''));
    const data = await res.json();
    setItems((prev) => [...prev, ...data.items]);
    setNext(data.nextCursor);
  };

  useEffect(() => { load(); }, []);

  return (
    <ul>
      {items.map((i) => <li key={i.id}>{i.title}</li>)}
      {next && <button onClick={() => load(next)}>More</button>}
    </ul>
  );
}
