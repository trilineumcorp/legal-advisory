import { z } from "zod";

/**
 * Shapes of the admin API's answers (backend/api/openapi.yaml, tag "Admin
 * console"). Pages validate every response against these before rendering.
 */

const id = z.string().min(1);
const time = z.string();
const maybe = <T extends z.ZodType>(t: T) =>
  t
    .nullable()
    .optional()
    .transform((v) => v ?? null);

export function pageOf<T extends z.ZodType>(item: T) {
  return z.object({
    items: z.array(item),
    page: z.number().int(),
    page_size: z.number().int(),
    total: z.number().int(),
    sort: z.string(),
  });
}

export const dashboardSchema = z.object({
  total_users: z.number(),
  total_lawyers: z.number(),
  pending_verifications: z.number(),
  todays_bookings: z.number(),
  completed_bookings: z.number(),
  revenue_30_days: z.number(),
  revenue_all_time: z.number(),
  gmv_30_days: z.number(),
  refunds_30_days: z.number(),
  refund_count_30_days: z.number(),
  open_support_tickets: z.number(),
  generated_at: time,
});

export const reportSchema = z.object({
  from: z.string(),
  to: z.string(),
  new_users: z.number(),
  bookings_by_status: z.record(z.string(), z.number()),
  gmv: z.number(),
  revenue: z.number(),
  refunds: z.number(),
  refund_count: z.number(),
  paid_out: z.number(),
});
export type Report = z.output<typeof reportSchema>;

export const userSchema = z.object({
  id,
  full_name: z.string(),
  email: maybe(z.string()),
  phone: maybe(z.string()),
  account_type: z.string(),
  status: z.string(),
  created_at: time,
  last_login_at: maybe(time),
});

export const lawyerSchema = z.object({
  id,
  user_id: id,
  display_name: z.string(),
  slug: z.string(),
  city: maybe(z.string()),
  enrolment_number: maybe(z.string()),
  verification_status: z.string(),
  verified_at: maybe(time),
  rating_avg: maybe(z.number()),
  rating_count: z.number(),
  completed_bookings: z.number(),
  accepting_bookings: z.boolean(),
  created_at: time,
});

/** One verification status change: who, when, from, to and why. */
export const statusEventSchema = z.object({
  id,
  verification_id: maybe(id),
  action: z.string(),
  from_status: maybe(z.string()),
  to_status: z.string(),
  actor_type: z.string(),
  actor_id: maybe(id),
  actor_name: maybe(z.string()),
  reason: maybe(z.string()),
  occurred_at: time,
  backfilled: z.boolean(),
});
export type StatusEvent = z.output<typeof statusEventSchema>;

/** A lawyer's current state, for reviewers. */
export const reviewedLawyerSchema = z.object({
  id,
  user_id: id,
  display_name: z.string(),
  verification_status: z.string(),
  suspended_from: maybe(z.string()),
  verified_at: maybe(time),
  created_at: time,
  account: maybe(
    z.object({ email: maybe(z.string()), phone: maybe(z.string()), status: z.string(), joined_at: time }),
  ),
  upcoming_bookings: z.number(),
});
export type ReviewedLawyer = z.output<typeof reviewedLawyerSchema>;

export const lawyerDetailSchema = z.object({
  lawyer: lawyerSchema,
  verifications: z.array(
    z.object({ id, attempt_no: z.number(), status: z.string(), submitted_at: time, decided_at: maybe(time) }),
  ),
  state: reviewedLawyerSchema,
  history: z.array(statusEventSchema),
});

export const verificationQueueSchema = z.object({
  items: z.array(
    z.object({
      id,
      lawyer_id: id,
      display_name: z.string(),
      attempt_no: z.number(),
      status: z.string(),
      submitted_at: time,
      assigned_to: maybe(id),
    }),
  ),
  next_cursor: maybe(z.string()),
});

const text = maybe(z.string());
const list = <T extends z.ZodType>(t: T) =>
  z
    .array(t)
    .nullable()
    .optional()
    .transform((v) => v ?? []);

