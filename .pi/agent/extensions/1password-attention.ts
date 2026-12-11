import { homedir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

const STATUS_ID = "1password-attention";
const ATTENTION_HELPER = join(homedir(), ".dots/no_stow/bin/tmux/agent-attention-notify");

function findOpChild(processes: string): number | undefined {
	const parents = new Map<number, number>();
	const op_pids: number[] = [];
	for (const line of processes.split("\n")) {
		const match = line.trim().match(/^(\d+)\s+(\d+)\s+(.+)$/);
		if (!match) continue;
		const [, pid, parent, command] = match;
		parents.set(Number(pid), Number(parent));
		if (command === "op" || command.endsWith("/op")) op_pids.push(Number(pid));
	}

	for (const pid of op_pids) {
		for (let parent = parents.get(pid); parent; parent = parents.get(parent)) {
			if (parent === process.pid) return pid;
		}
	}
	return undefined;
}

export default function onePasswordAttention(pi: ExtensionAPI): void {
	if (process.platform !== "darwin" || !process.env.TMUX) return;
	const shell_call_ids = new Set<string>();
	let is_attached = false;
	let timer: ReturnType<typeof setInterval> | undefined;
	let is_polling = false;
	let previous_op_pid: number | undefined;
	let is_op_reported = false;

	function stopPolling(): void {
		clearInterval(timer);
		timer = undefined;
		previous_op_pid = undefined;
		is_op_reported = false;
	}

	function detach(ctx: ExtensionContext): void {
		if (!is_attached) return;
		is_attached = false;
		shell_call_ids.clear();
		stopPolling();
		ctx.ui.setStatus(STATUS_ID, undefined);
	}

	async function poll(): Promise<void> {
		if (is_polling || !timer) return;
		is_polling = true;
		const current_timer = timer;
		try {
			// comm contains the executable name, not argv or environment variables.
			const result = await pi.exec("/bin/ps", ["-axww", "-o", "pid=,ppid=,comm="], { timeout: 1000 });
			if (timer !== current_timer || result.code !== 0) return;

			const op_pid = findOpChild(result.stdout);
			const is_waiting = op_pid !== undefined && op_pid === previous_op_pid;
			previous_op_pid = op_pid;
			if (!is_waiting) {
				is_op_reported = false;
			} else if (!is_op_reported) {
				is_op_reported = true;
				await pi.exec(ATTENTION_HELPER, ["--pi-sound"], { timeout: 1000 });
			}
		} catch {
			// Polling and sound are best-effort; neither can block a shell command.
		} finally {
			is_polling = false;
		}
	}

	pi.registerCommand("1password-attention", {
		description: "Turn the 1Password watcher on or off for this Pi session",
		handler: async (args, ctx) => {
			const state = args.trim();
			if (state === "on") {
				is_attached = true;
				ctx.ui.setStatus(STATUS_ID, ctx.ui.theme.style(" 🔑 ", { fg: "text", bg: "selectedBg", bold: true }));
			} else if (state === "off") {
				detach(ctx);
			} else {
				ctx.ui.notify("Use /1password-attention on or /1password-attention off", "warning");
			}
		},
	});

	pi.on("tool_execution_start", (event, ctx) => {
		if (!is_attached || ctx.mode !== "tui" || event.toolName !== "bash") return;
		shell_call_ids.add(event.toolCallId);
		timer ??= setInterval(() => void poll(), 1000);
	});

	pi.on("tool_execution_end", (event) => {
		if (shell_call_ids.delete(event.toolCallId) && shell_call_ids.size === 0) stopPolling();
	});

	pi.on("session_shutdown", (_event, ctx) => {
		detach(ctx);
	});
}
