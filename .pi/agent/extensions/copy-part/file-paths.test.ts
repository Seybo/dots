import assert from "node:assert/strict";
import test from "node:test";

import { extractFilePaths } from "./file-paths.ts";

test("extracts supported file path forms in response order", () => {
	const markdown = [
		"Open [the config](./config/settings.json).",
		"Inspect /Users/inseybo/project/app/main.ts:42:7 next.",
		"Compare ../docs/guide.md with src/components/button.ts:18.",
		"Read /README.md at the filesystem root.",
		"Follow ~/.ai/skills-shared/workit/SKILL.md.",
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), [
		"./config/settings.json",
		"/Users/inseybo/project/app/main.ts:42:7",
		"../docs/guide.md",
		"src/components/button.ts:18",
		"/README.md",
		"~/.ai/skills-shared/workit/SKILL.md",
	]);
});

test("strips Markdown and inline-code wrappers plus sentence punctuation", () => {
	const markdown = [
		"Update `.pi/agent/extensions/copy-part/index.ts`.",
		"See [the helper](lib/copy/file-paths.ts:9).",
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), [
		".pi/agent/extensions/copy-part/index.ts",
		"lib/copy/file-paths.ts:9",
	]);
});

test("converts Markdown file URLs into local paths in response order", () => {
	const directory = "/tmp/monthly-reports";
	const markdown = `[PDF report](file://${directory}/report.pdf) · [Markdown report](file://${directory}/report.md)`;

	assert.deepEqual(extractFilePaths(markdown), [`${directory}/report.pdf`, `${directory}/report.md`]);
});

test("decodes local file URLs without requiring files to exist", () => {
	assert.deepEqual(
		extractFilePaths("Use `file:///tmp/Monthly%20Report.pdf` or file://localhost/tmp/report.md."),
		["/tmp/Monthly Report.pdf", "/tmp/report.md"],
	);
});

test("ignores malformed, remote, and fenced file URLs", () => {
	const markdown = [
		"[Remote](file://remote-host/tmp/report.pdf)",
		"[Malformed](file:///tmp/report%ZZ.pdf)",
		"```text",
		"file:///tmp/hidden.pdf",
		"```",
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), []);
});

test("preserves HTML section destinations and duplicates from Markdown tables", () => {
	const page = "/project/agents_tmp/preview/index.html";
	const destinations = [page, `${page}#quoted-stay`, `${page}#quoted-stay`, `${page}#rejected-dates`, `${page}#direct-popup`];
	const markdown = [
		`See [before/after](${page}).`,
		"| Example | Description |",
		"|---|---|",
		...destinations.slice(1).map((destination) => `| [Example](${destination}) | Details |`),
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), destinations);
});

test("preserves fragments on relative paths and converted file URLs", () => {
	assert.deepEqual(
		extractFilePaths("[Relative](./preview/index.html#desktop) and [Local](file:///tmp/Preview%20Report.html#mobile)"),
		["./preview/index.html#desktop", "/tmp/Preview Report.html#mobile"],
	);
	assert.deepEqual(extractFilePaths("[Anchor](#desktop) and [Command](/reload#desktop)"), []);
});

test("preserves repeated path occurrences", () => {
	const markdown = "src/app/main.ts then [the same file](src/app/main.ts)";

	assert.deepEqual(extractFilePaths(markdown), ["src/app/main.ts", "src/app/main.ts"]);
});

test("ignores paths inside backtick and tilde fenced code blocks", () => {
	const markdown = [
		"src/before.ts",
		"```sh",
		"node scripts/ignored.ts",
		"```",
		"~~~text",
		"lib/also-ignored.rb",
		"~~~",
		"src/after.ts",
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), ["src/before.ts", "src/after.ts"]);
});

test("ignores web URLs, slash commands, standalone filenames, and slash-like prose", () => {
	const markdown = [
		"Visit https://example.com/docs/guide.md.",
		"Run /cp after /reload.",
		"README.md is standalone.",
		"Choose and/or values with a 1/2 ratio.",
	].join("\n");

	assert.deepEqual(extractFilePaths(markdown), []);
});
