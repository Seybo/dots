import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { registerRepoPermissions } from "./extension.ts";

type Handler = (event: Record<string, unknown>, context: ReturnType<typeof createContext>) => Promise<unknown>;

type ExecResult = { code: number; stdout: string; stderr: string };

function createHarness(
	results: ExecResult[],
	skillCommands: Record<string, unknown>[] = [],
	parseFrontmatter: (content: string) => Record<string, unknown> = () => ({}),
	taskRepositoryResolver: Parameters<typeof registerRepoPermissions>[3] = async () => ({}),
	exec?: (command: string, args: string[], options?: { cwd?: string }) => Promise<ExecResult>,
) {
	const handlers = new Map<string, Handler>();
	const commands = new Map<string, { handler: Handler }>();
	const permissionRequests: Record<string, unknown>[] = [];
	const pi = {
		exec: exec ?? (async () => results.shift() ?? { code: 1, stdout: "", stderr: "" }),
		on: (name: string, handler: Handler) => handlers.set(name, handler),
		registerCommand: (name: string, command: { handler: Handler }) => commands.set(name, command),
		getCommands: () => skillCommands,
	};
	registerRepoPermissions(
		pi as never,
		parseFrontmatter,
		(entry) => permissionRequests.push(entry),
		taskRepositoryResolver,
	);
	return { handlers, commands, permissionRequests };
}

function createContext(cwd: string, hasUI = true) {
	const statuses: Array<string | undefined> = [];
	const notifications: string[] = [];
	const selections: string[][] = [];
	const selectionTitles: string[] = [];
	const answers: Array<string | undefined> = [];
	let isAborted = false;

	return {
		cwd,
		hasUI,
		statuses,
		notifications,
		selections,
		selectionTitles,
		answers,
		get isAborted() {
			return isAborted;
		},
		abort: () => {
			isAborted = true;
		},
		ui: {
			theme: { fg: (_color: string, text: string) => text },
			setStatus: (_id: string, value: string | undefined) => statuses.push(value),
			setWidget: (_id: string, _value: string[] | undefined) => {},
			notify: (message: string) => notifications.push(message),
			select: async (title: string, choices: string[]) => {
				selectionTitles.push(title);
				selections.push(choices);
				return answers.shift();
			},
		},
	};
}

const gitResult = (code: number, stdout = ""): ExecResult => ({ code, stdout, stderr: "" });

test("Git approval shows decision required only while the dialog is open", async () => {
	const root = process.cwd();
	const harness = createHarness([gitResult(0, `${root}\n`), gitResult(0)]);
	const context = createContext(root);
	const widgets = new Map<string, string[]>();
	context.ui.setWidget = (id, value) => {
		if (value) widgets.set(id, value);
		else widgets.delete(id);
	};
	let answer: string | undefined;
	context.ui.select = async (_title, choices) => {
		assert.deepEqual([...widgets.values()], [["[MM_NTF] Decision required"]]);
		assert.deepEqual(choices, ["Allow once", "Allow everything for this session", "Reject"]);
		return answer;
	};

	await harness.handlers.get("session_start")!({}, context);
	const event = { toolName: "bash", toolCallId: "git-approval", input: { command: "git push origin main" } };
	answer = "Allow once";
	assert.equal(await harness.handlers.get("tool_call")!(event, context), undefined);
	assert.equal(widgets.size, 0);

	answer = undefined;
	assert.deepEqual(await harness.handlers.get("tool_call")!(event, context), {
		block: true,
		reason: "Rejected by user",
	});
	assert.equal(widgets.size, 0);
});

test("outside Git starts in Ask mode, omits Repository, and resets session choices", async () => {
	const harness = createHarness([gitResult(1), gitResult(1)]);
	const context = createContext("/tmp");

	await harness.handlers.get("session_start")!({}, context);
	assert.equal(context.statuses.at(-1), "permissions: ask");

	context.answers.push("Unrestricted");
	await harness.commands.get("permissions")!.handler({}, context);
	assert.deepEqual(context.selections.at(-1), ["Ask", "Unrestricted"]);
	assert.equal(context.statuses.at(-1), "permissions: unrestricted");

	await harness.handlers.get("session_start")!({}, context);
	assert.equal(context.statuses.at(-1), "permissions: ask");
});

