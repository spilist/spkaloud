import { once } from "node:events";
import { preview } from "vite";

const parent = process.send && once(process, "disconnect");
if (parent && !process.connected) process.exit(0);
const server = await preview({
  logLevel: parent ? "warn" : "info",
  preview: { host: "127.0.0.1", port: parent ? 0 : Number(process.env.PORT || 4173) },
});
if (parent) {
  try {
    if (process.connected) process.send?.(server.resolvedUrls?.local[0] ?? null);
    await parent;
  } finally {
    await server.close();
  }
} else {
  server.printUrls();
}
