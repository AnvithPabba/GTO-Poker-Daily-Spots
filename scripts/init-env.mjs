import { randomBytes } from "node:crypto";
import { chmod, copyFile, readFile, writeFile } from "node:fs/promises";

const target = new URL("../.env", import.meta.url);
const example = new URL("../.env.example", import.meta.url);

try {
  await readFile(target, "utf8");
  await chmod(target, 0o600);
  console.log("using existing .env");
} catch (error) {
  if (error.code !== "ENOENT") throw error;
  await copyFile(example, target);
  const source = await readFile(target, "utf8");
  const generated = source.split("\n").map((line) => {
    if (!line.endsWith("=GENERATE")) return line;
    return `${line.slice(0, -"GENERATE".length)}${randomBytes(32).toString("hex")}`;
  }).join("\n");
  await writeFile(target, generated, { mode: 0o600 });
  await chmod(target, 0o600);
  console.log("created private .env with random local credentials");
}