test("snapshot failure stays in Ask mode and reports the failure", async () => {
	const root = process.cwd();
	const harness = createHarness([gitResult(0, `${root}\n`), gitResult(1)]);
	const context = createContext(root);

	await harness.handlers.get("session_start")!({}, context);
	assert.equal(context.statuses.at(-1), "permissions: ask");
	assert.match(context.notifications.at(-1) ?? "", /snapshot failed/i);
	await harness.commands.get("permissions")!.handler({}, context);
	assert.deepEqual(context.selections.at(-1), ["Repository", "Ask", "Unrestricted"]);
});

test("Repository selection refreshes startup ignored paths", async () => {
	const root = process.cwd();
	const harness = createHarness([
		gitResult(0, `${root}\n`),
		gitResult(0, ".env\0"),
		gitResult(0, `${root}\n`),
		gitResult(0, "later.log\0"),
	]);
	const context = createContext(root, false);

	await harness.handlers.get("session_start")!({}, context);
	assert.equal(context.statuses.at(-1), "permissions: repo");
	const first = await harness.handlers.get("tool_call")!(
		{ toolName: "edit", input: { path: ".env" } },
		context,
	);
	assert.deepEqual(first, {
		block: true,
		reason:
			"Blocked because approval is unavailable: The target of .env was untracked and Git-ignored when Repository mode started.",
	});

	context.answers.push("Repository");
	await harness.commands.get("permissions")!.handler({}, context);
	assert.deepEqual(context.selections.at(-1), ["Repository", "Unattended", "Ask", "Unrestricted"]);
	const refreshed = await harness.handlers.get("tool_call")!(
		{ toolName: "edit", input: { path: "later.log" } },
		context,
	);
	assert.equal((refreshed as { block?: boolean }).block, true);
});

test("Unattended mode blocks approval-required work without prompting", async () => {
	const root = process.cwd();
	const harness = createHarness([
		gitResult(0, `${root}\n`),
		gitResult(0),
		gitResult(0, `${root}\n`),
		gitResult(0),
	]);
	const context = createContext(root);

	await harness.handlers.get("session_start")!({}, context);
	context.answers.push("Unattended");
	await harness.commands.get("permissions")!.handler({}, context);
	assert.equal(context.statuses.at(-1), "permissions: unattended");

	const selectionCount = context.selections.length;
	assert.deepEqual(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: "git push origin main" } },
			context,
		),
		{
			block: true,
			reason:
				"Blocked in Unattended mode: This Git operation requires approval. Continue with permitted work and report this blocked operation.",
		},
	);
	assert.equal(context.selections.length, selectionCount);
	assert.equal(harness.permissionRequests[0]?.status, "blocked-unattended");
	assert.deepEqual(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: "docker compose up" } },
			context,
		),
		{
			block: true,
			reason:
				"Blocked in Unattended mode: docker requires approval. Continue with permitted work and report this blocked operation.",
		},
	);
	assert.equal(
		(await harness.handlers.get("tool_call")!(
			{ toolName: "write", input: { path: "/tmp/agent-owned.tmp" } },
			context,
		) as { block?: boolean }).block,
		true,
	);
	assert.deepEqual(harness.permissionRequests.map((entry) => entry.status), [
		"blocked-unattended",
		"blocked-unattended",
		"blocked-policy",
	]);
	assert.equal(
		(
			(await harness.handlers.get("tool_call")!(
				{ toolName: "write", input: { path: join(homedir(), "other-repo", "file.txt") } },
				context,
			)) as { block?: boolean }
		).block,
		true,
	);
	assert.equal(harness.permissionRequests.at(-1)?.status, "blocked-unattended");
	assert.equal(
		await harness.handlers.get("tool_call")!({ toolName: "read", input: { path: "README.md" } }, context),
		undefined,
	);

	await harness.handlers.get("session_start")!({}, context);
	assert.equal(context.statuses.at(-1), "permissions: repo");
});

