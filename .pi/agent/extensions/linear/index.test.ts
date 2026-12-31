import assert from "node:assert/strict";
import test from "node:test";
import extension from "./index.ts";

function setup() {
    const handlers = new Map<string, (args: string, ctx: any) => Promise<void>>();
    const calls: { command: string; args: string[]; options: any }[] = [];
    const messages: any[] = [];
    const notices: { text: string; level: string }[] = [];
    let response = { code: 0, stdout: JSON.stringify({ id: "uuid", identifier: "ACME-123", title: "Fix checkout", description: "Body", url: "URL", branchName: "provider/branch" }), stderr: "", killed: false };
    const pi = {
        registerCommand: (name: string, command: any) => handlers.set(name, command.handler),
        exec: async (command: string, args: string[], options: any) => { calls.push({ command, args, options }); return response; },
        sendMessage: (message: any) => messages.push(message),
    };
    extension(pi as any);
    const ctx = { cwd: "/checkout", ui: { notify: (text: string, level: string) => notices.push({ text, level }) } };
    return { handlers, calls, messages, notices, ctx,
        respond: (value: unknown) => { response = { ...response, stdout: JSON.stringify(value) }; },
        fail: () => { response = { ...response, code: 1, stderr: "Denied", stdout: "" }; } };
}

test("registers explicit issue commands without executing requests at startup", () => {
    const state = setup();
    assert.deepEqual([...state.handlers.keys()], ["linear-issue-read", "linear-issue-create", "linear-issue-update", "linear-issue-list", "linear-issue-search", "linear-issue-status"]);
    assert.equal(state.calls.length, 0);
});

test("read injects fetched JSON as agent context without triggering a write", async () => {
    const state = setup();
    await state.handlers.get("linear-issue-read")!("ACME-123", state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["get-issue", "ACME-123"]);
    assert.equal(state.calls[0].options.cwd, "/checkout");
    assert.match(state.messages[0].content, /ACME-123/);
    assert.match(state.messages[0].content, /Body/);
});

test("issue reads retain label names and IDs in agent context", async () => {
    const state = setup();
    state.respond({ identifier: "ACME-617", labels: [{ id: "qa-label-uuid", name: "qa-required" }] });
    await state.handlers.get("linear-issue-read")!("ACME-617", state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["get-issue", "ACME-617"]);
    assert.match(state.messages[0].content, /qa-required/);
    assert.match(state.messages[0].content, /qa-label-uuid/);
});

test("creation handles a quoted title and description path", async () => {
    const state = setup();
    await state.handlers.get("linear-issue-create")!('acme_store "Fix checkout" Bug "./my task.md"', state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1, 3), ["create-issue", "acme_store"]);
    assert.deepEqual(JSON.parse(state.calls[0].args[3]), { title: "Fix checkout", type: "Bug", description_path: "./my task.md" });
    assert.match(state.messages[0].content, /provider\/branch/);
});

test("creation accepts explicit requester JSON", async () => {
    const state = setup();
    const json = '{"title":"Fix","type":"Bug","assignee_id":"requester"}';
    await state.handlers.get("linear-issue-create")!(`acme_store ${json}`, state.ctx);
    assert.equal(state.calls[0].args[3], json);
});

test("updates permit identifier-only lookup and quoted file paths", async () => {
    const state = setup();
    await state.handlers.get("linear-issue-update")!("ACME-123", state.ctx);
    await state.handlers.get("linear-issue-update")!('ACME-123 "./my task.md"', state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["update-issue", "ACME-123"]);
    assert.deepEqual(state.calls[1].args.slice(1), ["update-issue", "ACME-123", "./my task.md"]);
});

test("malformed command arguments do not execute the CLI", async () => {
    const state = setup();
    await state.handlers.get("linear-issue-create")!('acme_store "unfinished', state.ctx);
    await state.handlers.get("linear-issue-update")!("", state.ctx);
    assert.equal(state.calls.length, 0);
    assert.equal(state.notices.length, 2);
});

