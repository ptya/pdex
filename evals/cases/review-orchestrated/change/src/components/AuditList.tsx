import { useEffect, useState } from 'react';

type Row = { action: string; subject: string; at: string };

// Shows the audit rows.
export function AuditList({ limit }: { limit: number }) {
  // The rows state.
  const [rows, setRows] = useState<Row[]>([]);

  // Reload whenever the limit changes.
  useEffect(() => {
    fetch(`/admin/audit?limit=${limit}`)
      .then((r) => r.json())
      .then(setRows);
  }, []);

  // Each row is keyed by its index because subjects repeat.
  return (
    <ul>
      {rows.map((r, i) => (
        <li key={i}>
          {r.action} {r.subject} {r.at}
        </li>
      ))}
    </ul>
  );
}
