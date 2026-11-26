import assert from "node:assert/strict";
import { appendFileSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test, { type TestContext } from "node:test";
import extension from "./index.ts";

function setup(t: TestContext, mode = "tui") {
	const timer = t.mock.method(globalThis, "setInterval", (_callback: () => Promise<void>, _delay: number) => ({ unref() {} }));
	const clearTimer = t.mock.method(globalThis, "clearInterval", () => {});
	const dir = mkdtempSync(join(tmpdir(), "pi-session-reopen-"));
	t.after(() => rmSync(dir, { recursive: true, force: true }));
	const file = join(dir, "active.jsonl");
	const entries: { id: string }[] = [];
	const handlers = new Map<string, (event: unknown, ctx: any) => unknown>();
	const statuses = new Map([["session-name", "example"]]);
	const ctx = {
		mode,
		sessionManager: {
			getSessionFile: () => file,
			getEntries: () => entries.slice(),
		},
		ui: {
			theme: { bold: (text: string) => text, fg: (color: string, text: string) => `${color}:${text}` },
			setStatus(key: string, value: string | undefined) {
				assert.equal(key, "session-reopen");
				if (value === undefined) statuses.delete(key);
				else statuses.set(key, value);
			},
		},
	};
	extension({ on: (event: string, handler: any) => handlers.set(event, handler) } as any);
	return {
		file, entries, statuses, timer, clearTimer,
		emit: (event: string) => handlers.get(event)!({}, ctx),
		poll: () => timer.mock.calls.at(-1)!.arguments[0](),
		append(id: string, isLocal = false, role = "user", path = file) {
			if (isLocal) entries.push({ id });
			appendFileSync(path, `${JSON.stringify({ type: "message", id, message: { role } })}\n`);
		},
		otherFile: join(dir, "other.jsonl"),
	};
}

const badge = (statuses: Map<string, string>) => statuses.get("session-reopen");
const expectedBadge = "error:-! REOPEN !-";

test("idle checks distinguish external messages from local writes and other logs", async (t) => {
	const s = setup(t);
	await s.emit("session_start"); // Pi has not written its first message yet.
	s.append("local", true);
	s.append("elsewhere", false, "user", s.otherFile);
	await s.poll();
	assert.equal(badge(s.statuses), undefined);

	s.append("web");
	s.append("local-later", true, "assistant");
	await s.poll();
	assert.equal(badge(s.statuses), expectedBadge);
	assert.equal(s.statuses.get("session-name"), "example");

	s.append("another-local", true);
	await s.poll();
	assert.equal(badge(s.statuses), expectedBadge);
	await s.emit("session_shutdown");
	assert.equal(s.clearTimer.mock.calls.length, 1);
	assert.equal(badge(s.statuses), undefined);
});

test("reload detects a stale transcript; reopen with loaded messages clears the badge", async (t) => {
	const s = setup(t);
	s.append("web", false, "assistant");
	await s.emit("session_start");
	assert.equal(badge(s.statuses), expectedBadge);
	await s.emit("session_shutdown");
	await s.emit("session_start");
	assert.equal(badge(s.statuses), expectedBadge);
	await s.emit("session_shutdown");
	s.entries.push({ id: "web" });
	await s.emit("session_start");
	assert.equal(badge(s.statuses), undefined);
});

test("partial records don't raise the badge before a message is saved", async (t) => {
	const s = setup(t);
	writeFileSync(s.file, '{"type":"message","id":"web","message":');
	await s.emit("session_start");
	assert.equal(badge(s.statuses), undefined);
	appendFileSync(s.file, '{"role":"user"}}\n');
	await s.poll();
	assert.equal(badge(s.statuses), expectedBadge);
});

test("non-TUI sessions do not start a timer or set a badge", async (t) => {
	const s = setup(t, "rpc");
	s.append("web");
	await s.emit("session_start");
	assert.equal(s.timer.mock.calls.length, 0);
	assert.equal(badge(s.statuses), undefined);
});