test("Repository mode redirects direct OS-temp mutations without prompting", async () => {
	const root = process.cwd();
	const harness = createHarness([gitResult(0, `${root}\n`), gitResult(0)]);
	const context = createContext(root);

	await harness.handlers.get("session_start")!({}, context);
	const selectionCount = context.selections.length;
	assert.deepEqual(
		await harness.handlers.get("tool_call")!(
			{ toolName: "write", input: { path: "/tmp/agent-owned.tmp" } },
			context,
		),
		{
			block: true,
			reason: `Direct write targets in OS temporary directories are blocked. Use ${root}/agents_tmp for agent-owned temporary files. Never commit agents_tmp.`,
		},
	);
	assert.equal(context.selections.length, selectionCount);
	assert.deepEqual(harness.permissionRequests.map((entry) => entry.status), ["blocked-policy"]);
	assert.match(String(harness.permissionRequests[0]?.reason), /OS temporary directories/);
});

test("standard scalar allowed-tools rules are loaded from trusted local skills", async () => {
	const directory = mkdtempSync(join(tmpdir(), "repo-permission-skill-"));
	const skillPath = join(directory, "SKILL.md");
	writeFileSync(skillPath, "---\nallowed-tools: read grep\n---\n");

	try {
		const harness = createHarness(
			[gitResult(1)],
			[
				{
					source: "skill",
					sourceInfo: { origin: "top-level", scope: "user", path: skillPath },
				},
			],
			() => ({ "allowed-tools": "read grep" }),
		);
		const context = createContext("/tmp", false);
		await harness.handlers.get("session_start")!({}, context);
		assert.equal(
			await harness.handlers.get("tool_call")!({ toolName: "read", input: { path: "/tmp/file" } }, context),
			undefined,
		);
		assert.equal(
			await harness.handlers.get("tool_call")!({ toolName: "grep", input: { path: "/tmp" } }, context),
			undefined,
		);
	} finally {
		rmSync(directory, { recursive: true, force: true });
	}
});

test("approval-required operations are logged with prompt context", async () => {
	const root = process.cwd();
	const harness = createHarness([gitResult(0, `${root}\n`), gitResult(0)]);
	const context = createContext(root);
	await harness.handlers.get("session_start")!({}, context);

	context.answers.push("Reject");
	await harness.handlers.get("tool_call")!(
		{ toolName: "bash", input: { command: "git push origin main" } },
		context,
	);

	assert.deepEqual(harness.permissionRequests, [
		{
			timestamp: harness.permissionRequests[0]?.timestamp,
			mode: "repository",
			status: "prompted",
			cwd: root,
			tool: "bash",
			detail: "git push origin main",
			reason: "This Git operation requires approval.",
		},
	]);
	assert.match(String(harness.permissionRequests[0]?.timestamp), /^\d{4}-\d{2}-\d{2}T/);
});

test("approval prompts truncate large Bash and custom-tool details", async () => {
	const harness = createHarness([gitResult(1)]);
	const context = createContext("/tmp");
	await harness.handlers.get("session_start")!({}, context);

	for (const event of [
		{ toolName: "bash", input: { command: `unknown ${"x".repeat(20_000)}` } },
		{ toolName: "custom", input: { payload: "x".repeat(20_000) } },
	]) {
		context.answers.push("Reject");
		await harness.handlers.get("tool_call")!(event, context);
		const title = context.selectionTitles.at(-1) ?? "";
		assert.ok(title.length < 1_500, `${event.toolName} title was ${title.length} characters`);
		assert.match(title, /truncated/i);
	}
	assert.equal(harness.permissionRequests.length, 2);
	for (const entry of harness.permissionRequests) {
		assert.ok(String(entry.detail).length < 1_500);
		assert.match(String(entry.detail), /truncated/i);
	}
});