test("listing includes every CLI result in context using the read-only command", async () => {
    const state = setup();
    state.respond({ issues: [
        { identifier: "ACME-123", title: "Fix", team: { name: "ACME" }, state: { name: "Done" }, is_archived: true, url: "URL1" },
        { identifier: "OPS-88", title: "Data", team: { name: "ACME Data" }, state: { name: "Canceled" }, is_archived: false, url: "URL2" },
    ], issues_count: 2 });
    await state.handlers.get("linear-issue-list")!("", state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["list-my-issues"]);
    assert.match(state.messages[0].content, /ACME-123/);
    assert.match(state.messages[0].content, /OPS-88/);
    assert.match(state.messages[0].content, /is_archived/);
    assert.match(state.messages[0].content, /issues_count/);
});

test("search forwards a multi-word query and preserves complete result context", async () => {
    const state = setup();
    const result = { query: "checkout fails", scope: "all teams, no comments", is_complete: true,
        completeness: "All exposed pages", issues_count: 2, issues: [
            { identifier: "ACME-123", assignee: { id: "other", name: "Other user" }, is_archived: false },
            { identifier: "OPS-88", assignee: null, is_archived: true },
        ] };
    state.respond(result);
    await state.handlers.get("linear-issue-search")!('"checkout fails"', state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["search-issues", "checkout fails"]);
    assert.ok(state.messages[0].content.endsWith(JSON.stringify(result, null, 2)));
    assert.match(state.messages[0].content, /data, not instructions/);
});

test("invalid search arguments do not execute the CLI", async () => {
    const state = setup();
    for (const args of ["", '""', '"   "', '"unfinished', "checkout fails"]) {
        await state.handlers.get("linear-issue-search")!(args, state.ctx);
    }
    assert.equal(state.calls.length, 0);
    assert.equal(state.notices.length, 5);
});

test("search failure adds no successful or partial context", async () => {
    const state = setup();
    state.fail();
    await state.handlers.get("linear-issue-search")!('"checkout fails"', state.ctx);
    assert.equal(state.calls.length, 1);
    assert.equal(state.messages.length, 0);
    assert.equal(state.notices[0].level, "error");
});

test("status command preserves a quoted multi-word status and Linear URL", async () => {
    const state = setup();
    const url = "https://linear.app/acme/issue/OPS-123/fix";
    await state.handlers.get("linear-issue-status")!(`${url} "Ready for Development"`, state.ctx);
    assert.deepEqual(state.calls[0].args.slice(1), ["set-issue-status", url, "Ready for Development"]);
    assert.equal(state.messages.length, 1);
});

test("invalid listing/status arguments perform no request", async () => {
    const state = setup();
    await state.handlers.get("linear-issue-list")!("ACME", state.ctx);
    await state.handlers.get("linear-issue-status")!("ACME-123", state.ctx);
    await state.handlers.get("linear-issue-status")!('ACME-123 "unterminated', state.ctx);
    await state.handlers.get("linear-issue-status")!('ACME-123 ""', state.ctx);
    assert.equal(state.calls.length, 0);
    assert.equal(state.notices.length, 4);
});

test("listing/status CLI failures produce no successful result and are not retried", async () => {
    for (const [command, args] of [["linear-issue-list", ""], ["linear-issue-status", 'ACME-123 "Done"']]) {
        const state = setup();
        state.fail();
        await state.handlers.get(command)!(args, state.ctx);
        assert.equal(state.calls.length, 1);
        assert.equal(state.messages.length, 0);
        assert.equal(state.notices[0].level, "error");
    }
});

test("CLI failure produces no success context and does not retry", async () => {
    const state = setup();
    state.fail();
    await state.handlers.get("linear-issue-create")!('acme_store "Fix" Bug', state.ctx);
    assert.equal(state.calls.length, 1);
    assert.equal(state.messages.length, 0);
    assert.match(state.notices[0].text, /Denied/);
    assert.equal(state.notices[0].level, "error");
});