/** The application as the lawyer submitted it (the attempt's snapshot). */
export const applicationSchema = z.object({
  profile: maybe(
    z.object({
      personal: z.object({ display_name: z.string(), gender: text }),
      professional: z.object({
        headline: text,
        bio: text,
        experience_years: z.number(),
        education: list(z.object({ degree: z.string(), institution: z.string(), year: z.number() })),
      }),
      bar_enrolment: z.object({ bar_council_state: text, enrolment_number: text, enrolment_date: text }),
      practice_areas: list(
        z.object({
          category: z.object({ id, slug: z.string(), name: z.string() }),
          is_primary: z.boolean(),
          years_experience: maybe(z.number()),
        }),
      ),
      languages: list(z.object({ code: z.string(), proficiency: text })),
      jurisdiction: z.object({ courts: list(z.string()), practice_states: list(z.string()) }),
      office: maybe(
        z.object({
          address: z.object({
            line1: z.string(),
            line2: text,
            city: z.string(),
            state: z.string(),
            postal_code: z.string(),
          }),
          timezone: z.string(),
        }),
      ),
      consultation_modes: list(z.string()),
    }),
  ),
  services: list(
    z.object({
      id,
      title: z.string(),
      mode: z.string(),
      duration_minutes: z.number(),
      price: z.object({ amount: z.number() }),
      is_active: z.boolean(),
    }),
  ),
  availability: list(z.object({ weekday: z.number(), start: z.string(), end: z.string() })),
});
export type Application = z.output<typeof applicationSchema>;

export const verificationSchema = z.object({
  id,
  lawyer_id: id,
  attempt_no: z.number(),
  status: z.string(),
  profile_status: z.string(),
  submitted_at: time,
  review_started_at: maybe(time),
  assigned_to: maybe(id),
  assigned_to_name: text,
  decided_at: maybe(time),
  decided_by_name: text,
  decision_reason: text,
  internal_notes: text,
  checklist: maybe(z.record(z.string(), z.boolean())),
  application: applicationSchema,
  documents: z.array(
    z.object({
      id,
      doc_type: z.string(),
      status: z.string(),
      mime_type: z.string(),
      size_bytes: z.number(),
      original_filename: text,
      created_at: time,
    }),
  ),
  lawyer: reviewedLawyerSchema,
  attempts: z.array(
    z.object({
      id,
      attempt_no: z.number(),
      status: z.string(),
      submitted_at: time,
      decided_at: maybe(time),
      decided_by_name: text,
      decision_reason: text,
    }),
  ),
  history: z.array(statusEventSchema),
});
export type Verification = z.output<typeof verificationSchema>;

export const categorySchema = z.object({
  id,
  parent_id: maybe(id),
  slug: z.string(),
  name: z.string(),
  description: maybe(z.string()),
  sort_order: z.number(),
  is_active: z.boolean(),
  updated_at: time,
});

export const serviceSchema = z.object({
  id,
  category_id: id,
  slug: z.string(),
  name: z.string(),
  description: maybe(z.string()),
  is_active: z.boolean(),
});

export const bookingSchema = z.object({
  id,
  reference: z.string(),
  status: z.string(),
  mode: z.string(),
  service_title: z.string(),
  start_at: time,
  end_at: time,
  total: z.number(),
  refund_amount: z.number(),
  client_id: id,
  client_name: z.string(),
  lawyer_id: id,
  lawyer_name: z.string(),
  created_at: time,
});

export const bookingDetailSchema = z.object({
  booking: bookingSchema,
  history: z.array(
    z.object({
      from: maybe(z.string()),
      to: z.string(),
      actor_type: z.string(),
      reason: maybe(z.string()),
      at: time,
    }),
  ),
});

export const paymentSchema = z.object({
  id,
  booking_id: id,
  // CASHFREE, or RAZORPAY for payments taken before the gateway changed.
  provider: z.string(),
  provider_order_id: z.string(),
  provider_payment_id: maybe(z.string()),
  amount: z.number(),
  refunded_amount: z.number(),
  status: z.string(),
  method: maybe(z.string()),
  failure_code: maybe(z.string()),
  failed_attempts: z.number(),
  captured_at: maybe(time),
  created_at: time,
});

export const refundSchema = z.object({
  id,
  payment_id: id,
  booking_id: id,
  amount: z.number(),
  reason_code: z.string(),
  status: z.string(),
  failure_reason: maybe(z.string()),
  created_at: time,
  processed_at: maybe(time),
});

export const documentSchema = z.object({
  id,
  context: z.string(),
  booking_id: maybe(id),
  content_type: z.string(),
  size_bytes: z.number(),
  status: z.string(),
  scan_result: maybe(z.string()),
  created_at: time,
});