test("SSH destination approval is scoped to the current session", async () => {
	const destination = "dev@192.0.2.10";
	const sshChoice = `Allow SSH access to ${destination} for this session`;
	const harness = createHarness([gitResult(1), gitResult(1)]);
	const context = createContext("/tmp");
	await harness.handlers.get("session_start")!({}, context);

	context.answers.push(sshChoice);
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{
				toolName: "bash",
				input: { command: `scp /tmp/local ${destination}:/home/dev/remote && ssh ${destination} true` },
			},
			context,
		),
		undefined,
	);
	assert.deepEqual(context.selections.at(-1), [
		"Allow once",
		sshChoice,
		"Allow everything for this session",
		"Reject",
	]);
	assert.match(context.notifications.at(-1) ?? "", new RegExp(destination.replaceAll(".", "\\.")));

	const selectionCount = context.selections.length;
	for (const command of [
		`ssh ${destination} 'anything > /tmp/remote'`,
		`scp /tmp/local ${destination}:/home/dev/remote && ssh ${destination} true`,
		`scp "$STOW_DIR/local" ${destination}:/home/dev/remote && ssh ${destination} true`,
		`scp -q -o BatchMode=yes -o ConnectTimeout=5 /tmp/local ${destination}:/home/dev/remote`,
	]) {
		assert.equal(
			await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command } }, context),
			undefined,
		);
	}
	assert.equal(context.selections.length, selectionCount);

	for (const command of ["ssh other@192.0.2.10 true", "rm local-file"]) {
		context.answers.push("Allow once");
		await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command } }, context);
	}
	assert.equal(context.selections.length, selectionCount + 2);

	await harness.handlers.get("session_start")!({}, context);
	context.answers.push("Reject");
	const reset = await harness.handlers.get("tool_call")!(
		{ toolName: "bash", input: { command: `ssh ${destination} true` } },
		context,
	);
	assert.deepEqual(reset, { block: true, reason: "Rejected by user" });
});

test("SSH scratch logs offer a destination grant and remain allowed in Unattended mode", async () => {
	const root = process.cwd();
	const harness = createHarness([gitResult(0, `${root}\n`), gitResult(0)]);
	const context = createContext(root);
	const command = `ssh -o BatchMode=yes -o ConnectTimeout=5 oma 'git status' > ${root}/agents_tmp/update.log 2>&1`;
	await harness.handlers.get("session_start")!({}, context);
	context.answers.push("Allow SSH access to oma for this session");
	assert.equal(await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command } }, context), undefined);
	assert.ok(context.selections.at(-1)?.includes("Allow SSH access to oma for this session"));
	context.answers.push("Unattended");
	await harness.commands.get("permissions")!.handler({}, context);
	const selectionCount = context.selections.length;
	assert.equal(await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command } }, context), undefined);
	assert.equal(context.selections.length, selectionCount);
});

test("HTTP origin approval is scoped to the current session", async () => {
	const root = process.cwd();
	const origin = "http://localhost:1337";
	const httpChoice = `Allow HTTP access to ${origin} for this session`;
	const harness = createHarness([
		gitResult(0, `${root}\n`),
		gitResult(0),
		gitResult(0, `${root}\n`),
		gitResult(0),
	]);
	const context = createContext(root);
	await harness.handlers.get("session_start")!({}, context);

	context.answers.push(httpChoice);
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: `curl -X POST ${origin}/api/items -d '{}'` } },
			context,
		),
		undefined,
	);
	assert.deepEqual(context.selections.at(-1), [
		"Allow once",
		httpChoice,
		"Allow everything for this session",
		"Reject",
	]);

	const selectionCount = context.selections.length;
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: `cd ${root} && curl -X PUT ${origin}/api/items/1 -d '{}' | head -c 100` } },
			context,
		),
		undefined,
	);
	assert.equal(context.selections.length, selectionCount);

	context.answers.push("Allow once");
	await harness.handlers.get("tool_call")!(
		{ toolName: "bash", input: { command: `curl -X POST ${origin}/api/items && kill 123` } },
		context,
	);
	assert.deepEqual(context.selections.at(-1), ["Allow once", "Allow everything for this session", "Reject"]);

	await harness.handlers.get("session_start")!({}, context);
	context.answers.push("Reject");
	await harness.handlers.get("tool_call")!(
		{ toolName: "bash", input: { command: `curl -X POST ${origin}/api/items` } },
		context,
	);
	assert.ok(context.selections.at(-1)?.includes(httpChoice));
});

