#!/usr/bin/env node
// MCP server (stdio, JSON-RPC newline-delimited) untuk akses SSH ke server development SumoPod.
// Konfigurasi lewat environment variable:
//   SUMOPOD_HOST      (wajib)  hostname/IP server
//   SUMOPOD_USER      (wajib)  user SSH
//   SUMOPOD_PORT      (opsional, default 22)
//   SUMOPOD_KEY_PATH  (opsional) path private key, contoh C:\Users\me\.ssh\id_ed25519

import { spawn } from "node:child_process";
import { createInterface } from "node:readline";

const PROTOCOL_VERSION = "2024-11-05";
const MAX_OUTPUT = 1024 * 1024;
const DEFAULT_TIMEOUT_MS = 60_000;

const cfg = {
  host: process.env.SUMOPOD_HOST,
  user: process.env.SUMOPOD_USER,
  port: process.env.SUMOPOD_PORT || "22",
  keyPath: process.env.SUMOPOD_KEY_PATH,
};

function sshArgs(remoteCommand) {
  const args = [
    "-p", cfg.port,
    "-o", "BatchMode=yes",
    "-o", "StrictHostKeyChecking=accept-new",
    "-o", "ConnectTimeout=15",
  ];
  if (cfg.keyPath) args.push("-i", cfg.keyPath);
  args.push(`${cfg.user}@${cfg.host}`, remoteCommand);
  return args;
}

function runSsh(remoteCommand, { stdin, timeoutMs = DEFAULT_TIMEOUT_MS } = {}) {
  return new Promise((resolve) => {
    if (!cfg.host || !cfg.user) {
      resolve({ code: -1, stdout: "", stderr: "SUMOPOD_HOST dan SUMOPOD_USER belum di-set." });
      return;
    }
    const child = spawn("ssh", sshArgs(remoteCommand), { windowsHide: true });
    let stdout = "";
    let stderr = "";
    let timedOut = false;
    const timer = setTimeout(() => {
      timedOut = true;
      child.kill();
    }, timeoutMs);

    child.stdout.on("data", (d) => {
      if (stdout.length < MAX_OUTPUT) stdout += d.toString("utf8");
    });
    child.stderr.on("data", (d) => {
      if (stderr.length < MAX_OUTPUT) stderr += d.toString("utf8");
    });
    child.on("error", (err) => {
      clearTimeout(timer);
      resolve({ code: -1, stdout, stderr: String(err.message) });
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      if (timedOut) stderr += `\n[timeout setelah ${timeoutMs} ms]`;
      resolve({ code: code ?? -1, stdout, stderr });
    });

    if (stdin !== undefined) child.stdin.end(stdin, "utf8");
    else child.stdin.end();
  });
}

// Quote untuk shell POSIX di sisi remote.
function shQuote(s) {
  return `'${String(s).replace(/'/g, `'\\''`)}'`;
}

function formatResult({ code, stdout, stderr }) {
  let text = "";
  if (stdout) text += stdout;
  if (stderr) text += (text ? "\n" : "") + `[stderr]\n${stderr}`;
  text += `\n[exit code: ${code}]`;
  return { content: [{ type: "text", text }], isError: code !== 0 };
}

const tools = [
  {
    name: "ssh_exec",
    description: "Jalankan perintah shell di server development SumoPod lewat SSH. Mengembalikan stdout, stderr, dan exit code.",
    inputSchema: {
      type: "object",
      properties: {
        command: { type: "string", description: "Perintah yang dijalankan di shell remote." },
        timeout_ms: { type: "number", description: "Batas waktu eksekusi dalam ms (default 60000)." },
      },
      required: ["command"],
      additionalProperties: false,
    },
    handler: async ({ command, timeout_ms }) =>
      formatResult(await runSsh(command, { timeoutMs: timeout_ms ?? DEFAULT_TIMEOUT_MS })),
  },
  {
    name: "ssh_read_file",
    description: "Baca isi file di server development SumoPod.",
    inputSchema: {
      type: "object",
      properties: {
        path: { type: "string", description: "Path file di server remote." },
      },
      required: ["path"],
      additionalProperties: false,
    },
    handler: async ({ path }) => formatResult(await runSsh(`cat -- ${shQuote(path)}`)),
  },
  {
    name: "ssh_write_file",
    description: "Tulis (timpa) file di server development SumoPod dengan konten yang diberikan.",
    inputSchema: {
      type: "object",
      properties: {
        path: { type: "string", description: "Path file tujuan di server remote." },
        content: { type: "string", description: "Isi file yang akan ditulis." },
      },
      required: ["path", "content"],
      additionalProperties: false,
    },
    handler: async ({ path, content }) =>
      formatResult(await runSsh(`cat > ${shQuote(path)}`, { stdin: content })),
  },
];

const toolByName = new Map(tools.map((t) => [t.name, t]));

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + "\n");
}

function reply(id, result) {
  send({ jsonrpc: "2.0", id, result });
}

function replyError(id, code, message) {
  send({ jsonrpc: "2.0", id, error: { code, message } });
}

async function handle(msg) {
  const { id, method, params } = msg;
  const isRequest = id !== undefined && id !== null;

  switch (method) {
    case "initialize":
      return reply(id, {
        protocolVersion: PROTOCOL_VERSION,
        capabilities: { tools: {} },
        serverInfo: { name: "sumopod-ssh", version: "1.0.0" },
      });
    case "notifications/initialized":
    case "notifications/cancelled":
      return;
    case "ping":
      return isRequest && reply(id, {});
    case "tools/list":
      return reply(id, {
        tools: tools.map(({ name, description, inputSchema }) => ({ name, description, inputSchema })),
      });
    case "tools/call": {
      const tool = toolByName.get(params?.name);
      if (!tool) return replyError(id, -32602, `Tool tidak dikenal: ${params?.name}`);
      try {
        return reply(id, await tool.handler(params.arguments ?? {}));
      } catch (err) {
        return reply(id, { content: [{ type: "text", text: String(err?.message ?? err) }], isError: true });
      }
    }
    default:
      if (isRequest) replyError(id, -32601, `Method tidak didukung: ${method}`);
  }
}

const rl = createInterface({ input: process.stdin });
rl.on("line", (line) => {
  if (!line.trim()) return;
  let msg;
  try {
    msg = JSON.parse(line);
  } catch {
    return replyError(null, -32700, "Parse error");
  }
  handle(msg).catch((err) => {
    if (msg.id !== undefined) replyError(msg.id, -32603, String(err?.message ?? err));
  });
});
