// @vitest-environment jsdom
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeAll, describe, expect, it, vi } from "vitest";

import { ActionForm } from "@/components/console/action-form";
import { ConfirmAction, type ActionState } from "@/components/console/confirm-action";

beforeAll(() => {
  // jsdom has <dialog> without the modal API; a minimal stand-in.
  const proto = HTMLDialogElement.prototype;
  proto.showModal ??= function (this: HTMLDialogElement) {
    this.setAttribute("open", "");
  };
  proto.close ??= function (this: HTMLDialogElement) {
    this.removeAttribute("open");
  };
});

type Action = (state: ActionState, form: FormData) => Promise<ActionState>;

function deferred() {
  let resolve!: (s: ActionState) => void;
  const promise = new Promise<ActionState>((r) => (resolve = r));
  return { promise, resolve };
}

describe("ConfirmAction", () => {
  const props = {
    label: "Suspend",
    title: "Suspend this lawyer?",
    description: "They stop appearing in search.",
    confirmLabel: "Suspend lawyer",
    tone: "danger" as const,
    reason: { label: "Reason", minLength: 10 },
  };

  it("runs nothing until confirmed, and sends the reason", async () => {
    const user = userEvent.setup();
    const action = vi.fn<Action>(async () => ({ ok: true, message: "Lawyer suspended." }));
    render(<ConfirmAction {...props} action={action} />);

    const dialog = screen.getByRole("dialog", { hidden: true });
    expect(dialog).not.toHaveAttribute("open");
    await user.click(screen.getByRole("button", { name: "Suspend" }));
    expect(dialog).toHaveAttribute("open");
    expect(action).not.toHaveBeenCalled();

    // Cancel closes without running the action.
    await user.click(screen.getByRole("button", { name: "Cancel" }));
    expect(dialog).not.toHaveAttribute("open");
    expect(action).not.toHaveBeenCalled();

    await user.click(screen.getByRole("button", { name: "Suspend" }));
    await user.type(screen.getByRole("textbox", { name: /Reason/ }), "Complaint under investigation.");
    await user.click(screen.getByRole("button", { name: "Suspend lawyer" }));

    await waitFor(() => expect(action).toHaveBeenCalledOnce());
    const form = action.mock.calls[0]![1];
    expect(form.get("reason")).toBe("Complaint under investigation.");
    // Success closes the dialog and says what happened.
    await waitFor(() => expect(dialog).not.toHaveAttribute("open"));
    expect(screen.getByRole("status")).toHaveTextContent("Lawyer suspended.");
  });

  it("requires a reason of the minimum length before submitting", async () => {
    const user = userEvent.setup();
    const action = vi.fn<Action>(async () => ({ ok: true }));
    render(<ConfirmAction {...props} action={action} />);
    await user.click(screen.getByRole("button", { name: "Suspend" }));
    const reason = screen.getByRole("textbox", { name: /Reason/ });
    expect(reason).toBeRequired();
    expect(reason).toHaveAttribute("minlength", "10");
    expect(reason).toHaveAttribute("maxlength", "1000");

    await user.click(screen.getByRole("button", { name: "Suspend lawyer" }));
    expect(action).not.toHaveBeenCalled();
  });

  it("shows the API's refusal and field messages, keeping the dialog open", async () => {
    const user = userEvent.setup();
    const action = vi.fn<Action>(async () => ({
      error: "You do not have permission to do that.",
      fields: { internal_notes: "is too long" },
    }));
    render(<ConfirmAction {...props} action={action} />);
    await user.click(screen.getByRole("button", { name: "Suspend" }));
    await user.type(screen.getByRole("textbox", { name: /Reason/ }), "A sufficiently long reason.");
    await user.click(screen.getByRole("button", { name: "Suspend lawyer" }));

    const alert = await screen.findByRole("alert", { hidden: true });
    expect(alert).toHaveTextContent("You do not have permission to do that.");
    expect(alert).toHaveTextContent("internal notes is too long");
    expect(screen.getByRole("dialog", { hidden: true })).toHaveAttribute("open");
    expect(screen.queryByRole("status")).not.toBeInTheDocument();
  });

  it("disables the confirm button while the action runs (no double submit)", async () => {
    const user = userEvent.setup();
    const d = deferred();
    const action = vi.fn<Action>(() => d.promise);
    render(<ConfirmAction {...props} reason={undefined} action={action} />);
    await user.click(screen.getByRole("button", { name: "Suspend" }));
    await user.click(screen.getByRole("button", { name: "Suspend lawyer" }));

    const working = await screen.findByRole("button", { name: "Working…", hidden: true });
    expect(working).toBeDisabled();
    await user.click(working);
    expect(action).toHaveBeenCalledOnce();
    d.resolve({ ok: true });
    await waitFor(() => expect(screen.queryByRole("button", { name: "Working…", hidden: true })).toBeNull());
  });
});

describe("ActionForm", () => {
  it("submits its fields and shows the outcome", async () => {
    const user = userEvent.setup();
    const action = vi
      .fn<Action>()
      .mockResolvedValueOnce({ error: "The message is required.", fields: { body: "is required" } })
      .mockResolvedValueOnce({ ok: true, message: "Reply sent." });
    render(
      <ActionForm action={action} submitLabel="Send reply">
        <label>
          Message
          <textarea name="body" />
        </label>
      </ActionForm>,
    );

    await user.click(screen.getByRole("button", { name: "Send reply" }));
    expect(await screen.findByRole("alert")).toHaveTextContent("body is required");

    await user.type(screen.getByRole("textbox", { name: "Message" }), "We have refunded you.");
    await user.click(screen.getByRole("button", { name: "Send reply" }));
    expect(await screen.findByRole("status")).toHaveTextContent("Reply sent.");
    expect(screen.queryByRole("alert")).not.toBeInTheDocument();
    expect(action.mock.calls[1]![1].get("body")).toBe("We have refunded you.");
  });
});
