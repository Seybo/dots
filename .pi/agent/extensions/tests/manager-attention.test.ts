import assert from "node:assert/strict";
import test, { type TestContext } from "node:test";
import extension from "../manager-attention.ts";

function setup(t: TestContext, { platform = "darwin", tmux = "/tmp/tmux/example,1,0", code = 0 } = {}) {
	const originalPlatform = Object.getOwnPropertyDescriptor(process, "platform")!;
	Object.defineProperty(process, "platform", { value: platform });
	const originalTmux = process.env.TMUX;
	if (tmux) process.env.TMUX = tmux;
	else delete process.env.TMUX;
	t.after(() => {
		Object.defineProperty(process, "platform", originalPlatform);
		if (originalTmux === undefined) delete process.env.TMUX;
		else process.env.TMUX = originalTmux;
	});

	const commands = new Map<string, (args: string, ctx: any) => Promise<void>>();
	const handlers = new Map<string, (event: unknown, ctx: any) => Promise<void>>();
	let stdout = "";
	const exec = t.mock.fn(async (_command: string, _args: string[]) => ({ code, stdout }));
	const notify = t.mock.fn();
	const setStatus = t.mock.fn();
	const style = t.mock.fn((text: string, _options: unknown) => `styled:${text}`);
	const ctx = { mode: "tui", ui: { notify, setStatus, setWidget() {}, theme: { style } } };
	extension({
		on: (name: string, handler: (event: unknown, ctx: any) => Promise<void>) => handlers.set(name, handler),
		registerShortcut() {},
		registerCommand: (name: string, { handler }: { handler: (args: string, ctx: any) => Promise<void> }) => commands.set(name, handler),
		exec,
	} as any);
	return {
		run: (args: string) => commands.get("attention-sound")!(args, ctx),
		emit: (name: string, event: unknown) => handlers.get(name)!(event, ctx),
		serverState: (value: string) => { stdout = value; },
		exec, notify, setStatus, style,
	};
}

test("on and off change the server option and show or clear the footer badge", async (t) => {
	const { run, exec, notify, setStatus, style } = setup(t);
	await run("on");
	await run("off");
	assert.deepEqual(exec.mock.calls.map(({ arguments: [cmd, args] }) => [cmd, args]), [
		["tmux", ["set-option", "-gq", "@pi-attention-sound", "on"]],
		["tmux", ["set-option", "-gq", "@pi-attention-sound", "off"]],
	]);
	assert.deepEqual(notify.mock.calls.map(({ arguments: args }) => args), [
		["Pi attention sound: on", "info"],
		["Pi attention sound: off", "info"],
	]);
	assert.deepEqual(style.mock.calls[0].arguments, [" 🔊 ", { fg: "text", bg: "selectedBg", bold: true }]);
	assert.deepEqual(setStatus.mock.calls.map(({ arguments: args }) => args), [
		["attention-sound", "styled: 🔊 "],
		["attention-sound", undefined],
	]);
});

test("the sound badge reads the shared setting on session start and before a prompt runs", async (t) => {
	const { emit, exec, serverState, setStatus } = setup(t);
	serverState("on\n");
	await emit("session_start", {});
	assert.deepEqual(exec.mock.calls.at(-1)?.arguments.slice(0, 2), ["tmux", ["show-option", "-gqv", "@pi-attention-sound"]]);
	assert.deepEqual(setStatus.mock.calls.at(-1)?.arguments, ["attention-sound", "styled: 🔊 "]);

	serverState("off\n");
	await emit("before_agent_start", { prompt: "hello" });
	assert.deepEqual(setStatus.mock.calls.at(-1)?.arguments, ["attention-sound", undefined]);
});

test("invalid arguments do not change the option", async (t) => {
	const { run, exec, notify } = setup(t);
	await run("toggle");
	assert.equal(exec.mock.callCount(), 0);
	assert.equal(notify.mock.calls[0].arguments[1], "warning");
});

for (const options of [{ tmux: "" }, { platform: "linux" }]) {
	test(`sound is unavailable with ${JSON.stringify(options)}`, async (t) => {
		const { run, exec, notify } = setup(t, options);
		await run("on");
		assert.equal(exec.mock.callCount(), 0);
		assert.equal(notify.mock.calls[0].arguments[1], "warning");
	});
}

test("a failed tmux command does not report success", async (t) => {
	const { run, notify, setStatus } = setup(t, { code: 1 });
	await run("on");
	assert.equal(notify.mock.calls[0].arguments[1], "error");
	assert.equal(setStatus.mock.callCount(), 0);
});