test("a registered task repository is automatically allowed and resets with the session", async () => {
	const base = mkdtempSync(join(tmpdir(), "repo-permission-task-repository-"));
	const root = join(base, "1st");
	const taskRoot = join(base, "_tasks");
	mkdirSync(root);
	mkdirSync(taskRoot);
	execFileSync("git", ["init", "-q", root]);
	execFileSync("git", ["init", "-q", taskRoot]);
	writeFileSync(join(taskRoot, "obsolete.md"), "old\n");
	let resolutionCount = 0;
	const taskRepositoryResolver: Parameters<typeof registerRepoPermissions>[3] = async () => {
		resolutionCount++;
		return resolutionCount === 1
			? {
					repository: {
						root: realpathSync(taskRoot),
						startupIgnoredPaths: new Set([join(realpathSync(taskRoot), "private.md")]),
					},
				}
			: {};
	};
	const harness = createHarness(
		[
			gitResult(0, `${realpathSync(root)}\n`),
			gitResult(0),
			gitResult(0, `${realpathSync(root)}\n`),
			gitResult(0),
		],
		[],
		undefined,
		taskRepositoryResolver,
	);
	const context = createContext(root, false);

	try {
		await harness.handlers.get("session_start")!({}, context);
		assert.equal(
			await harness.handlers.get("tool_call")!(
				{ toolName: "write", input: { path: join(taskRoot, "task.md") } },
				context,
			),
			undefined,
		);
		assert.equal(
			await harness.handlers.get("tool_call")!(
				{ toolName: "bash", input: { command: `rm ${join(taskRoot, "obsolete.md")}` } },
				context,
			),
			undefined,
		);
		const ignored = await harness.handlers.get("tool_call")!(
			{ toolName: "edit", input: { path: join(taskRoot, "private.md") } },
			context,
		);
		assert.match(String((ignored as { reason?: string }).reason), /Git-ignored/i);

		await harness.handlers.get("session_start")!({}, context);
		const blocked = await harness.handlers.get("tool_call")!(
			{ toolName: "write", input: { path: join(taskRoot, "task.md") } },
			context,
		);
		assert.equal((blocked as { block?: boolean }).block, true);
	} finally {
		rmSync(base, { recursive: true, force: true });
	}
});

for (const isApprovedCall of [false, true]) {
test(`successfully created worktrees gain disposable access after ${isApprovedCall ? "approval" : "automatic allowance"}`, async () => {
	const base = mkdtempSync(join(tmpdir(), "permission-worktree-"));
	const source = join(base, "source");
	const target = join(base, "temporary");
	mkdirSync(source);
	try {
		execFileSync("git", ["init", "-q", source]);
		execFileSync("git", ["-C", source, "-c", "user.name=Test", "-c", "user.email=test@example.test", "commit", "--allow-empty", "-qm", "Initial"]);
		const harness = createHarness([], [], undefined, undefined, async (command, args, options) => {
			const child = spawnSync(command, args, { cwd: options?.cwd, encoding: "utf8" });
			return { code: child.status ?? 1, stdout: child.stdout ?? "", stderr: child.stderr ?? "" };
		});
		const context = createContext(source, isApprovedCall);
		await harness.handlers.get("session_start")!({}, context);
		const command = `git worktree add -b temporary ${target} HEAD${isApprovedCall ? ` && git -C ${target} merge HEAD` : ""}`;
		if (isApprovedCall) context.answers.push("Allow once");
		assert.equal(await harness.handlers.get("tool_call")!({ toolCallId: "create", toolName: "bash", input: { command } }, context), undefined);
		execFileSync("git", ["-C", source, "worktree", "add", "-b", "temporary", target, "HEAD"]);
		writeFileSync(join(target, ".gitignore"), ".env\n");
		writeFileSync(join(target, ".env"), "disposable\n");
		await harness.handlers.get("tool_result")!({ toolCallId: "create", toolName: "bash", isError: false }, context);
		assert.equal(await harness.handlers.get("tool_call")!({ toolName: "edit", input: { path: join(target, ".env") } }, context), undefined);
		assert.equal(await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command: `git -C ${target} merge --no-edit HEAD` } }, context), undefined);
		assert.equal(await harness.handlers.get("tool_call")!({ toolName: "bash", input: { command: `git -C ${target} rebase --onto HEAD HEAD` } }, context), undefined);
		assert.equal((await harness.handlers.get("tool_call")!({ toolName: "write", input: { path: join(target, ".git") } }, context) as { block: boolean }).block, true);

		await harness.handlers.get("session_start")!({}, context);
		assert.equal((await harness.handlers.get("tool_call")!({ toolName: "edit", input: { path: join(target, ".env") } }, context) as { block: boolean }).block, true);
		await harness.handlers.get("tool_call")!({ toolCallId: "existing", toolName: "bash", input: { command } }, context);
		await harness.handlers.get("tool_result")!({ toolCallId: "existing", toolName: "bash", isError: true }, context);
		assert.equal((await harness.handlers.get("tool_call")!({ toolName: "edit", input: { path: join(target, ".env") } }, context) as { block: boolean }).block, true);
	} finally {
		rmSync(base, { recursive: true, force: true });
	}
});

}

