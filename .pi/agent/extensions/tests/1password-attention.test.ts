import assert from "node:assert/strict";
import test, { type TestContext } from "node:test";
import extension from "../1password-attention.ts";

function setup(t: TestContext) {
	const originalPlatform = Object.getOwnPropertyDescriptor(process, "platform")!;
	const { DEV_ROOT, TMUX } = process.env;
	Object.defineProperty(process, "platform", { value: "darwin" });
	delete process.env.DEV_ROOT;
	process.env.TMUX = "/tmp/tmux/example,1,0";
	t.after(() => {
		Object.defineProperty(process, "platform", originalPlatform);
		for (const [key, value] of Object.entries({ DEV_ROOT, TMUX })) {
			if (value === undefined) delete process.env[key];
			else process.env[key] = value;
		}
	});
	t.mock.timers.enable({ apis: ["setInterval"] });

	const handlers = new Map<string, (event: unknown, ctx: any) => void>();
	const setStatus = t.mock.fn();
	const style = t.mock.fn((text: string, _options: unknown) => `styled:${text}`);
	const notify = t.mock.fn();
	const ctx = { mode: "tui", cwd: "/tmp/another-project", ui: { setStatus, notify, theme: { style } } };
	let stdout = "";
	const exec = t.mock.fn(async (_command: string, _args: string[]) => ({ code: 0, stdout }));
	const commands = new Map<string, (args: string, ctx: any) => void>();
	extension({
		on: (name: string, handler: (event: unknown, ctx: any) => void) => handlers.set(name, handler),
		registerCommand: (name: string, { handler }: { handler: (args: string, ctx: any) => void }) => commands.set(name, handler),
		exec,
	} as any);

	return {
		exec, setStatus, style, notify,
		command: (value: string) => commands.get("1password-attention")!(value, ctx),
		start: (id: string, toolName = "bash") => handlers.get("tool_execution_start")!({ toolName, toolCallId: id }, ctx),
		end: (id: string) => handlers.get("tool_execution_end")!({ toolCallId: id }, ctx),
		shutdown: () => handlers.get("session_shutdown")!({}, ctx),
		poll: async (processes = "") => {
			stdout = processes;
			t.mock.timers.tick(1000);
			await new Promise<void>((done) => setImmediate(done));
		},
	};
}

const shell_pid = process.pid + 1;
const op_pid = process.pid + 2;
const shell = `  ${shell_pid} ${process.pid} /bin/bash`;
const unrelated = `  ${op_pid} 1 /opt/homebrew/bin/op`;
const opChild = (pid = op_pid) => `${shell}\n  ${pid} ${shell_pid} /opt/homebrew/bin/op`;

test("only an attached session with a running Bash call polls, independent of project", async (t) => {
	const state = setup(t);
	state.start("before-attachment");
	await state.poll();
	state.end("before-attachment");
	state.command("toggle");
	assert.equal(state.exec.mock.callCount(), 0);
	assert.equal(state.setStatus.mock.callCount(), 0);
	assert.equal(state.notify.mock.calls[0].arguments[1], "warning");

	state.command("on");
	state.start("read", "read");
	await state.poll();
	assert.equal(state.exec.mock.callCount(), 0);
	assert.deepEqual(state.style.mock.calls[0].arguments, [" 🔑 ", { fg: "text", bg: "selectedBg", bold: true }]);
	assert.deepEqual(state.setStatus.mock.calls[0].arguments, ["1password-attention", "styled: 🔑 "]);

	state.start("first");
	state.start("second");
	await state.poll();
	state.end("first");
	await state.poll();
	assert.deepEqual(state.exec.mock.calls.map(({ arguments: [command, args] }) => [command, args]), [
		["/bin/ps", ["-axww", "-o", "pid=,ppid=,comm="]],
		["/bin/ps", ["-axww", "-o", "pid=,ppid=,comm="]],
	]);
	state.end("second");
	await state.poll();
	assert.equal(state.exec.mock.callCount(), 2);
	assert.equal(state.setStatus.mock.callCount(), 1);
	state.shutdown();
	assert.deepEqual(state.setStatus.mock.calls[1].arguments, ["1password-attention", undefined]);
	state.start("after-shutdown");
	await state.poll();
	assert.equal(state.exec.mock.callCount(), 2);
});

test("only a persistent descendant op process requests a single chime without changing the badge", async (t) => {
	const state = setup(t);
	state.command("on");
	state.start("bash");
	await state.poll(unrelated);
	await state.poll(unrelated);
	await state.poll(opChild());
	await state.poll(opChild(op_pid + 1));
	assert.equal(state.exec.mock.calls.some(({ arguments: args }) => args[1][0] === "--pi-sound"), false);

	await state.poll(opChild(op_pid + 1));
	await state.poll(opChild(op_pid + 1));
	const chimes = state.exec.mock.calls.filter(({ arguments: args }) => args[1][0] === "--pi-sound");
	assert.equal(chimes.length, 1);
	await state.poll(shell);
	assert.equal(state.setStatus.mock.callCount(), 1);
	state.command("off");
	assert.deepEqual(state.setStatus.mock.calls[1].arguments, ["1password-attention", undefined]);
	const calls = state.exec.mock.callCount();
	await state.poll(opChild());
	assert.equal(state.exec.mock.callCount(), calls);
});
