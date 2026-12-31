import { assertEquals } from "@std/assert";
import type { SupabaseClient } from "@supabase/supabase-js";
import { handler } from "../functions/restful-tasks/index.ts";

interface MockResult {
  data?: unknown;
  error?: unknown;
}

interface MockCall {
  method: string;
  args: unknown[];
}

function createSupabaseMock(result: MockResult) {
  const calls: MockCall[] = [];
  const builder: Record<string, unknown> = {};

  for (const method of ["select", "eq", "delete", "update", "insert"]) {
    builder[method] = (...args: unknown[]) => {
      calls.push({ method, args });
      return builder;
    };
  }
  builder.then = (
    resolve: (value: unknown) => unknown,
    reject?: (reason: unknown) => unknown,
  ) => Promise.resolve(result).then(resolve, reject);

  const client = {
    from: (table: string) => {
      calls.push({ method: "from", args: [table] });
      return builder;
    },
  };

  return { client: client as unknown as SupabaseClient, calls };
}

Deno.test("GET / lists all tasks", async () => {
  const tasks = [{ id: "1", name: "Write tests", status: 0 }];
  const { client, calls } = createSupabaseMock({ data: tasks, error: null });

  const res = await handler(new Request("http://localhost/"), client);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { tasks });
  assertEquals(calls, [
    { method: "from", args: ["tasks"] },
    { method: "select", args: ["*"] },
  ]);
});

Deno.test("GET /restful-tasks/:id returns one task", async () => {
  const task = { id: "42", name: "Ship it", status: 1 };
  const { client, calls } = createSupabaseMock({ data: task, error: null });

  const res = await handler(
    new Request("http://localhost/restful-tasks/42"),
    client,
  );

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { task });
  assertEquals(calls, [
    { method: "from", args: ["tasks"] },
    { method: "select", args: ["*"] },
    { method: "eq", args: ["id", "42"] },
  ]);
});

Deno.test("POST / creates a task from the task field", async () => {
  const task = { name: "New task", status: 0 };
  const { client, calls } = createSupabaseMock({ error: null });

  const res = await handler(
    new Request("http://localhost/", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ task }),
    }),
    client,
  );

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { task });
  assertEquals(calls, [
    { method: "from", args: ["tasks"] },
    { method: "insert", args: [task] },
  ]);
});

Deno.test("PUT /restful-tasks/:id updates a task", async () => {
  const task = { name: "Updated task", status: 1 };
  const { client, calls } = createSupabaseMock({ error: null });

  const res = await handler(
    new Request("http://localhost/restful-tasks/42", {
      method: "PUT",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ task }),
    }),
    client,
  );

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { task });
  assertEquals(calls, [
    { method: "from", args: ["tasks"] },
    { method: "update", args: [task] },
    { method: "eq", args: ["id", "42"] },
  ]);
});

Deno.test("DELETE /restful-tasks/:id deletes a task", async () => {
  const { client, calls } = createSupabaseMock({ error: null });

  const res = await handler(
    new Request("http://localhost/restful-tasks/42", { method: "DELETE" }),
    client,
  );

  assertEquals(res.status, 200);
  assertEquals(await res.json(), {});
  assertEquals(calls, [
    { method: "from", args: ["tasks"] },
    { method: "delete", args: [] },
    { method: "eq", args: ["id", "42"] },
  ]);
});

Deno.test("database errors return 400 with the error message", async () => {
  const { client } = createSupabaseMock({
    error: { message: "permission denied" },
  });

  const res = await handler(new Request("http://localhost/"), client);

  assertEquals(res.status, 400);
  assertEquals(await res.json(), { error: "permission denied" });
});
