export function position(ms: number): string {
  const minutes = String(Math.floor(ms / 60000)).padStart(2, "0");
  const seconds = ((ms % 60000) / 1000).toFixed(3).padStart(6, "0");
  return `${minutes}:${seconds}`;
}