test("an additional repository can be allowed for the current session", async () => {
	const root = process.cwd();
	const additionalRoot = realpathSync(join(root, "refs", "dev-env"));
	const repositoryChoice = `Allow changes in ${additionalRoot} for this session`;
	const harness = createHarness([
		gitResult(0, `${root}\n`),
		gitResult(0),
		gitResult(0, `${additionalRoot}\n`),
		gitResult(0),
		gitResult(0, `${root}\n`),
		gitResult(0),
		gitResult(0, `${additionalRoot}\n`),
		gitResult(0),
	]);
	const context = createContext(root);
	await harness.handlers.get("session_start")!({}, context);

	context.answers.push("Allow once");
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: `rm ${join(additionalRoot, "old-reference.md")}` } },
			context,
		),
		undefined,
	);
	assert.deepEqual(context.selections.at(-1), ["Allow once", "Allow everything for this session", "Reject"]);

	context.answers.push(repositoryChoice);
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "edit", input: { path: join(additionalRoot, "agent-permissions.md") } },
			context,
		),
		undefined,
	);
	assert.deepEqual(context.selections.at(-1), [
		"Allow once",
		repositoryChoice,
		"Allow everything for this session",
		"Reject",
	]);

	const selectionCount = context.selections.length;
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "write", input: { path: join(additionalRoot, "new-reference.md") } },
			context,
		),
		undefined,
	);
	assert.equal(context.selections.length, selectionCount);

	await harness.handlers.get("session_start")!({}, context);
	context.answers.push("Reject");
	assert.deepEqual(
		await harness.handlers.get("tool_call")!(
			{ toolName: "edit", input: { path: join(additionalRoot, "agent-permissions.md") } },
			context,
		),
		{ block: true, reason: "Rejected by user" },
	);
	assert.ok(context.selections.at(-1)?.includes(repositoryChoice));
});

test("noninteractive approval is blocked while interactive unrestricted approval is session-only", async () => {
	const harness = createHarness([gitResult(1), gitResult(1)]);
	const noninteractive = createContext("/tmp", false);
	await harness.handlers.get("session_start")!({}, noninteractive);
	const blocked = await harness.handlers.get("tool_call")!(
		{ toolName: "bash", input: { command: "rm file" } },
		noninteractive,
	);
	assert.equal((blocked as { block?: boolean }).block, true);

	const interactive = createContext("/tmp");
	await harness.handlers.get("session_start")!({}, interactive);
	interactive.answers.push("Allow everything for this session");
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: "rm file" } },
			interactive,
		),
		undefined,
	);
	assert.equal(interactive.statuses.at(-1), "permissions: unrestricted");
	assert.equal(
		await harness.handlers.get("tool_call")!(
			{ toolName: "bash", input: { command: "rm another" } },
			interactive,
		),
		undefined,
	);
});
