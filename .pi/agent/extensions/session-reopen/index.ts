import { readFile, stat } from "node:fs/promises";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
	let stop: (() => void) | undefined;

	pi.on("session_start", async (_event, ctx) => {
		stop?.();
		if (ctx.mode !== "tui") return;
		ctx.ui.setStatus("session-reopen", undefined);
		const file = ctx.sessionManager.getSessionFile();
		if (!file) return;

		let isActive = true;
		let isChecking = false;
		let isStale = false;
		let lastVersion: string | undefined;
		const check = async () => {
			if (!isActive || isChecking || isStale) return;
			isChecking = true;
			try {
				// New sessions do not have a log until the first message is saved.
				const info = await stat(file, { bigint: true }).catch(() => undefined);
				if (!isActive || !info) return;
				const version = `${info.ino}:${info.size}:${info.mtimeNs}:${info.ctimeNs}`;
				if (version === lastVersion) return;
				const log = await readFile(file, "utf8").catch(() => undefined);
				if (!isActive || log === undefined) return;
				lastVersion = version;

				// Pi persists local entries synchronously. Use the current in-memory IDs,
				// not the last disk entry, since local writes can follow external ones.
				const knownIds = new Set(ctx.sessionManager.getEntries().map((entry) => entry.id));
				if (hasMissingMessage(log, knownIds)) {
					isStale = true;
					const theme = ctx.ui.theme;
					ctx.ui.setStatus("session-reopen", theme.fg("error", theme.bold("-! REOPEN !-")));
				}
			} finally {
				isChecking = false;
			}
		};

		const timer = setInterval(check, 1000);
		timer.unref();
		stop = () => {
			isActive = false;
			clearInterval(timer);
			ctx.ui.setStatus("session-reopen", undefined);
			stop = undefined;
		};
		await check();
	});

	pi.on("session_shutdown", () => stop?.());
}

function hasMissingMessage(log: string, knownIds: Set<string>): boolean {
	const lines = log.split("\n");
	lines.pop(); // The writer may not have finished the final record yet.
	for (const line of lines) {
		let entry;
		try {
			entry = JSON.parse(line);
		} catch {
			continue;
		}
		if (entry?.type === "message" && typeof entry.id === "string" && !knownIds.has(entry.id)
			&& (entry.message?.role === "user" || entry.message?.role === "assistant")) return true;
	}
	return false;
}
