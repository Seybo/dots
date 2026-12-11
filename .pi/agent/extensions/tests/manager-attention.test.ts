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
	const exec = t.mock.fn(async (_command: string, _args: string[]) => ({ code }));
	const notify = t.mock.fn();
	extension({
		on() {},
		registerShortcut() {},
		registerCommand: (name: string, { handler }: { handler: (args: string, ctx: any) => Promise<void> }) => commands.set(name, handler),
		exec,
	} as any);
	return { run: (args: string) => commands.get("attention-sound")!(args, { ui: { notify } }), exec, notify };
}

test("on and off change the server option and confirm success", async (t) => {
	const { run, exec, notify } = setup(t);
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
	const { run, notify } = setup(t, { code: 1 });
	await run("on");
	assert.equal(notify.mock.calls[0].arguments[1], "error");
});
