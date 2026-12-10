export type VerifyOutput = { text: string; exit: number | undefined }

export function summarize(command: string, out: VerifyOutput): string | null