export const deliveriesSchema = z.object({
  page: pageOf(
    z.object({
      id,
      type: maybe(z.string()),
      channel: z.string(),
      status: z.string(),
      attempts: z.number(),
      error: maybe(z.string()),
      created_at: time,
    }),
  ),
  last_24h: z.record(z.string(), z.number()),
  push_configured: z.boolean(),
});

export const ticketSchema = z.object({
  id,
  reference: z.string(),
  requester_id: id,
  requester_name: z.string(),
  requester_type: z.string(),
  booking_id: maybe(id),
  category: z.string(),
  subject: z.string(),
  status: z.string(),
  priority: z.string(),
  assigned_to: maybe(id),
  assignee_name: maybe(z.string()),
  has_dispute: z.boolean(),
  first_response_at: maybe(time),
  sla_due_at: maybe(time),
  resolved_at: maybe(time),
  closed_at: maybe(time),
  created_at: time,
  last_activity_at: time,
});
export type Ticket = z.output<typeof ticketSchema>;

export const ticketAttachmentSchema = z.object({
  id,
  filename: z.string(),
  content_type: z.string(),
  size_bytes: z.number(),
  status: z.string(),
});

export const ticketMessageSchema = z.object({
  id,
  author_type: z.string(),
  author_name: z.string(),
  internal: z.boolean(),
  body: z.string(),
  attachments: z.array(ticketAttachmentSchema),
  created_at: time,
});
export type TicketMessage = z.output<typeof ticketMessageSchema>;

export const ticketEventSchema = z.object({
  id,
  actor_type: z.string(),
  actor_name: z.string(),
  action: z.string(),
  from: maybe(z.string()),
  to: maybe(z.string()),
  internal: z.boolean(),
  created_at: time,
});
export type TicketEvent = z.output<typeof ticketEventSchema>;

export const staffDisputeSchema = z.object({
  id,
  ticket_id: id,
  booking_id: id,
  booking_reference: z.string(),
  booking_status: z.string(),
  service_title: z.string(),
  start_at: time,
  total: z.number(),
  client_id: id,
  client_name: z.string(),
  lawyer_id: id,
  lawyer_name: z.string(),
  reason: z.string(),
  description: z.string(),
  requested_outcome: z.string(),
  status: z.string(),
  lawyer_response: maybe(z.string()),
  lawyer_responded_at: maybe(time),
  outcome: maybe(z.string()),
  refund_amount: z.number(),
  resolution: maybe(z.string()),
  decided_by_name: maybe(z.string()),
  decided_at: maybe(time),
  created_at: time,
  earnings_held: z.boolean(),
});
export type StaffDispute = z.output<typeof staffDisputeSchema>;

export const ticketDetailSchema = z.object({
  ticket: ticketSchema,
  messages: z.array(ticketMessageSchema),
  events: z.array(ticketEventSchema),
  dispute: maybe(staffDisputeSchema),
});

export const disputeListItemSchema = z.object({
  id,
  ticket_id: id,
  ticket_reference: z.string(),
  booking_id: id,
  reason: z.string(),
  requested_outcome: z.string(),
  status: z.string(),
  lawyer_responded: z.boolean(),
  outcome: maybe(z.string()),
  refund_amount: z.number(),
  assigned_to: maybe(id),
  created_at: time,
});

export const agentsSchema = z.object({ items: z.array(z.object({ id, full_name: z.string() })) });

export const settingSchema = z.object({
  key: z.string(),
  value: z.unknown(),
  description: maybe(z.string()),
  financial: z.boolean(),
  version: z.number(),
  updated_at: time,
  editable: z.boolean(),
});

export const auditSchema = z.object({
  id,
  occurred_at: time,
  actor_id: maybe(id),
  actor_roles: z.array(z.string()),
  action: z.string(),
  resource_type: maybe(z.string()),
  resource_id: maybe(id),
  outcome: z.string(),
  reason: maybe(z.string()),
  changes: z.unknown(),
});

export const staffSchema = z.object({
  id,
  full_name: z.string(),
  email: z.string(),
  roles: z.array(z.string()),
  status: z.string(),
  mfa_enabled: z.boolean(),
  must_change_password: z.boolean(),
  last_login_at: maybe(time),
  invited_at: time,
});
