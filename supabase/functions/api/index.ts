import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const anonClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const PH_PHONE_REGEX = /^(?:\+63|0)(?:9\d{9}|2\d{7,8}|[3-8]\d{7,8})$/;
const HHMM_REGEX = /^([01]\d|2[0-3]):[0-5]\d$/;
const ALLOWED_PROOF_EXTS = new Set(["pdf", "jpg", "jpeg", "png"]);
const ALLOWED_PROOF_MIMES = new Set(["application/pdf", "image/jpeg", "image/png"]);
const MAX_PROOF_BYTES = 5 * 1024 * 1024;
const ALLOWED_AVATAR_EXTS = new Set(["jpg", "jpeg", "png", "webp"]);
const ALLOWED_AVATAR_MIMES = new Set(["image/jpeg", "image/png", "image/webp"]);
const MAX_AVATAR_BYTES = 3 * 1024 * 1024;
const ALLOWED_CHAT_EXTS = new Set(["jpg", "jpeg", "png", "webp", "pdf"]);
const ALLOWED_CHAT_IMAGE_EXTS = new Set(["jpg", "jpeg", "png", "webp"]);
const MAX_CHAT_ATTACHMENT_BYTES = 5 * 1024 * 1024;
const ALLOWED_COVER_EXTS = new Set(["jpg", "jpeg", "png", "webp"]);
const MAX_COVER_BYTES = 5 * 1024 * 1024;

const SUBSCRIPTION_PLANS = [
  {
    code: "free",
    name: "Free",
    tagline: "For grassroots & community drop-off drives",
    monthly_price_php: 0,
    annual_price_php: 0,
    max_centers: 1,
    ad_free: false,
    badge: null,
    features: [
      "1 verified donation center",
      "Direct donor messaging & offer cards",
      "Real-time open/closed schedule & urgent needs",
      "Ad-supported experience",
    ],
  },
  {
    code: "partner_plus",
    name: "Partner Plus",
    tagline: "For growing charities & multi-barangay hubs",
    monthly_price_php: 499,
    annual_price_php: 4990,
    max_centers: 5,
    ad_free: true,
    badge: "Most popular",
    features: [
      "Up to 5 verified donation centers",
      "Completely ad-free experience",
      "Verified Partner badge on map & details",
      "Priority Urgent Needs visibility",
      "Faster administrator verification queue",
    ],
  },
  {
    code: "org_pro",
    name: "Organization Pro",
    tagline: "For established NGOs, churches & relief networks",
    monthly_price_php: 999,
    annual_price_php: 9990,
    max_centers: 999,
    ad_free: true,
    badge: "Unlimited centers",
    features: [
      "Unlimited donation center branches",
      "Completely ad-free experience",
      "Davao-wide featured urgent spotlight",
      "Full donor review & complaint insights",
      "Dedicated priority partner support",
    ],
  },
] as const;

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, accept",
  "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
    },
  });
}

interface AppUserRow {
  id: number;
  auth_user_id: string;
  name: string;
  email: string;
  role: "donor" | "organization" | "admin";
  status: "active" | "suspended";
  avatar_url?: string | null;
  subscription_plan?: string | null;
  subscription_cycle?: string | null;
  subscription_expires_at?: string | null;
  created_at: string;
}

function effectiveSubscriptionPlan(u: AppUserRow): "free" | "partner_plus" | "org_pro" {
  const raw = String(u.subscription_plan ?? "free").toLowerCase();
  if (raw !== "partner_plus" && raw !== "org_pro") return "free";
  if (u.subscription_expires_at) {
    const expMs = new Date(u.subscription_expires_at).getTime();
    if (!Number.isNaN(expMs) && expMs < Date.now()) {
      return "free";
    }
  }
  return raw;
}

function maxCentersForPlan(plan: string): number {
  if (plan === "org_pro") return 999;
  if (plan === "partner_plus") return 5;
  return 1;
}

interface CategoryRow {
  id: number;
  name: string;
  slug?: string;
}

interface CenterRow {
  id: number;
  owner_id: number;
  name: string;
  organization_name: string;
  address: string;
  barangay: string;
  city: string;
  latitude: number;
  longitude: number;
  contact_number: string;
  operating_days: string;
  opens_at: string;
  closes_at: string;
  needs_note?: string | null;
  cover_photo_url?: string | null;
  registration_status: "pending" | "approved" | "rejected";
  rejection_reason: string | null;
  is_active: boolean;
  proof_file_path: string | null;
  proof_original_name: string | null;
  reviewed_by: number | null;
  reviewed_at: string | null;
  created_at: string;
  updated_at: string;
  deleted_at: string | null;
  center_item_categories?: Array<{
    is_urgent?: boolean;
    item_categories: CategoryRow | null;
  }>;
  owner?: {
    id: number;
    name: string;
    email: string;
    avatar_url?: string | null;
    subscription_plan?: string | null;
    subscription_expires_at?: string | null;
  } | null;
}

function formatUser(
  u: AppUserRow,
  extras?: { hasGoogleAvatar?: boolean; isGoogleOnly?: boolean },
) {
  const plan = effectiveSubscriptionPlan(u);
  return {
    id: Number(u.id),
    name: u.name,
    email: u.email,
    role: u.role,
    status: u.status,
    avatar_url: u.avatar_url ?? null,
    subscription_plan: plan,
    subscription_cycle: plan === "free" ? null : (u.subscription_cycle ?? "monthly"),
    subscription_expires_at: plan === "free" ? null : (u.subscription_expires_at ?? null),
    max_centers: maxCentersForPlan(plan),
    is_ad_free: plan !== "free" || u.role === "admin",
    ...(extras?.hasGoogleAvatar !== undefined
      ? { has_google_avatar: extras.hasGoogleAvatar }
      : {}),
    ...(extras?.isGoogleOnly !== undefined
      ? { is_google_only: extras.isGoogleOnly }
      : {}),
    created_at: u.created_at,
  };
}

function distanceKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const R = 6371.0;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(R * c * 100) / 100;
}

const DAY_INDEX: Record<string, number> = {
  mon: 1,
  monday: 1,
  tue: 2,
  tues: 2,
  tuesday: 2,
  wed: 3,
  wednesday: 3,
  thu: 4,
  thur: 4,
  thurs: 4,
  thursday: 4,
  fri: 5,
  friday: 5,
  sat: 6,
  saturday: 6,
  sun: 7,
  sunday: 7,
};

function isOperatingOnDay(operatingDays: string, isoDay: number): boolean {
  const normalized = operatingDays
    .trim()
    .toLowerCase()
    .replaceAll("–", "-")
    .replaceAll("—", "-")
    .replace(/\s+to\s+/g, "-")
    .replace(/\s*-\s*/g, "-");

  if (
    normalized === "" ||
    normalized.includes("daily") ||
    normalized.includes("every day") ||
    normalized.includes("24/7")
  ) {
    return true;
  }
  if (normalized === "weekdays") {
    return isoDay >= 1 && isoDay <= 5;
  }
  if (normalized === "weekends") {
    return isoDay >= 6;
  }

  // Handle any day range like "mon-fri", "monday-saturday", "tue-sun"
  const rangeRegex = /\b([a-z]+)-([a-z]+)\b/g;
  let match: RegExpExecArray | null;
  while ((match = rangeRegex.exec(normalized)) !== null) {
    const start = DAY_INDEX[match[1]];
    const end = DAY_INDEX[match[2]];
    if (start && end) {
      if (start <= end) {
        if (isoDay >= start && isoDay <= end) return true;
      } else {
        // Wrap-around range like "Fri-Mon"
        if (isoDay >= start || isoDay <= end) return true;
      }
    }
  }

  // Also check explicit day tokens like "Mon, Wed, Fri"
  for (const [token, idx] of Object.entries(DAY_INDEX)) {
    if (idx === isoDay && new RegExp(`\\b${token}\\b`, "i").test(normalized)) {
      return true;
    }
  }
  return false;
}

function isOpenNowManila(center: CenterRow): boolean {
  if (!center.is_active || center.registration_status !== "approved") {
    return false;
  }
  const now = new Date();
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Manila",
    weekday: "short",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).formatToParts(now);

  const weekdayStr = parts.find((p) => p.type === "weekday")?.value ?? "Mon";
  const hourStr = parts.find((p) => p.type === "hour")?.value ?? "00";
  const minStr = parts.find((p) => p.type === "minute")?.value ?? "00";
  const weekdayIso: Record<string, number> = {
    Mon: 1,
    Tue: 2,
    Wed: 3,
    Thu: 4,
    Fri: 5,
    Sat: 6,
    Sun: 7,
  };
  const isoDay = weekdayIso[weekdayStr] ?? 1;
  if (!isOperatingOnDay(center.operating_days, isoDay)) {
    return false;
  }
  const normalizedHour = hourStr === "24" ? "00" : hourStr;
  const hhmm = `${normalizedHour}:${minStr}`;
  return hhmm >= center.opens_at && hhmm < center.closes_at;
}

function extractCategories(
  center: CenterRow,
): Array<{ id: number; name: string; is_urgent: boolean }> {
  const list = (center.center_item_categories ?? [])
    .filter((row) => row.item_categories !== null && row.item_categories !== undefined)
    .map((row) => ({
      id: Number(row.item_categories!.id),
      name: row.item_categories!.name,
      is_urgent: Boolean(row.is_urgent),
    }));
  list.sort((a, b) => a.id - b.id);
  return list;
}

function formatCenter(
  center: CenterRow,
  opts: {
    distance?: number | null;
    isSaved?: boolean | null;
    includeModeration?: boolean;
  } = {},
) {
  const data: Record<string, unknown> = {
    id: Number(center.id),
    owner_id: Number(center.owner_id),
    name: center.name,
    organization_name: center.organization_name,
    address: center.address,
    barangay: center.barangay,
    city: center.city,
    latitude: Number(center.latitude),
    longitude: Number(center.longitude),
    contact_number: center.contact_number,
    contact_email: center.owner?.email ?? null,
    is_verified_partner: (() => {
      const p = String(center.owner?.subscription_plan ?? "free").toLowerCase();
      if (p !== "partner_plus" && p !== "org_pro") return false;
      if (center.owner?.subscription_expires_at) {
        const exp = new Date(center.owner.subscription_expires_at).getTime();
        if (!Number.isNaN(exp) && exp < Date.now()) return false;
      }
      return true;
    })(),
    needs_note: center.needs_note ?? null,
    cover_photo_url: center.cover_photo_url ?? null,
    operating_days: center.operating_days,
    opens_at: center.opens_at,
    closes_at: center.closes_at,
    is_active: Boolean(center.is_active),
    is_open_now: isOpenNowManila(center),
    categories: extractCategories(center),
    created_at: center.created_at,
    updated_at: center.updated_at,
  };

  if (opts.distance !== undefined && opts.distance !== null) {
    data.distance = opts.distance;
  }
  if (opts.isSaved !== undefined && opts.isSaved !== null) {
    data.is_saved = opts.isSaved;
  }
  if (opts.includeModeration) {
    data.registration_status = center.registration_status;
    data.rejection_reason = center.rejection_reason;
    const baseName = center.proof_file_path
      ? center.proof_file_path.split("/").pop() ?? null
      : null;
    data.proof_file_name = center.proof_original_name ?? baseName;
    data.has_proof = Boolean(center.proof_file_path);
    data.reviewed_by = center.reviewed_by ? Number(center.reviewed_by) : null;
    data.reviewed_at = center.reviewed_at;
    if (center.owner) {
      data.owner = {
        id: Number(center.owner.id),
        name: center.owner.name,
        email: center.owner.email,
      };
    }
  }
  return data;
}

async function proofExistsInStorage(path: string | null): Promise<boolean> {
  if (!path) return false;
  const slashIdx = path.lastIndexOf("/");
  const folder = slashIdx >= 0 ? path.slice(0, slashIdx) : "";
  const fileName = slashIdx >= 0 ? path.slice(slashIdx + 1) : path;
  const { data, error } = await adminClient.storage
    .from("proofs")
    .list(folder, { search: fileName, limit: 10 });
  if (error || !data) return false;
  return data.some((f) => f.name === fileName);
}

async function verifyRegistration(center: CenterRow) {
  const categories = extractCategories(center);
  const requiredComplete =
    center.name.trim().length > 0 &&
    center.organization_name.trim().length > 0 &&
    center.address.trim().length > 0 &&
    center.barangay.trim().length > 0 &&
    center.city.trim().length > 0 &&
    center.contact_number.trim().length > 0 &&
    categories.length > 0;

  const normalizedPhone = center.contact_number
    .trim()
    .replace(/[\s\-()]+/g, "");
  const phoneValid = PH_PHONE_REGEX.test(normalizedPhone);
  const hoursValid = center.closes_at > center.opens_at;
  const proofAttached = await proofExistsInStorage(center.proof_file_path);

  const { data: allActive } = await adminClient
    .from("centers")
    .select("id, name, address")
    .is("deleted_at", null)
    .neq("id", center.id);

  const targetName = center.name.trim().toLowerCase();
  const targetAddr = center.address.trim().toLowerCase();
  const duplicateExists = (allActive ?? []).some(
    (c) =>
      c.name.trim().toLowerCase() === targetName &&
      c.address.trim().toLowerCase() === targetAddr,
  );

  return {
    passed:
      requiredComplete &&
      phoneValid &&
      hoursValid &&
      proofAttached &&
      !duplicateExists,
    checks: {
      required_details_complete: requiredComplete,
      contact_format_valid: phoneValid,
      operating_hours_valid: hoursValid,
      proof_attached: proofAttached,
      no_duplicate_found: !duplicateExists,
    },
  };
}

async function parseRequestBody(req: Request): Promise<{
  fields: Record<string, unknown>;
  proofFile: File | null;
  avatarFile: File | null;
  attachmentFile: File | null;
  coverPhotoFile: File | null;
}> {
  const contentType = req.headers.get("content-type") ?? "";
  if (contentType.includes("multipart/form-data")) {
    const formData = await req.formData();
    const fields: Record<string, unknown> = {};
    const categories: string[] = [];
    const urgentCategories: string[] = [];
    let proofFile: File | null = null;
    let avatarFile: File | null = null;
    let attachmentFile: File | null = null;
    let coverPhotoFile: File | null = null;

    for (const [key, value] of formData.entries()) {
      if (value instanceof File) {
        if (key === "proof") proofFile = value;
        if (key === "avatar") avatarFile = value;
        if (key === "attachment") attachmentFile = value;
        if (key === "cover_photo") coverPhotoFile = value;
      } else if (key === "categories[]" || key === "categories") {
        categories.push(String(value));
      } else if (key === "urgent_categories[]" || key === "urgent_categories") {
        urgentCategories.push(String(value));
      } else {
        fields[key] = String(value);
      }
    }
    if (categories.length > 0) {
      fields.categories = categories;
    }
    if (urgentCategories.length > 0) {
      fields.urgent_categories = urgentCategories;
    }
    return { fields, proofFile, avatarFile, attachmentFile, coverPhotoFile };
  }

  try {
    const json = (await req.json()) as Record<string, unknown>;
    return {
      fields: json ?? {},
      proofFile: null,
      avatarFile: null,
      attachmentFile: null,
      coverPhotoFile: null,
    };
  } catch {
    return {
      fields: {},
      proofFile: null,
      avatarFile: null,
      attachmentFile: null,
      coverPhotoFile: null,
    };
  }
}

async function validateCenterInput(
  fields: Record<string, unknown>,
  proofFile: File | null,
  requireProof: boolean,
  ignoreCenterId: number | null,
): Promise<{
  errors: Record<string, string[]>;
  values?: {
    name: string;
    organization_name: string;
    address: string;
    barangay: string;
    city: string;
    latitude: number;
    longitude: number;
    contact_number: string;
    operating_days: string;
    opens_at: string;
    closes_at: string;
    categories: number[];
    urgent_categories: number[];
    needs_note: string | null;
  };
}> {
  const errors: Record<string, string[]> = {};
  const addErr = (field: string, msg: string) => {
    if (!errors[field]) errors[field] = [];
    if (!errors[field].includes(msg)) errors[field].push(msg);
  };

  const str = (k: string) => String(fields[k] ?? "").trim();
  const name = str("name");
  const organization_name = str("organization_name");
  const address = str("address");
  const barangay = str("barangay");
  const city = str("city");
  const contact_number = str("contact_number");
  const operating_days = str("operating_days");
  const opens_at = str("opens_at");
  const closes_at = str("closes_at");

  const lat = Number(fields.latitude);
  const lng = Number(fields.longitude);

  if (!name) addErr("name", "Center name is required.");
  if (!organization_name) addErr("organization_name", "Organization name is required.");
  if (!address) addErr("address", "Street address is required.");
  if (!barangay) addErr("barangay", "Barangay is required.");
  if (!city) addErr("city", "City is required.");
  if (!Number.isFinite(lat) || lat < -90 || lat > 90) {
    addErr("latitude", "Valid latitude is required.");
  }
  if (!Number.isFinite(lng) || lng < -180 || lng > 180) {
    addErr("longitude", "Valid longitude is required.");
  }
  if (!contact_number) {
    addErr("contact_number", "Contact number is required.");
  } else {
    const normalizedPhone = contact_number.replace(/[\s\-()]+/g, "");
    if (!PH_PHONE_REGEX.test(normalizedPhone)) {
      addErr("contact_number", "Enter a valid Philippine mobile or landline number.");
    }
  }
  if (!operating_days) addErr("operating_days", "Operating days are required.");
  if (!opens_at || !HHMM_REGEX.test(opens_at)) {
    addErr("opens_at", "Invalid operating hours");
  }
  if (!closes_at || !HHMM_REGEX.test(closes_at)) {
    addErr("closes_at", "Invalid operating hours");
  }
  if (
    HHMM_REGEX.test(opens_at) &&
    HHMM_REGEX.test(closes_at) &&
    closes_at <= opens_at
  ) {
    addErr("closes_at", "Invalid operating hours");
  }

  let rawCats: unknown[] = [];
  if (Array.isArray(fields.categories)) {
    rawCats = fields.categories;
  } else if (typeof fields.categories === "string" && fields.categories.trim()) {
    rawCats = fields.categories.split(",");
  }
  const catIds = [
    ...new Set(
      rawCats
        .map((v) => Number(v))
        .filter((n) => Number.isInteger(n) && n > 0),
    ),
  ];

  if (catIds.length === 0) {
    addErr("categories", "Please select at least one item type.");
  } else {
    const { data: existingCats } = await adminClient
      .from("item_categories")
      .select("id")
      .in("id", catIds);
    if ((existingCats?.length ?? 0) !== catIds.length) {
      addErr("categories", "Please select valid item categories.");
    }
  }

  if (requireProof && !proofFile) {
    addErr("proof", "Please upload a proof of legitimacy (PDF, JPG, or PNG).");
  }
  if (proofFile) {
    const ext = proofFile.name.includes(".")
      ? proofFile.name.split(".").pop()?.toLowerCase() ?? ""
      : "";
    const mime = (proofFile.type || "").toLowerCase();
    const hasValidExt = ALLOWED_PROOF_EXTS.has(ext);
    const hasGenericOrEmptyMime =
      mime === "" || mime === "application/octet-stream";
    const hasValidMime = ALLOWED_PROOF_MIMES.has(mime);
    if (!hasValidExt || (!hasGenericOrEmptyMime && !hasValidMime)) {
      addErr("proof", "Proof must be a PDF, JPG, or PNG file.");
    }
    if (proofFile.size > MAX_PROOF_BYTES) {
      addErr("proof", "Proof file must be 5 MB or smaller.");
    }
  }

  if (name && address) {
    let dupQuery = adminClient
      .from("centers")
      .select("id, name, address")
      .is("deleted_at", null);
    if (ignoreCenterId !== null) {
      dupQuery = dupQuery.neq("id", ignoreCenterId);
    }
    const { data: candidates } = await dupQuery;
    const isDup = (candidates ?? []).some(
      (c) =>
        c.name.trim().toLowerCase() === name.toLowerCase() &&
        c.address.trim().toLowerCase() === address.toLowerCase(),
    );
    if (isDup) {
      addErr("name", "This donation center is already registered.");
    }
  }

  if (Object.keys(errors).length > 0) {
    return { errors };
  }

  let rawUrgent: unknown[] = [];
  if (Array.isArray(fields.urgent_categories)) {
    rawUrgent = fields.urgent_categories;
  } else if (
    typeof fields.urgent_categories === "string" &&
    fields.urgent_categories.trim()
  ) {
    rawUrgent = fields.urgent_categories.split(",");
  }
  const catSet = new Set(catIds);
  const urgentCatIds = [
    ...new Set(
      rawUrgent
        .map((v) => Number(v))
        .filter((n) => Number.isInteger(n) && catSet.has(n)),
    ),
  ];
  const rawNeedsNote = str("needs_note");
  const needsNote =
    rawNeedsNote.length > 0 ? rawNeedsNote.slice(0, 400) : null;

  return {
    errors: {},
    values: {
      name,
      organization_name,
      address,
      barangay,
      city,
      latitude: lat,
      longitude: lng,
      contact_number,
      operating_days,
      opens_at,
      closes_at,
      categories: catIds,
      urgent_categories: urgentCatIds,
      needs_note: needsNote,
    },
  };
}

function validationErrorResponse(errors: Record<string, string[]>): Response {
  const firstMsg =
    Object.values(errors).flat()[0] ?? "The given data was invalid.";
  return jsonResponse({ message: firstMsg, errors }, 422);
}

async function authenticateRequest(
  req: Request,
  allowedRoles?: Array<"donor" | "organization" | "admin">,
): Promise<{ user?: AppUserRow; token?: string; errorResponse?: Response }> {
  const authHeader = req.headers.get("authorization") ?? "";
  const token = authHeader.startsWith("Bearer ")
    ? authHeader.slice(7).trim()
    : "";

  if (!token) {
    return { errorResponse: jsonResponse({ message: "Unauthenticated." }, 401) };
  }

  const { data: authData, error: authErr } = await adminClient.auth.getUser(token);
  if (authErr || !authData?.user) {
    return { errorResponse: jsonResponse({ message: "Unauthenticated." }, 401) };
  }

  const { data: appUser, error: userErr } = await adminClient
    .from("users")
    .select("*")
    .eq("auth_user_id", authData.user.id)
    .maybeSingle();

  if (userErr || !appUser) {
    return { errorResponse: jsonResponse({ message: "Unauthenticated." }, 401) };
  }

  const typedUser = appUser as AppUserRow;
  if (typedUser.status !== "active") {
    return {
      errorResponse: jsonResponse(
        { message: "Your account has been suspended." },
        403,
      ),
    };
  }

  if (allowedRoles && !allowedRoles.includes(typedUser.role)) {
    return { errorResponse: jsonResponse({ message: "Forbidden." }, 403) };
  }

  return { user: typedUser, token };
}

const CENTER_SELECT =
  "*, center_item_categories(is_urgent, item_categories(id, name)), owner:users!centers_owner_id_fkey(id, name, email, avatar_url, subscription_plan, subscription_expires_at)";

async function fetchCenterById(
  id: number,
  includeDeleted = false,
): Promise<CenterRow | null> {
  let q = adminClient.from("centers").select(CENTER_SELECT).eq("id", id);
  if (!includeDeleted) {
    q = q.is("deleted_at", null);
  }
  const { data } = await q.maybeSingle();
  return (data as CenterRow | null) ?? null;
}

async function syncCategories(
  centerId: number,
  categoryIds: number[],
  urgentCategoryIds: number[] = [],
) {
  await adminClient
    .from("center_item_categories")
    .delete()
    .eq("center_id", centerId);
  if (categoryIds.length > 0) {
    const urgentSet = new Set(urgentCategoryIds);
    await adminClient.from("center_item_categories").insert(
      categoryIds.map((catId) => ({
        center_id: centerId,
        item_category_id: catId,
        is_urgent: urgentSet.has(catId),
      })),
    );
  }
}

async function uploadProof(
  authUserId: string,
  file: File,
): Promise<{ path: string; originalName: string }> {
  const ext = (file.name.split(".").pop()?.toLowerCase() ?? "pdf").replace(
    /[^a-z0-9]/g,
    "",
  );
  const path = `${authUserId}/${crypto.randomUUID()}.${ext || "pdf"}`;
  const bytes = new Uint8Array(await file.arrayBuffer());
  const contentType =
    file.type ||
    (ext === "pdf"
      ? "application/pdf"
      : ext === "png"
      ? "image/png"
      : "image/jpeg");

  const { error } = await adminClient.storage
    .from("proofs")
    .upload(path, bytes, { contentType, upsert: false });

  if (error) {
    throw new Error(`Proof upload failed: ${error.message}`);
  }
  return { path, originalName: file.name };
}

async function uploadAvatar(
  authUserId: string,
  file: File,
): Promise<string> {
  const ext = (file.name.split(".").pop()?.toLowerCase() ?? "jpg").replace(
    /[^a-z0-9]/g,
    "",
  );
  const path = `${authUserId}/${crypto.randomUUID()}.${ext || "jpg"}`;
  const bytes = new Uint8Array(await file.arrayBuffer());
  const contentType =
    file.type ||
    (ext === "png"
      ? "image/png"
      : ext === "webp"
      ? "image/webp"
      : "image/jpeg");

  const { error } = await adminClient.storage
    .from("avatars")
    .upload(path, bytes, { contentType, upsert: false });

  if (error) {
    throw new Error(`Avatar upload failed: ${error.message}`);
  }
  return `${SUPABASE_URL}/storage/v1/object/public/avatars/${path}`;
}

async function uploadChatAttachment(
  authUserId: string,
  file: File,
): Promise<{ url: string; name: string; type: "image" | "file" }> {
  const ext = (file.name.split(".").pop()?.toLowerCase() ?? "").replace(
    /[^a-z0-9]/g,
    "",
  );
  if (!ALLOWED_CHAT_EXTS.has(ext)) {
    throw new Error("Attachment must be a JPG, PNG, WEBP, or PDF file.");
  }
  const bytes = new Uint8Array(await file.arrayBuffer());
  if (bytes.length > MAX_CHAT_ATTACHMENT_BYTES) {
    throw new Error("Attachment must be 5 MB or smaller.");
  }
  const isImage = ALLOWED_CHAT_IMAGE_EXTS.has(ext);
  const contentType =
    file.type ||
    (ext === "pdf"
      ? "application/pdf"
      : ext === "png"
      ? "image/png"
      : ext === "webp"
      ? "image/webp"
      : "image/jpeg");
  const path = `${authUserId}/${crypto.randomUUID()}.${ext}`;
  const { error } = await adminClient.storage
    .from("chat-attachments")
    .upload(path, bytes, { contentType, upsert: false });

  if (error) {
    throw new Error(`Attachment upload failed: ${error.message}`);
  }
  return {
    url: `${SUPABASE_URL}/storage/v1/object/public/chat-attachments/${path}`,
    name: file.name || `attachment.${ext}`,
    type: isImage ? "image" : "file",
  };
}

async function uploadCenterCoverPhoto(
  authUserId: string,
  file: File,
): Promise<string> {
  const ext = (file.name.split(".").pop()?.toLowerCase() ?? "").replace(
    /[^a-z0-9]/g,
    "",
  );
  if (!ALLOWED_COVER_EXTS.has(ext)) {
    throw new Error("Center cover photo must be a JPG, PNG, or WEBP image.");
  }
  const bytes = new Uint8Array(await file.arrayBuffer());
  if (bytes.length > MAX_COVER_BYTES) {
    throw new Error("Center cover photo must be 5 MB or smaller.");
  }
  const contentType =
    file.type ||
    (ext === "png"
      ? "image/png"
      : ext === "webp"
      ? "image/webp"
      : "image/jpeg");
  const path = `${authUserId}/${crypto.randomUUID()}.${ext}`;
  const { error } = await adminClient.storage
    .from("center-photos")
    .upload(path, bytes, { contentType, upsert: false });

  if (error) {
    throw new Error(`Cover photo upload failed: ${error.message}`);
  }
  return `${SUPABASE_URL}/storage/v1/object/public/center-photos/${path}`;
}

function generateHandoverCode(): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = new Uint8Array(6);
  crypto.getRandomValues(bytes);
  let out = "GP-";
  for (let i = 0; i < 6; i++) {
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}

function buildPasswordResetEmailHtml(name: string, code: string): string {
  const safeName = escapeHtml(name || "there");
  return `
  <div style="font-family:Arial,sans-serif;max-width:520px;margin:0 auto;padding:24px;background:#f4fbf7;border-radius:16px;color:#0f2a1d;">
    <div style="background:linear-gradient(135deg,#0f6b43,#168a56);padding:20px 24px;border-radius:12px;color:#ffffff;">
      <h2 style="margin:0;font-size:20px;">GivePoint Password Reset</h2>
      <p style="margin:6px 0 0;opacity:0.9;font-size:13px;">Davao City Donation Center Locator</p>
    </div>
    <div style="padding:20px 4px;">
      <p style="font-size:15px;">Hi ${safeName},</p>
      <p style="font-size:14px;line-height:1.5;">Use the 6-digit verification code below to reset your GivePoint password. This code expires in <strong>10 minutes</strong>.</p>
      <div style="text-align:center;margin:22px 0;">
        <span style="display:inline-block;font-size:30px;font-weight:800;letter-spacing:8px;background:#ffffff;border:2px solid #168a56;color:#0f6b43;padding:14px 24px;border-radius:12px;">${code}</span>
      </div>
      <p style="font-size:12.5px;color:#4a6b5a;">If you did not request a password reset, you can safely ignore this email.</p>
    </div>
  </div>`;
}

function buildPaymentReceiptEmailHtml(opts: {
  name: string;
  title: string;
  amountPhp: number;
  method: string;
  referenceCode: string;
  cycle?: string | null;
  expiresAt?: string | null;
  isSubscription: boolean;
}): string {
  const safeName = escapeHtml(opts.name || "Friend");
  const safeTitle = escapeHtml(opts.title);
  const safeMethod = escapeHtml(opts.method.toUpperCase());
  const safeRef = escapeHtml(opts.referenceCode);
  const formattedAmt = `₱${Number(opts.amountPhp).toLocaleString("en-PH")}.00`;
  const paidDate = new Date().toLocaleString("en-PH", {
    timeZone: "Asia/Manila",
    year: "numeric",
    month: "short",
    day: "numeric",
    hour: "numeric",
    minute: "2-digit",
  });
  const expiryRow = opts.expiresAt
    ? `<tr><td style="padding:8px 0;color:#5a6e63;font-size:13px;">Valid Until</td><td style="padding:8px 0;text-align:right;font-weight:700;font-size:13px;color:#12271d;">${escapeHtml(
        new Date(opts.expiresAt).toLocaleDateString("en-PH", {
          timeZone: "Asia/Manila",
          year: "numeric",
          month: "short",
          day: "numeric",
        }),
      )}</td></tr>`
    : "";
  const subtitle = opts.isSubscription
    ? `Your ${safeTitle} plan is now active and completely ad-free.`
    : "Thank you for helping keep GivePoint free for donors across Davao City!";

  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 520px; margin: 0 auto; background: #f4f8f6; padding: 24px;">
      <div style="background: linear-gradient(135deg, #0E3F2C, #168A56); padding: 24px; border-radius: 16px 16px 0 0; color: #ffffff; text-align: center;">
        <div style="font-size: 11px; letter-spacing: 1px; font-weight: 700; opacity: 0.85;">GIVEPOINT PAYMENT RECEIPT</div>
        <h1 style="margin: 8px 0 4px; font-size: 22px;">Payment Confirmed!</h1>
        <p style="margin: 0; font-size: 13px; opacity: 0.92;">${subtitle}</p>
      </div>
      <div style="background: #ffffff; padding: 24px; border-radius: 0 0 16px 16px; border: 1px solid #d8e4dd; border-top: none; color: #12271d;">
        <p style="margin-top: 0;">Hi ${safeName},</p>
        <div style="margin: 16px 0; text-align: center; background: #e6f5ec; border: 1px solid #bce0cb; border-radius: 14px; padding: 16px;">
          <div style="font-size: 11px; font-weight: 800; letter-spacing: 0.8px; color: #4a6b5a;">AMOUNT PAID</div>
          <div style="font-size: 28px; font-weight: 900; color: #0e3f2c; margin-top: 4px;">${formattedAmt}</div>
          <div style="display: inline-block; margin-top: 6px; padding: 3px 10px; border-radius: 20px; background: #168a56; color: #ffffff; font-size: 11px; font-weight: 800;">PAID</div>
        </div>
        <table style="width: 100%; border-collapse: collapse; margin-top: 12px;">
          <tr><td style="padding:8px 0;color:#5a6e63;font-size:13px;">Item</td><td style="padding:8px 0;text-align:right;font-weight:700;font-size:13px;">${safeTitle}${opts.cycle ? ` (${escapeHtml(opts.cycle === "annual" ? "Annual" : "Monthly")})` : ""}</td></tr>
          <tr><td style="padding:8px 0;color:#5a6e63;font-size:13px;">Payment Method</td><td style="padding:8px 0;text-align:right;font-weight:700;font-size:13px;">${safeMethod} · PayMongo</td></tr>
          <tr><td style="padding:8px 0;color:#5a6e63;font-size:13px;">Reference No.</td><td style="padding:8px 0;text-align:right;font-weight:700;font-size:13px;font-family:monospace;">${safeRef}</td></tr>
          <tr><td style="padding:8px 0;color:#5a6e63;font-size:13px;">Date Paid</td><td style="padding:8px 0;text-align:right;font-weight:700;font-size:13px;">${escapeHtml(paidDate)}</td></tr>
          ${expiryRow}
        </table>
        <p style="margin-top: 20px; font-size: 12.5px; color: #5a6e63;">You can view this receipt anytime under <strong>Account &amp; Settings → Plan &amp; Subscription → Recent Payments</strong>.<br/>— The GivePoint Davao Team</p>
      </div>
    </div>
  `;
}

// deno-lint-ignore no-explicit-any
async function activatePaymentTransaction(tx: any) {
  const nowIso = new Date().toISOString();
  const wasAlreadyPaid = tx.status === "paid";
  if (!wasAlreadyPaid) {
    await adminClient
      .from("payment_transactions")
      .update({ status: "paid", paid_at: nowIso })
      .eq("id", tx.id);
    tx.status = "paid";
    tx.paid_at = nowIso;
  }

  let expiresAt: string | null = null;
  let receiptTitle = "GivePoint Support Tip";
  const isSubscription =
    tx.kind === "subscription" &&
    (tx.plan_code === "partner_plus" || tx.plan_code === "org_pro");

  if (isSubscription) {
    const days = tx.billing_cycle === "annual" ? 365 : 30;
    expiresAt = new Date(Date.now() + days * 24 * 60 * 60 * 1000).toISOString();
    await adminClient
      .from("users")
      .update({
        subscription_plan: tx.plan_code,
        subscription_cycle: tx.billing_cycle ?? "monthly",
        subscription_expires_at: expiresAt,
      })
      .eq("id", tx.user_id);

    const planName = tx.plan_code === "org_pro" ? "Organization Pro" : "Partner Plus";
    receiptTitle = planName;
    if (!wasAlreadyPaid) {
      await adminClient.from("notifications").insert({
        user_id: tx.user_id,
        type: "subscription_activated",
        title: `${planName} plan activated!`,
        message: `Payment confirmed (Ref: ${tx.reference_code}, ₱${tx.amount_php} via ${String(tx.payment_method ?? "GCash").toUpperCase()}). Ads are removed and your extra center slots are unlocked.`,
      });
    }
  } else if (tx.kind === "tip") {
    if (!wasAlreadyPaid) {
      await adminClient.from("notifications").insert({
        user_id: tx.user_id,
        type: "tip_received",
        title: "Thank you for supporting GivePoint!",
        message: `We received your ₱${tx.amount_php} community support tip (Ref: ${tx.reference_code}). Every contribution helps keep GivePoint free for donors across Davao City.`,
      });
    }
  }

  // Send non-blocking payment receipt email on first confirmation
  if (!wasAlreadyPaid) {
    try {
      const { data: payer } = await adminClient
        .from("users")
        .select("name, email")
        .eq("id", tx.user_id)
        .maybeSingle();
      if (payer?.email) {
        await sendGivePointEmail({
          to: payer.email,
          subject: `Payment Confirmed: ${receiptTitle} (Ref ${tx.reference_code})`,
          html: buildPaymentReceiptEmailHtml({
            name: payer.name ?? "Friend",
            title: receiptTitle,
            amountPhp: Number(tx.amount_php ?? 0),
            method: String(tx.payment_method ?? "gcash"),
            referenceCode: String(tx.reference_code ?? ""),
            cycle: isSubscription ? (tx.billing_cycle ?? "monthly") : null,
            expiresAt,
            isSubscription,
          }),
          text: `Payment confirmed for ${receiptTitle}: ₱${tx.amount_php} via ${String(tx.payment_method ?? "GCash").toUpperCase()} (Ref: ${tx.reference_code}).`,
        });
      }
    } catch (mailErr) {
      console.error("Payment receipt email failed (non-blocking):", mailErr);
    }
  }
  return tx;
}

async function getAuthUserMeta(authUserId: string): Promise<{
  googleAvatar: string | null;
  hasGoogleAvatar: boolean;
  isGoogleOnly: boolean;
}> {
  try {
    const { data } = await adminClient.auth.admin.getUserById(authUserId);
    const u = data?.user;
    if (!u) {
      return { googleAvatar: null, hasGoogleAvatar: false, isGoogleOnly: false };
    }
    const meta = (u.user_metadata ?? {}) as Record<string, unknown>;
    const rawAvatar = String(meta.avatar_url ?? meta.picture ?? "").trim();
    const googleAvatar = rawAvatar.length > 0 ? rawAvatar : null;
    const providers = (u.identities ?? []).map((i) => i.provider);
    const isGoogleOnly =
      providers.includes("google") && !providers.includes("email");
    return {
      googleAvatar,
      hasGoogleAvatar: googleAvatar !== null,
      isGoogleOnly,
    };
  } catch {
    return { googleAvatar: null, hasGoogleAvatar: false, isGoogleOnly: false };
  }
}

async function streamProofResponse(center: CenterRow): Promise<Response> {
  if (!center.proof_file_path) {
    return jsonResponse({ message: "Proof document not found." }, 404);
  }
  const { data, error } = await adminClient.storage
    .from("proofs")
    .download(center.proof_file_path);

  if (error || !data) {
    return jsonResponse({ message: "Proof document not found." }, 404);
  }

  const name =
    center.proof_original_name ??
    center.proof_file_path.split("/").pop() ??
    "proof.pdf";
  const lower = name.toLowerCase();
  const contentType = lower.endsWith(".png")
    ? "image/png"
    : lower.endsWith(".jpg") || lower.endsWith(".jpeg")
    ? "image/jpeg"
    : "application/pdf";

  return new Response(await data.arrayBuffer(), {
    status: 200,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": contentType,
      "Content-Disposition": `inline; filename="${name.replace(/"/g, "")}"`,
    },
  });
}

async function sha256Hex(value: string): Promise<string> {
  const encoded = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", encoded);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function generateSixDigitOtp(): string {
  const buf = new Uint32Array(1);
  crypto.getRandomValues(buf);
  return String(100000 + (buf[0] % 900000));
}

function escapeHtml(raw: string): string {
  return raw
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function buildOtpEmailHtml(name: string, code: string): string {
  const safeName = escapeHtml(name || "there");
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 520px; margin: 0 auto; background: #f4f8f6; padding: 24px;">
      <div style="background: linear-gradient(135deg, #0E3F2C, #168A56); padding: 24px; border-radius: 16px 16px 0 0; color: #ffffff;">
        <div style="font-size: 12px; letter-spacing: 1px; font-weight: 700; opacity: 0.85;">GIVEPOINT DAVAO CITY</div>
        <h1 style="margin: 6px 0 0; font-size: 22px;">Verify your email address</h1>
      </div>
      <div style="background: #ffffff; padding: 24px; border-radius: 0 0 16px 16px; border: 1px solid #d8e4dd; border-top: none; color: #12271d;">
        <p style="margin-top: 0;">Hi ${safeName},</p>
        <p>Enter this 6-digit verification code in GivePoint to complete your registration:</p>
        <div style="margin: 22px 0; text-align: center; background: #e6f5ec; border: 1px solid #bce0cb; border-radius: 14px; padding: 18px;">
          <span style="font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #0e3f2c;">${code}</span>
        </div>
        <p style="font-size: 13px; color: #5a6e63;">This code expires in 10 minutes. If you didn't request this, you can safely ignore this email.</p>
      </div>
    </div>
  `;
}

function buildWelcomeEmailHtml(name: string, role: string): string {
  const safeName = escapeHtml(name || "Friend");
  const isOrg = role === "organization";
  const nextStep = isOrg
    ? "Register your barangay, school, medical, or pet donation center on the Davao City map and connect directly with local donors."
    : "Explore verified barangays, schools, medical desks, and pet shelters across Davao City and coordinate drop-offs directly in chat.";
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 520px; margin: 0 auto; background: #f4f8f6; padding: 24px;">
      <div style="background: linear-gradient(135deg, #0E3F2C, #168A56, #0F7C72); padding: 26px; border-radius: 16px 16px 0 0; color: #ffffff;">
        <div style="font-size: 12px; letter-spacing: 1px; font-weight: 700; opacity: 0.85;">WELCOME TO GIVEPOINT</div>
        <h1 style="margin: 6px 0 0; font-size: 24px;">Make room for good, ${safeName}!</h1>
      </div>
      <div style="background: #ffffff; padding: 24px; border-radius: 0 0 16px 16px; border: 1px solid #d8e4dd; border-top: none; color: #12271d;">
        <p style="margin-top: 0;">Your GivePoint <strong>${isOrg ? "Organization" : "Donor"}</strong> account is ready.</p>
        <p>${nextStep}</p>
        <div style="margin-top: 20px; padding: 14px; background: #e6f5ec; border-radius: 12px; font-size: 13px; color: #103927;">
          <strong>Tip:</strong> Keep your profile updated in Account &amp; Settings anytime, and use in-app Messages to confirm drop-off times smoothly.
        </div>
        <p style="margin-top: 20px; font-size: 12.5px; color: #5a6e63;">Thank you for helping Davao City stay connected.<br/>— The GivePoint Team</p>
      </div>
    </div>
  `;
}

async function sendGivePointEmail(opts: {
  to: string;
  subject: string;
  html: string;
  text: string;
}): Promise<{ delivered: boolean; provider: "brevo" | "resend" | "smtp" | "none"; error?: string }> {
  const fromName = Deno.env.get("MAIL_FROM_NAME") ?? "GivePoint Davao";
  const fromEmail =
    Deno.env.get("MAIL_FROM_EMAIL") ??
    Deno.env.get("GMAIL_USER") ??
    Deno.env.get("SMTP_USER") ??
    "";

  // 1. Brevo Transactional Email API (recommended free HTTPS provider, 300/day)
  const brevoKey = (Deno.env.get("BREVO_API_KEY") ?? "").trim();
  if (brevoKey && fromEmail) {
    try {
      const resp = await fetch("https://api.brevo.com/v3/smtp/email", {
        method: "POST",
        headers: {
          "api-key": brevoKey,
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify({
          sender: { name: fromName, email: fromEmail },
          to: [{ email: opts.to }],
          subject: opts.subject,
          htmlContent: opts.html,
          textContent: opts.text,
        }),
      });
      if (resp.ok) {
        return { delivered: true, provider: "brevo" };
      }
      const errText = await resp.text();
      console.error("Brevo email error:", resp.status, errText);
      return { delivered: false, provider: "brevo", error: errText };
    } catch (e) {
      console.error("Brevo exception:", e);
      return { delivered: false, provider: "brevo", error: String(e) };
    }
  }

  // 2. Resend HTTPS API
  const resendKey = (Deno.env.get("RESEND_API_KEY") ?? "").trim();
  if (resendKey && fromEmail) {
    try {
      const resp = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${resendKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          from: `${fromName} <${fromEmail}>`,
          to: [opts.to],
          subject: opts.subject,
          html: opts.html,
          text: opts.text,
        }),
      });
      if (resp.ok) {
        return { delivered: true, provider: "resend" };
      }
      const errText = await resp.text();
      console.error("Resend email error:", resp.status, errText);
      return { delivered: false, provider: "resend", error: errText };
    } catch (e) {
      console.error("Resend exception:", e);
      return { delivered: false, provider: "resend", error: String(e) };
    }
  }

  // 3. Gmail SMTP / Custom SMTP via nodemailer (set GMAIL_USER + GMAIL_APP_PASSWORD or SMTP_* secrets)
  const smtpUser = (Deno.env.get("SMTP_USER") ?? Deno.env.get("GMAIL_USER") ?? "").trim();
  const smtpPass = (
    Deno.env.get("SMTP_PASS") ??
    Deno.env.get("GMAIL_APP_PASSWORD") ??
    ""
  ).trim();
  if (smtpUser && smtpPass) {
    try {
      const nodemailerMod = await import("npm:nodemailer@6.9.16");
      const nodemailer = nodemailerMod.default ?? nodemailerMod;
      const smtpHost = (Deno.env.get("SMTP_HOST") ?? "smtp.gmail.com").trim();
      const smtpPort = Number(Deno.env.get("SMTP_PORT") ?? "465");
      const transporter = nodemailer.createTransport({
        host: smtpHost,
        port: smtpPort,
        secure: smtpPort === 465,
        auth: { user: smtpUser, pass: smtpPass },
      });
      await transporter.sendMail({
        from: `"${fromName}" <${fromEmail || smtpUser}>`,
        to: opts.to,
        subject: opts.subject,
        html: opts.html,
        text: opts.text,
      });
      return { delivered: true, provider: "smtp" };
    } catch (e) {
      console.error("SMTP email error:", e);
      return { delivered: false, provider: "smtp", error: String(e) };
    }
  }

  return { delivered: false, provider: "none" };
}

async function sendWelcomeEmailSafe(email: string, name: string, role: string) {
  if (!email) return;
  try {
    await sendGivePointEmail({
      to: email,
      subject: "Welcome to GivePoint Davao City!",
      html: buildWelcomeEmailHtml(name, role),
      text: `Welcome to GivePoint, ${name}! Your ${role} account is now active.`,
    });
  } catch (e) {
    console.error("Welcome email failed (non-blocking):", e);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: CORS_HEADERS });
  }

  try {
    const url = new URL(req.url);
    const rawPath = url.pathname.replace(/^\/(?:functions\/v1\/)?api\/?/, "/");
    const path = rawPath === "" ? "/" : rawPath.replace(/\/+$/, "") || "/";
    const method = req.method.toUpperCase();

    // ==================== HEALTH ====================
    if (method === "GET" && (path === "/" || path === "/health")) {
      return jsonResponse({
        status: "ok",
        service: "GivePoint Supabase API",
        version: 11,
      });
    }

    // ==================== AUTH ====================
    if (method === "POST" && path === "/auth/forgot-password") {
      const { fields } = await parseRequestBody(req);
      const email = String(fields.email ?? "").trim().toLowerCase();
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        return validationErrorResponse({ email: ["Enter a valid email address."] });
      }

      const { data: userRow } = await adminClient
        .from("users")
        .select("*")
        .ilike("email", email)
        .maybeSingle();

      if (!userRow) {
        return validationErrorResponse({
          email: ["No GivePoint account was found with that email address."],
        });
      }
      if (userRow.status === "suspended") {
        return jsonResponse(
          { message: "This account is suspended. Please contact an administrator." },
          403,
        );
      }

      const code = generateSixDigitOtp();
      const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();
      await adminClient.from("password_reset_codes").insert({
        email,
        code,
        expires_at: expiresAt,
      });

      const emailResult = await sendGivePointEmail({
        to: email,
        subject: `${code} is your GivePoint password reset code`,
        html: buildPasswordResetEmailHtml(userRow.name, code),
        text: `Your GivePoint password reset code is ${code}. It expires in 10 minutes.`,
      });

      if (emailResult.delivered) {
        return jsonResponse({
          sent: true,
          delivery: "email",
          provider: emailResult.provider,
          expires_in_seconds: 600,
          message: `Password reset code sent to ${email}.`,
        });
      }

      return jsonResponse({
        sent: true,
        delivery: "preview",
        preview_code: code,
        expires_in_seconds: 600,
        message: `Use verification code ${code} to reset your password (configure Brevo or Gmail App Password in Supabase Secrets to send real emails).`,
      });
    }

    if (method === "POST" && path === "/auth/reset-password") {
      const { fields } = await parseRequestBody(req);
      const email = String(fields.email ?? "").trim().toLowerCase();
      const code = String(fields.code ?? "").trim();
      const newPassword = String(fields.new_password ?? "");
      const confirmPassword = String(fields.new_password_confirmation ?? "");

      const errors: Record<string, string[]> = {};
      if (!email) errors.email = ["Email address is required."];
      if (!/^\d{6}$/.test(code)) errors.code = ["Enter the 6-digit verification code."];
      if (newPassword.length < 8) {
        errors.new_password = ["Password must be at least 8 characters."];
      }
      if (newPassword !== confirmPassword) {
        errors.new_password_confirmation = ["Passwords do not match."];
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      const { data: userRow } = await adminClient
        .from("users")
        .select("*")
        .ilike("email", email)
        .maybeSingle();

      if (!userRow) {
        return validationErrorResponse({
          email: ["No GivePoint account was found with that email address."],
        });
      }

      const { data: resetRow } = await adminClient
        .from("password_reset_codes")
        .select("*")
        .ilike("email", email)
        .eq("code", code)
        .is("used_at", null)
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle();

      if (!resetRow) {
        return validationErrorResponse({
          code: ["Invalid verification code. Please check the code and try again."],
        });
      }
      if (new Date(resetRow.expires_at).getTime() < Date.now()) {
        return validationErrorResponse({
          code: ["This verification code has expired. Please request a new one."],
        });
      }

      const { error: authErr } = await adminClient.auth.admin.updateUserById(
        userRow.auth_user_id,
        { password: newPassword },
      );
      if (authErr) {
        return jsonResponse(
          { message: authErr.message || "Unable to reset password." },
          500,
        );
      }

      await adminClient
        .from("password_reset_codes")
        .update({ used_at: new Date().toISOString() })
        .eq("id", resetRow.id);

      return jsonResponse({
        message: "Password updated! You can now sign in with your new password.",
      });
    }

    if (method === "POST" && path === "/auth/send-otp") {
      const { fields } = await parseRequestBody(req);
      const name = String(fields.name ?? "").trim();
      const email = String(fields.email ?? "").trim().toLowerCase();

      const errors: Record<string, string[]> = {};
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        errors.email = ["Enter a valid email address."];
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      const { data: existing } = await adminClient
        .from("users")
        .select("id")
        .ilike("email", email)
        .maybeSingle();

      if (existing) {
        return validationErrorResponse({
          email: ["This email is already in use."],
        });
      }

      const code = generateSixDigitOtp();
      const codeHash = await sha256Hex(`${email}:${code}:givepoint-otp`);
      const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();

      await adminClient.from("email_verification_codes").insert({
        email,
        purpose: "signup",
        code_hash: codeHash,
        expires_at: expiresAt,
      });

      const emailResult = await sendGivePointEmail({
        to: email,
        subject: `${code} is your GivePoint verification code`,
        html: buildOtpEmailHtml(name, code),
        text: `Your GivePoint verification code is ${code}. It expires in 10 minutes.`,
      });

      if (emailResult.delivered) {
        return jsonResponse({
          sent: true,
          delivery: "email",
          provider: emailResult.provider,
          expires_in_seconds: 600,
          message: `Verification code sent to ${email}.`,
        });
      }

      // If SMTP/Brevo secrets are not configured yet, return preview_code so testing still works
      return jsonResponse({
        sent: true,
        delivery: "preview",
        provider: emailResult.provider,
        preview_code: code,
        expires_in_seconds: 600,
        message:
          "Email delivery is in preview mode (configure Gmail SMTP or Brevo in Supabase Secrets for live inbox delivery).",
      });
    }

    if (method === "POST" && path === "/register") {
      const { fields } = await parseRequestBody(req);
      const name = String(fields.name ?? "").trim();
      const email = String(fields.email ?? "").trim().toLowerCase();
      const password = String(fields.password ?? "");
      const passwordConfirmation = String(fields.password_confirmation ?? "");
      const role = String(fields.role ?? "").trim().toLowerCase();
      const otpCode = String(fields.otp_code ?? "").trim();

      const errors: Record<string, string[]> = {};
      if (!name) errors.name = ["Full name is required."];
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        errors.email = ["Enter a valid email address."];
      }
      if (password.length < 8) {
        errors.password = ["Password must be at least 8 characters."];
      } else if (password !== passwordConfirmation) {
        errors.password_confirmation = ["Passwords do not match."];
      }
      if (role !== "donor" && role !== "organization") {
        errors.role = ["Please choose Donor or Organization."];
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      const { data: existing } = await adminClient
        .from("users")
        .select("id")
        .ilike("email", email)
        .maybeSingle();

      if (existing) {
        return validationErrorResponse({
          email: ["This email is already in use."],
        });
      }

      // Verify 6-digit OTP code when supplied
      if (otpCode.length > 0) {
        if (!/^\d{6}$/.test(otpCode)) {
          return validationErrorResponse({
            otp_code: ["Please enter the 6-digit verification code."],
          });
        }
        const { data: otpRow } = await adminClient
          .from("email_verification_codes")
          .select("*")
          .eq("email", email)
          .eq("purpose", "signup")
          .is("consumed_at", null)
          .order("created_at", { ascending: false })
          .limit(1)
          .maybeSingle();

        if (!otpRow || new Date(otpRow.expires_at).getTime() < Date.now()) {
          return validationErrorResponse({
            otp_code: ["Verification code expired. Please request a new code."],
          });
        }
        if (Number(otpRow.attempts) >= 5) {
          return validationErrorResponse({
            otp_code: ["Too many attempts. Please request a new code."],
          });
        }
        const expectedHash = await sha256Hex(`${email}:${otpCode}:givepoint-otp`);
        if (expectedHash !== otpRow.code_hash) {
          await adminClient
            .from("email_verification_codes")
            .update({ attempts: Number(otpRow.attempts) + 1 })
            .eq("id", otpRow.id);
          return validationErrorResponse({
            otp_code: ["Invalid verification code. Please try again."],
          });
        }
        await adminClient
          .from("email_verification_codes")
          .update({ consumed_at: new Date().toISOString() })
          .eq("id", otpRow.id);
      }

      const { data: createdAuth, error: createErr } =
        await adminClient.auth.admin.createUser({
          email,
          password,
          email_confirm: true,
          user_metadata: { name, role },
        });

      if (createErr || !createdAuth?.user) {
        const msg = (createErr?.message ?? "").toLowerCase();
        if (msg.includes("already") || msg.includes("registered")) {
          return validationErrorResponse({
            email: ["This email is already in use."],
          });
        }
        return jsonResponse(
          { message: createErr?.message ?? "Unable to create account." },
          422,
        );
      }

      const { data: insertedUser, error: insertErr } = await adminClient
        .from("users")
        .insert({
          auth_user_id: createdAuth.user.id,
          name,
          email,
          role,
          status: "active",
        })
        .select("*")
        .single();

      if (insertErr || !insertedUser) {
        await adminClient.auth.admin.deleteUser(createdAuth.user.id);
        return jsonResponse({ message: "Unable to create user profile." }, 500);
      }

      await sendWelcomeEmailSafe(email, name, role);

      const { data: signInData, error: signInErr } =
        await anonClient.auth.signInWithPassword({ email, password });

      if (signInErr || !signInData.session) {
        return jsonResponse(
          { message: "Account created, please sign in." },
          201,
        );
      }

      return jsonResponse(
        {
          token: signInData.session.access_token,
          refresh_token: signInData.session.refresh_token,
          user: formatUser(insertedUser as AppUserRow),
        },
        201,
      );
    }

    if (method === "POST" && path === "/login") {
      const { fields } = await parseRequestBody(req);
      const email = String(fields.email ?? "").trim().toLowerCase();
      const password = String(fields.password ?? "");

      if (!email || !password) {
        return jsonResponse({ message: "Incorrect email or password." }, 401);
      }

      const { data: appUser } = await adminClient
        .from("users")
        .select("*")
        .ilike("email", email)
        .maybeSingle();

      if (!appUser || (appUser as AppUserRow).status !== "active") {
        return jsonResponse({ message: "Incorrect email or password." }, 401);
      }

      const { data: signInData, error: signInErr } =
        await anonClient.auth.signInWithPassword({ email, password });

      if (signInErr || !signInData.session) {
        return jsonResponse({ message: "Incorrect email or password." }, 401);
      }

      const meta = await getAuthUserMeta((appUser as AppUserRow).auth_user_id);
      return jsonResponse({
        token: signInData.session.access_token,
        refresh_token: signInData.session.refresh_token,
        user: formatUser(appUser as AppUserRow, meta),
      });
    }

    if (method === "POST" && path === "/refresh") {
      const { fields } = await parseRequestBody(req);
      const refreshToken = String(fields.refresh_token ?? "").trim();
      if (!refreshToken) {
        return jsonResponse({ message: "Unauthenticated." }, 401);
      }
      const { data: refreshed, error: refErr } =
        await anonClient.auth.refreshSession({ refresh_token: refreshToken });
      if (refErr || !refreshed.session || !refreshed.user) {
        return jsonResponse({ message: "Unauthenticated." }, 401);
      }
      const { data: appUser } = await adminClient
        .from("users")
        .select("*")
        .eq("auth_user_id", refreshed.user.id)
        .maybeSingle();
      if (!appUser || (appUser as AppUserRow).status !== "active") {
        return jsonResponse(
          { message: "Your account has been suspended." },
          403,
        );
      }
      const meta = await getAuthUserMeta((appUser as AppUserRow).auth_user_id);
      return jsonResponse({
        token: refreshed.session.access_token,
        refresh_token: refreshed.session.refresh_token,
        user: formatUser(appUser as AppUserRow, meta),
      });
    }

    if (method === "POST" && path === "/auth/google") {
      const { fields } = await parseRequestBody(req);
      const accessToken = String(fields.access_token ?? "").trim();
      const preferredRole = String(fields.role ?? "").trim().toLowerCase();

      if (!accessToken) {
        return jsonResponse({ message: "Missing Google access token." }, 422);
      }
      if (
        preferredRole &&
        preferredRole !== "donor" &&
        preferredRole !== "organization"
      ) {
        return validationErrorResponse({
          role: ["Please choose Donor or Organization."],
        });
      }

      const { data: authData, error: authErr } =
        await adminClient.auth.getUser(accessToken);
      if (authErr || !authData?.user) {
        return jsonResponse({ message: "Google sign-in could not be verified." }, 401);
      }

      const authUser = authData.user;
      const email = (authUser.email ?? "").trim().toLowerCase();
      const googleAvatar =
        String(
          authUser.user_metadata?.avatar_url ??
            authUser.user_metadata?.picture ??
            "",
        ).trim() || null;
      const fallbackName = String(
        authUser.user_metadata?.full_name ??
          authUser.user_metadata?.name ??
          (email.includes("@") ? email.split("@")[0] : "GivePoint User"),
      ).trim();

      let { data: appUser } = await adminClient
        .from("users")
        .select("*")
        .eq("auth_user_id", authUser.id)
        .maybeSingle();

      if (!appUser && email) {
        const byEmail = await adminClient
          .from("users")
          .select("*")
          .ilike("email", email)
          .maybeSingle();
        if (byEmail.data) {
          appUser = byEmail.data;
        }
      }

      if (appUser) {
        let typed = appUser as AppUserRow;
        if (typed.status !== "active") {
          return jsonResponse(
            { message: "Your account has been suspended." },
            403,
          );
        }
        if (!typed.avatar_url && googleAvatar) {
          const { data: synced } = await adminClient
            .from("users")
            .update({ avatar_url: googleAvatar })
            .eq("id", typed.id)
            .select("*")
            .maybeSingle();
          if (synced) typed = synced as AppUserRow;
        }
        const meta = await getAuthUserMeta(authUser.id);
        return jsonResponse({
          needs_role: false,
          token: accessToken,
          user: formatUser(typed, meta),
        });
      }

      // First-time Google user: if caller explicitly passed a valid non-admin role, complete immediately
      if (preferredRole === "donor" || preferredRole === "organization") {
        const { data: inserted, error: insErr } = await adminClient
          .from("users")
          .insert({
            auth_user_id: authUser.id,
            name: fallbackName || "GivePoint User",
            email,
            role: preferredRole,
            status: "active",
            avatar_url: googleAvatar,
          })
          .select("*")
          .single();

        if (insErr || !inserted) {
          return jsonResponse({ message: "Unable to create user profile." }, 500);
        }

        await sendWelcomeEmailSafe(email, fallbackName || "GivePoint User", preferredRole);

        const meta = await getAuthUserMeta(authUser.id);
        return jsonResponse(
          {
            needs_role: false,
            token: accessToken,
            user: formatUser(inserted as AppUserRow, meta),
          },
          201,
        );
      }

      // Otherwise prompt the user to select Donor or Organization before entering
      return jsonResponse({
        needs_role: true,
        email,
        name: fallbackName,
        avatar_url: googleAvatar,
      });
    }

    if (method === "POST" && path === "/auth/google/complete") {
      const { fields } = await parseRequestBody(req);
      const accessToken = String(fields.access_token ?? "").trim();
      const role = String(fields.role ?? "").trim().toLowerCase();
      const customName = String(fields.name ?? "").trim();

      if (!accessToken) {
        return jsonResponse({ message: "Missing Google access token." }, 422);
      }
      if (role !== "donor" && role !== "organization") {
        return validationErrorResponse({
          role: ["Please choose Donor or Organization."],
        });
      }

      const { data: authData, error: authErr } =
        await adminClient.auth.getUser(accessToken);
      if (authErr || !authData?.user) {
        return jsonResponse({ message: "Google sign-in could not be verified." }, 401);
      }

      const authUser = authData.user;
      const email = (authUser.email ?? "").trim().toLowerCase();
      const googleAvatar =
        String(
          authUser.user_metadata?.avatar_url ??
            authUser.user_metadata?.picture ??
            "",
        ).trim() || null;
      const resolvedName =
        customName ||
        String(
          authUser.user_metadata?.full_name ??
            authUser.user_metadata?.name ??
            (email.includes("@") ? email.split("@")[0] : "GivePoint User"),
        ).trim();

      let { data: existing } = await adminClient
        .from("users")
        .select("*")
        .eq("auth_user_id", authUser.id)
        .maybeSingle();

      if (!existing && email) {
        const byEmail = await adminClient
          .from("users")
          .select("*")
          .ilike("email", email)
          .maybeSingle();
        if (byEmail.data) {
          existing = byEmail.data;
        }
      }

      if (existing) {
        let typed = existing as AppUserRow;
        if (typed.status !== "active") {
          return jsonResponse(
            { message: "Your account has been suspended." },
            403,
          );
        }
        if (!typed.avatar_url && googleAvatar) {
          const { data: synced } = await adminClient
            .from("users")
            .update({ avatar_url: googleAvatar })
            .eq("id", typed.id)
            .select("*")
            .maybeSingle();
          if (synced) typed = synced as AppUserRow;
        }
        const meta = await getAuthUserMeta(authUser.id);
        return jsonResponse({
          token: accessToken,
          user: formatUser(typed, meta),
        });
      }

      const { data: inserted, error: insErr } = await adminClient
        .from("users")
        .insert({
          auth_user_id: authUser.id,
          name: resolvedName,
          email,
          role,
          status: "active",
          avatar_url: googleAvatar,
        })
        .select("*")
        .single();

      if (insErr || !inserted) {
        return jsonResponse({ message: "Unable to create user profile." }, 500);
      }

      await sendWelcomeEmailSafe(email, resolvedName, role);

      const meta = await getAuthUserMeta(authUser.id);
      return jsonResponse(
        {
          token: accessToken,
          user: formatUser(inserted as AppUserRow, meta),
        },
        201,
      );
    }

    if (method === "POST" && path === "/logout") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      try {
        await adminClient.auth.admin.signOut(auth.token!, "local");
      } catch {
        // Ignore revoke error if already expired
      }
      return jsonResponse({ message: "Signed out." });
    }

    if (method === "GET" && path === "/me") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const meta = await getAuthUserMeta(auth.user!.auth_user_id);
      let current = auth.user!;
      if (!current.avatar_url && meta.googleAvatar) {
        const { data: synced } = await adminClient
          .from("users")
          .update({ avatar_url: meta.googleAvatar })
          .eq("id", current.id)
          .select("*")
          .maybeSingle();
        if (synced) current = synced as AppUserRow;
      }
      return jsonResponse({ user: formatUser(current, meta) });
    }

    if ((method === "PUT" || method === "POST") && path === "/me/profile") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;

      const { fields, avatarFile } = await parseRequestBody(req);
      const name = String(fields.name ?? auth.user!.name).trim();
      const useGoogleAvatar =
        String(fields.use_google_avatar ?? "").toLowerCase() === "true";
      const removeAvatar =
        String(fields.remove_avatar ?? "").toLowerCase() === "true";

      const errors: Record<string, string[]> = {};
      if (!name) {
        errors.name = ["Full name is required."];
      }
      if (avatarFile) {
        const ext = avatarFile.name.includes(".")
          ? avatarFile.name.split(".").pop()?.toLowerCase() ?? ""
          : "";
        const mime = (avatarFile.type || "").toLowerCase();
        const hasValidExt = ALLOWED_AVATAR_EXTS.has(ext);
        const hasGenericOrEmptyMime =
          mime === "" || mime === "application/octet-stream";
        const hasValidMime = ALLOWED_AVATAR_MIMES.has(mime);
        if (!hasValidExt || (!hasGenericOrEmptyMime && !hasValidMime)) {
          errors.avatar = ["Profile picture must be a JPG, PNG, or WEBP image."];
        }
        if (avatarFile.size > MAX_AVATAR_BYTES) {
          errors.avatar = ["Profile picture must be 3 MB or smaller."];
        }
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      const meta = await getAuthUserMeta(auth.user!.auth_user_id);
      let nextAvatarUrl: string | null = auth.user!.avatar_url ?? null;

      if (avatarFile) {
        nextAvatarUrl = await uploadAvatar(auth.user!.auth_user_id, avatarFile);
      } else if (useGoogleAvatar) {
        nextAvatarUrl = meta.googleAvatar;
      } else if (removeAvatar) {
        nextAvatarUrl = null;
      }

      const { data: updated, error: updateErr } = await adminClient
        .from("users")
        .update({ name, avatar_url: nextAvatarUrl })
        .eq("id", auth.user!.id)
        .select("*")
        .single();

      if (updateErr || !updated) {
        return jsonResponse({ message: "Unable to update profile." }, 500);
      }

      await adminClient.auth.admin.updateUserById(auth.user!.auth_user_id, {
        user_metadata: { name },
      });

      return jsonResponse({
        message: "Profile updated.",
        user: formatUser(updated as AppUserRow, meta),
      });
    }

    if ((method === "PUT" || method === "POST") && path === "/me/password") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;

      const { fields } = await parseRequestBody(req);
      const currentPassword = String(fields.current_password ?? "");
      const newPassword = String(fields.new_password ?? "");
      const confirmPassword = String(fields.new_password_confirmation ?? "");

      const errors: Record<string, string[]> = {};
      const meta = await getAuthUserMeta(auth.user!.auth_user_id);

      if (!meta.isGoogleOnly && !currentPassword) {
        errors.current_password = ["Current password is required."];
      }
      if (newPassword.length < 8) {
        errors.new_password = ["New password must be at least 8 characters."];
      } else if (newPassword !== confirmPassword) {
        errors.new_password_confirmation = ["Passwords do not match."];
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      if (!meta.isGoogleOnly || currentPassword.length > 0) {
        const { error: verifyErr } = await anonClient.auth.signInWithPassword({
          email: auth.user!.email,
          password: currentPassword,
        });
        if (verifyErr) {
          return validationErrorResponse({
            current_password: ["Current password is incorrect."],
          });
        }
      }

      const { error: pwErr } = await adminClient.auth.admin.updateUserById(
        auth.user!.auth_user_id,
        { password: newPassword },
      );

      if (pwErr) {
        return jsonResponse(
          { message: pwErr.message || "Unable to update password." },
          422,
        );
      }

      return jsonResponse({ message: "Password updated successfully." });
    }

    if (method === "GET" && path === "/map/centers") {
      const auth = await authenticateRequest(req, [
        "donor",
        "organization",
        "admin",
      ]);
      if (auth.errorResponse) return auth.errorResponse;

      const { data } = await adminClient
        .from("centers")
        .select(CENTER_SELECT)
        .eq("registration_status", "approved")
        .eq("is_active", true)
        .is("deleted_at", null)
        .order("name", { ascending: true });

      return jsonResponse({
        data: ((data ?? []) as CenterRow[]).map((c) => formatCenter(c)),
      });
    }

    if (method === "GET" && path === "/item-categories") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const { data } = await adminClient
        .from("item_categories")
        .select("id, name, slug")
        .order("id", { ascending: true });
      return jsonResponse({
        data: (data ?? []).map((c) => ({ id: Number(c.id), name: c.name })),
      });
    }

    // ==================== NOTIFICATIONS ====================
    if (method === "GET" && path === "/notifications") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const { data } = await adminClient
        .from("notifications")
        .select("*")
        .eq("user_id", auth.user!.id)
        .order("created_at", { ascending: false });

      const rows = (data ?? []).map((n) => ({
        id: Number(n.id),
        user_id: Number(n.user_id),
        center_id: n.center_id ? Number(n.center_id) : null,
        conversation_id: n.conversation_id ? Number(n.conversation_id) : null,
        type: n.type,
        title: n.title,
        message: n.message,
        read_at: n.read_at,
        created_at: n.created_at,
      }));
      const unreadCount = rows.filter((n) => !n.read_at).length;
      return jsonResponse({ data: rows, meta: { unread_count: unreadCount } });
    }

    const notifReadMatch = path.match(/^\/notifications\/(\d+)\/read$/);
    if (method === "POST" && notifReadMatch) {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const notifId = Number(notifReadMatch[1]);
      const { data: existing } = await adminClient
        .from("notifications")
        .select("*")
        .eq("id", notifId)
        .eq("user_id", auth.user!.id)
        .maybeSingle();

      if (!existing) {
        return jsonResponse({ message: "Notification not found." }, 404);
      }

      const readAt = existing.read_at ?? new Date().toISOString();
      const { data: updated } = await adminClient
        .from("notifications")
        .update({ read_at: readAt })
        .eq("id", notifId)
        .select("*")
        .single();

      return jsonResponse({
        data: {
          id: Number(updated.id),
          user_id: Number(updated.user_id),
          center_id: updated.center_id ? Number(updated.center_id) : null,
          conversation_id: updated.conversation_id ? Number(updated.conversation_id) : null,
          type: updated.type,
          title: updated.title,
          message: updated.message,
          read_at: updated.read_at,
          created_at: updated.created_at,
        },
      });
    }

    // ==================== DONOR CENTERS ====================
    if (method === "GET" && path === "/centers") {
      const auth = await authenticateRequest(req, ["donor"]);
      if (auth.errorResponse) return auth.errorResponse;

      const latParam = url.searchParams.get("lat");
      const lngParam = url.searchParams.get("lng");
      const radiusParam = url.searchParams.get("radius");
      const parsedLat = latParam !== null && latParam !== "" ? Number(latParam) : NaN;
      const parsedLng = lngParam !== null && lngParam !== "" ? Number(lngParam) : NaN;
      const parsedRadius =
        radiusParam !== null && radiusParam !== "" ? Number(radiusParam) : NaN;
      const lat =
        Number.isFinite(parsedLat) && parsedLat >= -90 && parsedLat <= 90
          ? parsedLat
          : 7.0731;
      const lng =
        Number.isFinite(parsedLng) && parsedLng >= -180 && parsedLng <= 180
          ? parsedLng
          : 125.6128;
      const radius = Number.isFinite(parsedRadius)
        ? Math.min(Math.max(parsedRadius, 0.5), 100)
        : 10.0;
      const keyword = (url.searchParams.get("q") ?? "").trim().toLowerCase();
      const parsedPage = Number(url.searchParams.get("page") ?? 1);
      const parsedPerPage = Number(url.searchParams.get("per_page") ?? 20);
      const page = Number.isFinite(parsedPage) ? Math.max(Math.trunc(parsedPage), 1) : 1;
      const perPage = Number.isFinite(parsedPerPage)
        ? Math.min(Math.max(Math.trunc(parsedPerPage), 1), 50)
        : 20;

      const categoryIds = [
        ...url.searchParams.getAll("categories[]"),
        ...url.searchParams.getAll("categories"),
      ]
        .flatMap((v) => v.split(","))
        .map((v) => Number(v))
        .filter((n) => Number.isInteger(n) && n > 0);

      const latDelta = radius / 111.045;
      const lngDelta =
        radius / Math.max(111.045 * Math.cos((lat * Math.PI) / 180), 1.0);

      const { data: candidates } = await adminClient
        .from("centers")
        .select(CENTER_SELECT)
        .eq("registration_status", "approved")
        .eq("is_active", true)
        .is("deleted_at", null)
        .gte("latitude", lat - latDelta)
        .lte("latitude", lat + latDelta)
        .gte("longitude", lng - lngDelta)
        .lte("longitude", lng + lngDelta);

      const { data: savedRows } = await adminClient
        .from("saved_centers")
        .select("center_id")
        .eq("user_id", auth.user!.id);
      const savedSet = new Set(
        (savedRows ?? []).map((r) => Number(r.center_id)),
      );

      const filtered = ((candidates ?? []) as CenterRow[])
        .filter((c) => {
          if (keyword) {
            const hay = `${c.name} ${c.organization_name} ${c.address} ${c.barangay} ${c.city}`.toLowerCase();
            if (!hay.includes(keyword)) return false;
          }
          if (categoryIds.length > 0) {
            const cIds = extractCategories(c).map((cat) => cat.id);
            if (!categoryIds.some((id) => cIds.includes(id))) return false;
          }
          return true;
        })
        .map((c) => ({
          center: c,
          distance: distanceKm(lat, lng, Number(c.latitude), Number(c.longitude)),
        }))
        .filter((item) => item.distance <= radius)
        .sort((a, b) => a.distance - b.distance);

      const total = filtered.length;
      const lastPage = Math.max(Math.ceil(total / perPage), 1);
      const paged = filtered.slice((page - 1) * perPage, page * perPage);

      return jsonResponse({
        data: paged.map((item) =>
          formatCenter(item.center, {
            distance: item.distance,
            isSaved: savedSet.has(Number(item.center.id)),
          }),
        ),
        meta: {
          current_page: page,
          per_page: perPage,
          total,
          last_page: lastPage,
          radius_km: radius,
          lat,
          lng,
        },
      });
    }

    const donorCenterMatch = path.match(/^\/centers\/(\d+)$/);
    if (method === "GET" && donorCenterMatch) {
      const auth = await authenticateRequest(req, ["donor"]);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(donorCenterMatch[1]);
      const center = await fetchCenterById(centerId);
      if (
        !center ||
        center.registration_status !== "approved" ||
        !center.is_active
      ) {
        return jsonResponse(
          { message: "This donation center is no longer available." },
          404,
        );
      }

      const latParam = url.searchParams.get("lat");
      const lngParam = url.searchParams.get("lng");
      const pLat = latParam !== null && latParam !== "" ? Number(latParam) : NaN;
      const pLng = lngParam !== null && lngParam !== "" ? Number(lngParam) : NaN;
      const dist =
        Number.isFinite(pLat) && Number.isFinite(pLng)
          ? distanceKm(
              pLat,
              pLng,
              Number(center.latitude),
              Number(center.longitude),
            )
          : null;

      const { data: savedRow } = await adminClient
        .from("saved_centers")
        .select("center_id")
        .eq("user_id", auth.user!.id)
        .eq("center_id", centerId)
        .maybeSingle();

      return jsonResponse({
        data: formatCenter(center, {
          distance: dist,
          isSaved: Boolean(savedRow),
        }),
      });
    }

    // ==================== SAVED CENTERS ====================
    if (method === "GET" && path === "/saved-centers") {
      const auth = await authenticateRequest(req, ["donor"]);
      if (auth.errorResponse) return auth.errorResponse;

      const latParam = url.searchParams.get("lat");
      const lngParam = url.searchParams.get("lng");
      const pLat = latParam !== null && latParam !== "" ? Number(latParam) : NaN;
      const pLng = lngParam !== null && lngParam !== "" ? Number(lngParam) : NaN;
      const hasCoords = Number.isFinite(pLat) && Number.isFinite(pLng);

      const { data: saved } = await adminClient
        .from("saved_centers")
        .select(`created_at, centers(${CENTER_SELECT})`)
        .eq("user_id", auth.user!.id)
        .order("created_at", { ascending: false });

      const items = (saved ?? [])
        .map((row) => row.centers as unknown as CenterRow | null)
        .filter(
          (c): c is CenterRow =>
            c !== null &&
            c.deleted_at === null &&
            c.registration_status === "approved" &&
            c.is_active === true,
        )
        .map((c) => ({
          center: c,
          distance: hasCoords
            ? distanceKm(
                pLat,
                pLng,
                Number(c.latitude),
                Number(c.longitude),
              )
            : null,
        }));

      if (hasCoords) {
        items.sort((a, b) => (a.distance ?? 0) - (b.distance ?? 0));
      }

      return jsonResponse({
        data: items.map((item) =>
          formatCenter(item.center, {
            distance: item.distance,
            isSaved: true,
          }),
        ),
      });
    }

    const savedCenterMatch = path.match(/^\/saved-centers\/(\d+)$/);
    if (savedCenterMatch && (method === "POST" || method === "DELETE")) {
      const auth = await authenticateRequest(req, ["donor"]);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(savedCenterMatch[1]);

      if (method === "POST") {
        const center = await fetchCenterById(centerId);
        if (
          !center ||
          center.registration_status !== "approved" ||
          !center.is_active
        ) {
          return jsonResponse(
            { message: "This donation center is no longer available." },
            404,
          );
        }

        const { data: existing } = await adminClient
          .from("saved_centers")
          .select("center_id")
          .eq("user_id", auth.user!.id)
          .eq("center_id", centerId)
          .maybeSingle();

        if (existing) {
          return jsonResponse(
            { message: "This center is already in your saved list." },
            409,
          );
        }

        await adminClient.from("saved_centers").insert({
          user_id: auth.user!.id,
          center_id: centerId,
        });

        return jsonResponse(
          {
            message: "Center saved.",
            data: formatCenter(center, { isSaved: true }),
          },
          201,
        );
      }

      await adminClient
        .from("saved_centers")
        .delete()
        .eq("user_id", auth.user!.id)
        .eq("center_id", centerId);

      return jsonResponse({ message: "Center removed from saved list." });
    }

    // ==================== ORGANIZATION CENTERS ====================
    if (method === "GET" && path === "/org/centers") {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;

      const { data } = await adminClient
        .from("centers")
        .select(CENTER_SELECT)
        .eq("owner_id", auth.user!.id)
        .is("deleted_at", null)
        .order("created_at", { ascending: false });

      return jsonResponse({
        data: ((data ?? []) as CenterRow[]).map((c) =>
          formatCenter(c, { includeModeration: true }),
        ),
      });
    }

    if (method === "POST" && path === "/org/centers") {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;

      // Enforce organization subscription center limit
      const currentPlan = effectiveSubscriptionPlan(auth.user!);
      const maxAllowed = maxCentersForPlan(currentPlan);
      const { count: existingCentersCount } = await adminClient
        .from("centers")
        .select("id", { count: "exact", head: true })
        .eq("owner_id", auth.user!.id)
        .is("deleted_at", null)
        .neq("registration_status", "rejected");

      const usedSlots = existingCentersCount ?? 0;
      if (usedSlots >= maxAllowed) {
        const upgradeMsg =
          currentPlan === "free"
            ? "Your Free plan includes 1 donation center. Upgrade to Partner Plus (₱499/mo) or Organization Pro (₱999/mo) to add more centers and remove ads."
            : "Your Partner Plus plan includes up to 5 donation centers. Upgrade to Organization Pro (₱999/mo) for unlimited centers.";
        return jsonResponse(
          {
            message: upgradeMsg,
            code: "subscription_required",
            current_plan: currentPlan,
            max_centers: maxAllowed,
            current_centers: usedSlots,
          },
          402,
        );
      }

      const { fields, proofFile, coverPhotoFile } = await parseRequestBody(req);
      const result = await validateCenterInput(fields, proofFile, true, null);
      if (!result.values) {
        return validationErrorResponse(result.errors);
      }

      let coverPhotoUrl: string | null = null;
      if (coverPhotoFile) {
        try {
          coverPhotoUrl = await uploadCenterCoverPhoto(
            auth.user!.auth_user_id,
            coverPhotoFile,
          );
        } catch (coverErr) {
          return validationErrorResponse({
            cover_photo: [
              coverErr instanceof Error
                ? coverErr.message
                : "Invalid cover photo.",
            ],
          });
        }
      }

      const uploaded = await uploadProof(auth.user!.auth_user_id, proofFile!);
      const v = result.values;

      const { data: inserted, error: insErr } = await adminClient
        .from("centers")
        .insert({
          owner_id: auth.user!.id,
          name: v.name,
          organization_name: v.organization_name,
          address: v.address,
          barangay: v.barangay,
          city: v.city,
          latitude: v.latitude,
          longitude: v.longitude,
          contact_number: v.contact_number,
          operating_days: v.operating_days,
          opens_at: v.opens_at,
          closes_at: v.closes_at,
          needs_note: v.needs_note,
          cover_photo_url: coverPhotoUrl,
          registration_status: "pending",
          rejection_reason: null,
          is_active: true,
          proof_file_path: uploaded.path,
          proof_original_name: uploaded.originalName,
        })
        .select("id")
        .single();

      if (insErr || !inserted) {
        await adminClient.storage.from("proofs").remove([uploaded.path]);
        return jsonResponse({ message: "Unable to submit center." }, 500);
      }

      await syncCategories(Number(inserted.id), v.categories, v.urgent_categories);

      await adminClient.from("notifications").insert({
        user_id: auth.user!.id,
        center_id: Number(inserted.id),
        type: "registration_submitted",
        title: "Registration received",
        message: `${v.name} is pending review. We'll let you know when there's a decision.`,
      });

      const full = await fetchCenterById(Number(inserted.id));
      return jsonResponse(
        {
          message: "Center submitted for review.",
          data: formatCenter(full!, { includeModeration: true }),
        },
        201,
      );
    }

    const orgCenterMatch = path.match(/^\/org\/centers\/(\d+)$/);
    if (orgCenterMatch && (method === "PUT" || method === "POST")) {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(orgCenterMatch[1]);
      const center = await fetchCenterById(centerId);
      if (!center) {
        return jsonResponse({ message: "Center not found." }, 404);
      }
      if (Number(center.owner_id) !== Number(auth.user!.id)) {
        return jsonResponse(
          { message: "Forbidden. You can only manage your own centers." },
          403,
        );
      }

      const { fields, proofFile, coverPhotoFile } = await parseRequestBody(req);
      const result = await validateCenterInput(fields, proofFile, false, centerId);
      if (!result.values) {
        return validationErrorResponse(result.errors);
      }

      let coverPhotoUrl = center.cover_photo_url ?? null;
      if (String(fields.remove_cover_photo ?? "") === "true") {
        coverPhotoUrl = null;
      }
      if (coverPhotoFile) {
        try {
          coverPhotoUrl = await uploadCenterCoverPhoto(
            auth.user!.auth_user_id,
            coverPhotoFile,
          );
        } catch (coverErr) {
          return validationErrorResponse({
            cover_photo: [
              coverErr instanceof Error
                ? coverErr.message
                : "Invalid cover photo.",
            ],
          });
        }
      }

      let proofPath = center.proof_file_path;
      let proofName = center.proof_original_name;
      if (proofFile) {
        const uploaded = await uploadProof(auth.user!.auth_user_id, proofFile);
        if (proofPath && proofPath !== "sample/sample_sec_certificate.pdf") {
          await adminClient.storage.from("proofs").remove([proofPath]);
        }
        proofPath = uploaded.path;
        proofName = uploaded.originalName;
      }

      const wasRejected = center.registration_status === "rejected";
      const v = result.values;
      const updatePatch: Record<string, unknown> = {
        name: v.name,
        organization_name: v.organization_name,
        address: v.address,
        barangay: v.barangay,
        city: v.city,
        latitude: v.latitude,
        longitude: v.longitude,
        contact_number: v.contact_number,
        operating_days: v.operating_days,
        opens_at: v.opens_at,
        closes_at: v.closes_at,
        needs_note: v.needs_note,
        cover_photo_url: coverPhotoUrl,
        proof_file_path: proofPath,
        proof_original_name: proofName,
      };
      if (wasRejected) {
        updatePatch.registration_status = "pending";
        updatePatch.rejection_reason = null;
        updatePatch.reviewed_by = null;
        updatePatch.reviewed_at = null;
      }

      const { error: updateErr } = await adminClient
        .from("centers")
        .update(updatePatch)
        .eq("id", centerId);
      if (updateErr) {
        return jsonResponse({ message: "Unable to update center." }, 500);
      }
      await syncCategories(centerId, v.categories, v.urgent_categories);

      if (wasRejected) {
        await adminClient.from("notifications").insert({
          user_id: auth.user!.id,
          center_id: centerId,
          type: "registration_submitted",
          title: "Registration resubmitted",
          message: `${v.name} was updated and resubmitted for review.`,
        });
      }

      const updated = await fetchCenterById(centerId);
      return jsonResponse({
        message: wasRejected
          ? "Center resubmitted for review."
          : "Center information updated.",
        data: formatCenter(updated!, { includeModeration: true }),
      });
    }

    const orgDeactivateMatch = path.match(/^\/org\/centers\/(\d+)\/deactivate$/);
    if (method === "POST" && orgDeactivateMatch) {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(orgDeactivateMatch[1]);
      const center = await fetchCenterById(centerId);
      if (!center) {
        return jsonResponse({ message: "Center not found." }, 404);
      }
      if (Number(center.owner_id) !== Number(auth.user!.id)) {
        return jsonResponse(
          { message: "Forbidden. You can only manage your own centers." },
          403,
        );
      }
      await adminClient
        .from("centers")
        .update({ is_active: false })
        .eq("id", centerId);

      const updated = await fetchCenterById(centerId);
      return jsonResponse({
        message: "Center deactivated.",
        data: formatCenter(updated!, { includeModeration: true }),
      });
    }

    const orgProofMatch = path.match(/^\/org\/centers\/(\d+)\/proof$/);
    if (method === "GET" && orgProofMatch) {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(orgProofMatch[1]);
      const center = await fetchCenterById(centerId);
      if (!center) {
        return jsonResponse({ message: "Center not found." }, 404);
      }
      if (Number(center.owner_id) !== Number(auth.user!.id)) {
        return jsonResponse(
          { message: "Forbidden. You can only view proofs for your own centers." },
          403,
        );
      }
      return await streamProofResponse(center);
    }

    // ==================== ADMIN ROUTES ====================
    if (method === "GET" && path === "/admin/overview") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;

      const [pendingRes, listingsRes, usersRes, complaintsRes] = await Promise.all([
        adminClient
          .from("centers")
          .select("id", { count: "exact", head: true })
          .eq("registration_status", "pending")
          .is("deleted_at", null),
        adminClient
          .from("centers")
          .select("id", { count: "exact", head: true })
          .is("deleted_at", null),
        adminClient.from("users").select("id", { count: "exact", head: true }),
        adminClient
          .from("center_reviews")
          .select("id", { count: "exact", head: true })
          .eq("kind", "complaint")
          .eq("status", "open"),
      ]);

      return jsonResponse({
        data: {
          pending_registrations: pendingRes.count ?? 0,
          total_listings: listingsRes.count ?? 0,
          total_users: usersRes.count ?? 0,
          open_complaints: complaintsRes.count ?? 0,
        },
      });
    }

    if (method === "GET" && path === "/admin/registrations") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;

      const status = (url.searchParams.get("status") ?? "pending").toLowerCase();
      const search = (url.searchParams.get("q") ?? "").trim().toLowerCase();

      let q = adminClient
        .from("centers")
        .select(CENTER_SELECT)
        .is("deleted_at", null)
        .order("created_at", { ascending: false });

      if (["pending", "approved", "rejected"].includes(status)) {
        q = q.eq("registration_status", status);
      }

      const { data } = await q;
      const filtered = ((data ?? []) as CenterRow[]).filter((c) => {
        if (!search) return true;
        const hay = `${c.name} ${c.organization_name} ${c.barangay} ${c.city}`.toLowerCase();
        return hay.includes(search);
      });

      const formatted = await Promise.all(
        filtered.map(async (c) => ({
          ...formatCenter(c, { includeModeration: true }),
          verification: await verifyRegistration(c),
        })),
      );

      return jsonResponse({ data: formatted });
    }

    const adminRegShowMatch = path.match(/^\/admin\/registrations\/(\d+)$/);
    if (method === "GET" && adminRegShowMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(adminRegShowMatch[1]);
      const center = await fetchCenterById(id);
      if (!center) {
        return jsonResponse({ message: "Registration not found." }, 404);
      }
      return jsonResponse({
        data: {
          ...formatCenter(center, { includeModeration: true }),
          verification: await verifyRegistration(center),
        },
      });
    }

    const adminRegProofMatch = path.match(/^\/admin\/registrations\/(\d+)\/proof$/);
    if (method === "GET" && adminRegProofMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(adminRegProofMatch[1]);
      const center = await fetchCenterById(id, true);
      if (!center) {
        return jsonResponse({ message: "Proof document not found." }, 404);
      }
      return await streamProofResponse(center);
    }

    const adminRegApproveMatch = path.match(
      /^\/admin\/registrations\/(\d+)\/approve$/,
    );
    if (method === "POST" && adminRegApproveMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(adminRegApproveMatch[1]);
      const center = await fetchCenterById(id);
      if (!center) {
        return jsonResponse({ message: "Registration not found." }, 404);
      }
      if (center.registration_status !== "pending") {
        return jsonResponse(
          { message: "This registration has already been reviewed." },
          422,
        );
      }

      await adminClient
        .from("centers")
        .update({
          registration_status: "approved",
          rejection_reason: null,
          is_active: true,
          reviewed_by: auth.user!.id,
          reviewed_at: new Date().toISOString(),
        })
        .eq("id", id);

      await adminClient.from("notifications").insert({
        user_id: center.owner_id,
        center_id: center.id,
        type: "registration_approved",
        title: "You're on the map!",
        message: `${center.name} was approved. Donors can now find your center.`,
      });

      const updated = (await fetchCenterById(id))!;
      return jsonResponse({
        message: "Registration approved.",
        data: {
          ...formatCenter(updated, { includeModeration: true }),
          verification: await verifyRegistration(updated),
        },
      });
    }

    const adminRegRejectMatch = path.match(
      /^\/admin\/registrations\/(\d+)\/reject$/,
    );
    if (method === "POST" && adminRegRejectMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(adminRegRejectMatch[1]);
      const center = await fetchCenterById(id);
      if (!center) {
        return jsonResponse({ message: "Registration not found." }, 404);
      }
      if (center.registration_status !== "pending") {
        return jsonResponse(
          { message: "This registration has already been reviewed." },
          422,
        );
      }

      const { fields } = await parseRequestBody(req);
      const reason = String(fields.reason ?? "").trim();
      if (!reason) {
        return validationErrorResponse({
          reason: ["Please enter a reason for rejection."],
        });
      }

      await adminClient
        .from("centers")
        .update({
          registration_status: "rejected",
          rejection_reason: reason,
          reviewed_by: auth.user!.id,
          reviewed_at: new Date().toISOString(),
        })
        .eq("id", id);

      await adminClient.from("notifications").insert({
        user_id: center.owner_id,
        center_id: center.id,
        type: "registration_rejected",
        title: "Your registration needs an update",
        message: `${center.name} was rejected: ${reason}`,
      });

      const updated = (await fetchCenterById(id))!;
      return jsonResponse({
        message: "Registration rejected.",
        data: {
          ...formatCenter(updated, { includeModeration: true }),
          verification: await verifyRegistration(updated),
        },
      });
    }

    // Admin Listings
    if (method === "GET" && path === "/admin/listings") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const status = (url.searchParams.get("status") ?? "all").toLowerCase();
      const search = (url.searchParams.get("q") ?? "").trim().toLowerCase();

      let q = adminClient
        .from("centers")
        .select(CENTER_SELECT)
        .is("deleted_at", null)
        .order("created_at", { ascending: false });

      if (status === "inactive") {
        q = q.eq("is_active", false);
      } else if (status === "approved") {
        q = q.eq("registration_status", "approved").eq("is_active", true);
      } else if (status === "pending" || status === "rejected") {
        q = q.eq("registration_status", status);
      }

      const { data } = await q;
      const filtered = ((data ?? []) as CenterRow[]).filter((c) => {
        if (!search) return true;
        const hay = `${c.name} ${c.organization_name} ${c.address} ${c.barangay} ${c.city}`.toLowerCase();
        return hay.includes(search);
      });

      return jsonResponse({
        data: filtered.map((c) => formatCenter(c, { includeModeration: true })),
      });
    }

    const adminListingMatch = path.match(/^\/admin\/listings\/(\d+)$/);
    if (adminListingMatch && (method === "PUT" || method === "DELETE")) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(adminListingMatch[1]);
      const center = await fetchCenterById(id);
      if (!center) {
        return jsonResponse({ message: "Listing not found." }, 404);
      }

      if (method === "DELETE") {
        await adminClient
          .from("centers")
          .update({ deleted_at: new Date().toISOString() })
          .eq("id", id);
        return jsonResponse({ message: "Listing removed." });
      }

      const { fields } = await parseRequestBody(req);
      const result = await validateCenterInput(fields, null, false, id);
      if (!result.values) {
        return validationErrorResponse(result.errors);
      }
      const v = result.values;
      await adminClient
        .from("centers")
        .update({
          name: v.name,
          organization_name: v.organization_name,
          address: v.address,
          barangay: v.barangay,
          city: v.city,
          latitude: v.latitude,
          longitude: v.longitude,
          contact_number: v.contact_number,
          operating_days: v.operating_days,
          opens_at: v.opens_at,
          closes_at: v.closes_at,
          needs_note: v.needs_note ?? center.needs_note ?? null,
        })
        .eq("id", id);
      const keepUrgent =
        fields.urgent_categories !== undefined
          ? v.urgent_categories
          : extractCategories(center)
              .filter((c) => c.is_urgent && v.categories.includes(c.id))
              .map((c) => c.id);
      await syncCategories(id, v.categories, keepUrgent);

      const updated = (await fetchCenterById(id))!;
      return jsonResponse({
        message: "Listing updated.",
        data: formatCenter(updated, { includeModeration: true }),
      });
    }

    // Admin Users
    if (method === "GET" && path === "/admin/users") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const role = (url.searchParams.get("role") ?? "all").toLowerCase();
      const search = (url.searchParams.get("q") ?? "").trim().toLowerCase();

      let q = adminClient.from("users").select("*").order("name", { ascending: true });
      if (["donor", "organization", "admin"].includes(role)) {
        q = q.eq("role", role);
      }

      const { data } = await q;
      const filtered = ((data ?? []) as AppUserRow[]).filter((u) => {
        if (!search) return true;
        return `${u.name} ${u.email}`.toLowerCase().includes(search);
      });

      return jsonResponse({ data: filtered.map((u) => formatUser(u)) });
    }

    const adminUserActionMatch = path.match(
      /^\/admin\/users\/(\d+)\/(suspend|reactivate)$/,
    );
    if (method === "POST" && adminUserActionMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const targetId = Number(adminUserActionMatch[1]);
      const action = adminUserActionMatch[2];

      const { data: target } = await adminClient
        .from("users")
        .select("*")
        .eq("id", targetId)
        .maybeSingle();

      if (!target) {
        return jsonResponse({ message: "User not found." }, 404);
      }
      if (Number(target.id) === Number(auth.user!.id)) {
        return jsonResponse(
          { message: "You cannot change your own account." },
          422,
        );
      }

      const nextStatus = action === "suspend" ? "suspended" : "active";
      const banDuration = action === "suspend" ? "876000h" : "none";

      await adminClient.auth.admin.updateUserById(target.auth_user_id, {
        ban_duration: banDuration,
      });

      const { data: updated } = await adminClient
        .from("users")
        .update({ status: nextStatus })
        .eq("id", targetId)
        .select("*")
        .single();

      return jsonResponse({
        message: action === "suspend" ? "Account suspended." : "Account reactivated.",
        data: formatUser(updated as AppUserRow),
      });
    }

    const adminUserDeleteMatch = path.match(/^\/admin\/users\/(\d+)$/);
    if (method === "DELETE" && adminUserDeleteMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const targetId = Number(adminUserDeleteMatch[1]);

      const { data: target } = await adminClient
        .from("users")
        .select("*")
        .eq("id", targetId)
        .maybeSingle();

      if (!target) {
        return jsonResponse({ message: "User not found." }, 404);
      }
      if (Number(target.id) === Number(auth.user!.id)) {
        return jsonResponse(
          { message: "You cannot change your own account." },
          422,
        );
      }

      await adminClient.auth.admin.deleteUser(target.auth_user_id);
      await adminClient.from("users").delete().eq("id", targetId);

      return jsonResponse({ message: "Account deleted." });
    }

    // ==================== DONOR <-> ORGANIZATION CHAT ====================
    const CONVERSATION_SELECT =
      "*, center:centers(id, name, organization_name, barangay, city, contact_number), donor:users!conversations_donor_id_fkey(id, name, email, avatar_url), org:users!conversations_organization_id_fkey(id, name, email, avatar_url)";

    // deno-lint-ignore no-explicit-any
    function formatConversation(conv: any, viewerId: number) {
      const isDonor = Number(conv.donor_id) === viewerId;
      const counterpart = isDonor ? conv.org : conv.donor;
      return {
        id: Number(conv.id),
        center_id: Number(conv.center_id),
        center_name: conv.center?.name ?? "Donation Center",
        organization_name: conv.center?.organization_name ?? "",
        center_area: conv.center
          ? `${conv.center.barangay ?? ""}, ${conv.center.city ?? ""}`.replace(/^,\s*|,\s*$/g, "")
          : "",
        donor_id: Number(conv.donor_id),
        organization_id: Number(conv.organization_id),
        counterpart_name: counterpart?.name ?? (isDonor ? "Organization" : "Donor"),
        counterpart_email: counterpart?.email ?? "",
        counterpart_avatar_url: counterpart?.avatar_url ?? null,
        last_message_text: conv.last_message_text ?? "",
        last_message_at: conv.last_message_at,
        unread_count: isDonor
          ? Number(conv.donor_unread_count ?? 0)
          : Number(conv.org_unread_count ?? 0),
        created_at: conv.created_at,
      };
    }

    // deno-lint-ignore no-explicit-any
    function formatMessage(msg: any) {
      return {
        id: Number(msg.id),
        conversation_id: Number(msg.conversation_id),
        sender_id: Number(msg.sender_id),
        message_type: msg.message_type ?? "text",
        body: msg.body ?? "",
        offered_items: Array.isArray(msg.offered_items) ? msg.offered_items : [],
        dropoff_schedule: msg.dropoff_schedule ?? null,
        offer_status: msg.offer_status ?? null,
        decline_reason: msg.decline_reason ?? null,
        attachment_url: msg.attachment_url ?? null,
        attachment_name: msg.attachment_name ?? null,
        attachment_type: msg.attachment_type ?? null,
        handover_code: msg.handover_code ?? null,
        handover_verified_at: msg.handover_verified_at ?? null,
        created_at: msg.created_at,
      };
    }

    if (method === "GET" && path === "/conversations") {
      const auth = await authenticateRequest(req, ["donor", "organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;
      const col = viewer.role === "donor" ? "donor_id" : "organization_id";

      const { data } = await adminClient
        .from("conversations")
        .select(CONVERSATION_SELECT)
        .eq(col, viewer.id)
        .order("last_message_at", { ascending: false });

      const formatted = (data ?? []).map((c) => formatConversation(c, Number(viewer.id)));
      const totalUnread = formatted.reduce((acc, c) => acc + c.unread_count, 0);
      return jsonResponse({ data: formatted, meta: { total_unread: totalUnread } });
    }

    if (method === "POST" && path === "/conversations") {
      const auth = await authenticateRequest(req, ["donor"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;
      const { fields } = await parseRequestBody(req);
      const centerId = Number(fields.center_id);
      if (!Number.isInteger(centerId) || centerId <= 0) {
        return validationErrorResponse({ center_id: ["Valid center is required."] });
      }

      const center = await fetchCenterById(centerId);
      if (!center || center.registration_status !== "approved" || !center.is_active) {
        return jsonResponse(
          { message: "This donation center is no longer available." },
          404,
        );
      }

      let { data: existing } = await adminClient
        .from("conversations")
        .select(CONVERSATION_SELECT)
        .eq("center_id", centerId)
        .eq("donor_id", viewer.id)
        .maybeSingle();

      if (!existing) {
        const { data: created, error: createErr } = await adminClient
          .from("conversations")
          .insert({
            center_id: centerId,
            donor_id: viewer.id,
            organization_id: center.owner_id,
            last_message_text: `Started conversation with ${center.name}`,
            last_message_at: new Date().toISOString(),
          })
          .select(CONVERSATION_SELECT)
          .single();

        if (createErr || !created) {
          return jsonResponse({ message: "Unable to start conversation." }, 500);
        }
        existing = created;
      }

      // Optional initial message or donation offer
      const initBody = String(fields.initial_message ?? "").trim();
      const rawItems = Array.isArray(fields.offered_items)
        ? fields.offered_items.map((x) => String(x).trim()).filter(Boolean)
        : [];
      const dropoffSchedule = String(fields.dropoff_schedule ?? "").trim() || null;

      if (initBody.length > 0 || rawItems.length > 0) {
        const isOffer = rawItems.length > 0;
        const bodyText =
          initBody || `Donation offer: ${rawItems.join(", ")}`;
        const nowIso = new Date().toISOString();

        await adminClient.from("messages").insert({
          conversation_id: existing.id,
          sender_id: viewer.id,
          message_type: isOffer ? "donation_offer" : "text",
          body: bodyText,
          offered_items: rawItems,
          dropoff_schedule: dropoffSchedule,
          offer_status: isOffer ? "pending" : null,
        });

        await adminClient
          .from("conversations")
          .update({
            last_message_text: bodyText.slice(0, 140),
            last_message_at: nowIso,
            org_unread_count: Number(existing.org_unread_count ?? 0) + 1,
            updated_at: nowIso,
          })
          .eq("id", existing.id);

        await adminClient.from("notifications").insert({
          user_id: center.owner_id,
          center_id: centerId,
          conversation_id: Number(existing.id),
          type: isOffer ? "donation_offer" : "chat_message",
          title: isOffer ? `New donation offer for ${center.name}` : `New message from ${viewer.name}`,
          message: bodyText.slice(0, 180),
        });

        const { data: refreshed } = await adminClient
          .from("conversations")
          .select(CONVERSATION_SELECT)
          .eq("id", existing.id)
          .single();
        if (refreshed) existing = refreshed;
      }

      return jsonResponse(
        { data: formatConversation(existing, Number(viewer.id)) },
        200,
      );
    }

    const convMessagesMatch = path.match(/^\/conversations\/(\d+)\/messages$/);
    if (convMessagesMatch && (method === "GET" || method === "POST")) {
      const auth = await authenticateRequest(req, ["donor", "organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;
      const convId = Number(convMessagesMatch[1]);

      const { data: conv } = await adminClient
        .from("conversations")
        .select(CONVERSATION_SELECT)
        .eq("id", convId)
        .maybeSingle();

      if (!conv) {
        return jsonResponse({ message: "Conversation not found." }, 404);
      }
      const isDonor = Number(conv.donor_id) === Number(viewer.id);
      const isOrg = Number(conv.organization_id) === Number(viewer.id);
      if (!isDonor && !isOrg) {
        return jsonResponse({ message: "Forbidden." }, 403);
      }

      if (method === "GET") {
        // Mark caller's unread count as 0
        if (isDonor && Number(conv.donor_unread_count ?? 0) > 0) {
          await adminClient
            .from("conversations")
            .update({ donor_unread_count: 0 })
            .eq("id", convId);
          conv.donor_unread_count = 0;
        } else if (isOrg && Number(conv.org_unread_count ?? 0) > 0) {
          await adminClient
            .from("conversations")
            .update({ org_unread_count: 0 })
            .eq("id", convId);
          conv.org_unread_count = 0;
        }

        const { data: msgs } = await adminClient
          .from("messages")
          .select("*")
          .eq("conversation_id", convId)
          .order("created_at", { ascending: true });

        return jsonResponse({
          conversation: formatConversation(conv, Number(viewer.id)),
          data: (msgs ?? []).map(formatMessage),
        });
      }

      // POST /conversations/:id/messages
      const { fields, attachmentFile } = await parseRequestBody(req);
      const msgType =
        String(fields.message_type ?? "text").trim() === "donation_offer"
          ? "donation_offer"
          : "text";
      const offeredItems = Array.isArray(fields.offered_items)
        ? fields.offered_items.map((x) => String(x).trim()).filter(Boolean)
        : [];
      const dropoffSchedule =
        String(fields.dropoff_schedule ?? "").trim().slice(0, 120) || null;
      let body = String(fields.body ?? "").trim();

      let uploadedAttachment: { url: string; name: string; type: "image" | "file" } | null = null;
      if (attachmentFile) {
        try {
          uploadedAttachment = await uploadChatAttachment(viewer.auth_user_id, attachmentFile);
        } catch (uploadErr) {
          return validationErrorResponse({
            attachment: [uploadErr instanceof Error ? uploadErr.message : "Invalid attachment."],
          });
        }
      }

      if (msgType === "donation_offer" && offeredItems.length === 0) {
        return validationErrorResponse({
          offered_items: ["Please select at least one item to offer."],
        });
      }
      if (!body && msgType === "donation_offer") {
        body = `Donation offer: ${offeredItems.join(", ")}`;
      }
      if (!body && uploadedAttachment) {
        body = uploadedAttachment.type === "image"
          ? `Sent a photo: ${uploadedAttachment.name}`
          : `Sent a file: ${uploadedAttachment.name}`;
      }
      if (!body) {
        return validationErrorResponse({ body: ["Message cannot be empty."] });
      }
      if (body.length > 1000) {
        body = body.slice(0, 1000);
      }

      const { data: inserted, error: msgErr } = await adminClient
        .from("messages")
        .insert({
          conversation_id: convId,
          sender_id: viewer.id,
          message_type: msgType,
          body,
          offered_items: msgType === "donation_offer" ? offeredItems : [],
          dropoff_schedule: msgType === "donation_offer" ? dropoffSchedule : null,
          offer_status: msgType === "donation_offer" ? "pending" : null,
          attachment_url: uploadedAttachment?.url ?? null,
          attachment_name: uploadedAttachment?.name ?? null,
          attachment_type: uploadedAttachment?.type ?? null,
        })
        .select("*")
        .single();

      if (msgErr || !inserted) {
        return jsonResponse({ message: "Unable to send message." }, 500);
      }

      const nowIso = new Date().toISOString();
      const previewText =
        msgType === "donation_offer"
          ? `Donation offer: ${offeredItems.join(", ")}`
          : uploadedAttachment && body.startsWith("Sent a ")
          ? (uploadedAttachment.type === "image" ? "📷 Photo attachment" : `📎 ${uploadedAttachment.name}`)
          : body;

      const convPatch: Record<string, unknown> = {
        last_message_text: previewText.slice(0, 140),
        last_message_at: nowIso,
        updated_at: nowIso,
      };
      if (isDonor) {
        convPatch.org_unread_count = Number(conv.org_unread_count ?? 0) + 1;
        convPatch.donor_unread_count = 0;
      } else {
        convPatch.donor_unread_count = Number(conv.donor_unread_count ?? 0) + 1;
        convPatch.org_unread_count = 0;
      }

      await adminClient.from("conversations").update(convPatch).eq("id", convId);

      // Notify recipient (with conversation_id for Android MessagingStyle stacking & inline reply)
      const recipientId = isDonor ? Number(conv.organization_id) : Number(conv.donor_id);
      await adminClient.from("notifications").insert({
        user_id: recipientId,
        center_id: Number(conv.center_id),
        conversation_id: convId,
        type: msgType === "donation_offer" ? "donation_offer" : "chat_message",
        title:
          msgType === "donation_offer"
            ? `Donation offer from ${viewer.name}`
            : `Message from ${viewer.name}`,
        message: previewText.slice(0, 180),
      });

      return jsonResponse({ data: formatMessage(inserted) }, 201);
    }

    const offerStatusMatch = path.match(
      /^\/conversations\/(\d+)\/messages\/(\d+)\/status$/,
    );
    if (method === "POST" && offerStatusMatch) {
      const auth = await authenticateRequest(req, ["donor", "organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;
      const convId = Number(offerStatusMatch[1]);
      const msgId = Number(offerStatusMatch[2]);

      const { data: conv } = await adminClient
        .from("conversations")
        .select(CONVERSATION_SELECT)
        .eq("id", convId)
        .maybeSingle();

      if (!conv) {
        return jsonResponse({ message: "Conversation not found." }, 404);
      }
      const isDonor = Number(conv.donor_id) === Number(viewer.id);
      const isOrg = Number(conv.organization_id) === Number(viewer.id);
      if (!isDonor && !isOrg) {
        return jsonResponse({ message: "Forbidden." }, 403);
      }

      const { data: msg } = await adminClient
        .from("messages")
        .select("*")
        .eq("id", msgId)
        .eq("conversation_id", convId)
        .maybeSingle();

      if (!msg || msg.message_type !== "donation_offer") {
        return jsonResponse({ message: "Donation offer not found." }, 404);
      }

      const { fields } = await parseRequestBody(req);
      const nextStatus = String(fields.status ?? "").trim().toLowerCase();
      const declineReason = String(fields.decline_reason ?? "").trim().slice(0, 400);
      const allowedStatuses = isOrg
        ? ["confirmed", "received", "declined"]
        : ["declined"];

      if (!allowedStatuses.includes(nextStatus)) {
        return jsonResponse({ message: "Invalid offer status transition." }, 422);
      }
      if (isOrg && nextStatus === "declined" && declineReason.length < 3) {
        return validationErrorResponse({
          decline_reason: ["Please provide a reason for declining this donation offer."],
        });
      }

      const nowIso = new Date().toISOString();
      const msgPatch: Record<string, unknown> = {
        offer_status: nextStatus,
        decline_reason: nextStatus === "declined" ? (declineReason || null) : null,
      };
      if (nextStatus === "confirmed") {
        msgPatch.handover_code = msg.handover_code || generateHandoverCode();
      } else if (nextStatus === "received") {
        msgPatch.handover_verified_at = msg.handover_verified_at || nowIso;
        if (!msg.handover_code) {
          msgPatch.handover_code = generateHandoverCode();
        }
      }

      const { data: updatedMsg, error: updErr } = await adminClient
        .from("messages")
        .update(msgPatch)
        .eq("id", msgId)
        .select("*")
        .single();

      if (updErr || !updatedMsg) {
        return jsonResponse({ message: "Unable to update donation offer." }, 500);
      }

      const statusLabel =
        nextStatus === "confirmed"
          ? "Drop-off confirmed"
          : nextStatus === "received"
          ? "Donation marked as received"
          : isDonor
          ? "Donation offer cancelled"
          : declineReason
          ? `Offer declined: ${declineReason}`
          : "Donation offer declined";

      await adminClient
        .from("conversations")
        .update({
          last_message_text: statusLabel.slice(0, 140),
          last_message_at: nowIso,
          updated_at: nowIso,
          ...(isOrg
            ? { donor_unread_count: Number(conv.donor_unread_count ?? 0) + 1 }
            : { org_unread_count: Number(conv.org_unread_count ?? 0) + 1 }),
        })
        .eq("id", convId);

      const recipientId = isOrg ? Number(conv.donor_id) : Number(conv.organization_id);
      const notifBody =
        nextStatus === "declined" && declineReason
          ? `${viewer.name} declined your donation offer. Reason: ${declineReason}`
          : `${viewer.name} updated the donation offer (${statusLabel.toLowerCase()}).`;
      await adminClient.from("notifications").insert({
        user_id: recipientId,
        center_id: Number(conv.center_id),
        conversation_id: convId,
        type: "donation_offer_status",
        title: `${conv.center?.name ?? "Donation Center"}: ${nextStatus === "declined" && isOrg ? "Offer declined" : statusLabel}`,
        message: notifBody.slice(0, 220),
      });

      return jsonResponse({ data: formatMessage(updatedMsg) });
    }

    // ==================== QR DROP-OFF HANDOVER VERIFICATION ====================
    const verifyHandoverMatch = path.match(
      /^\/conversations\/(\d+)\/messages\/(\d+)\/verify-handover$/,
    );
    if (method === "POST" && verifyHandoverMatch) {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;
      const convId = Number(verifyHandoverMatch[1]);
      const msgId = Number(verifyHandoverMatch[2]);

      const { data: conv } = await adminClient
        .from("conversations")
        .select(CONVERSATION_SELECT)
        .eq("id", convId)
        .maybeSingle();

      if (!conv) {
        return jsonResponse({ message: "Conversation not found." }, 404);
      }
      if (Number(conv.organization_id) !== Number(viewer.id)) {
        return jsonResponse({ message: "Forbidden." }, 403);
      }

      const { data: msg } = await adminClient
        .from("messages")
        .select("*")
        .eq("id", msgId)
        .eq("conversation_id", convId)
        .maybeSingle();

      if (!msg || msg.message_type !== "donation_offer") {
        return jsonResponse({ message: "Donation offer not found." }, 404);
      }

      const { fields } = await parseRequestBody(req);
      const rawEntered = String(fields.code ?? "").trim().toUpperCase();
      const expectedCode = String(msg.handover_code ?? "").trim().toUpperCase();
      const normCode = (s: string) => s.replace(/^GP-/, "").replace(/[^A-Z0-9]/g, "");

      if (
        rawEntered.length > 0 &&
        expectedCode.length > 0 &&
        normCode(rawEntered) !== normCode(expectedCode)
      ) {
        return validationErrorResponse({
          code: ["Handover code does not match this donor's drop-off pass."],
        });
      }

      const nowIso = new Date().toISOString();
      const finalCode =
        expectedCode ||
        (rawEntered.length > 0
          ? (rawEntered.startsWith("GP-") ? rawEntered : `GP-${normCode(rawEntered)}`)
          : generateHandoverCode());
      const { data: updatedMsg, error: updErr } = await adminClient
        .from("messages")
        .update({
          offer_status: "received",
          handover_code: finalCode,
          handover_verified_at: nowIso,
          decline_reason: null,
        })
        .eq("id", msgId)
        .select("*")
        .single();

      if (updErr || !updatedMsg) {
        return jsonResponse({ message: "Unable to verify handover." }, 500);
      }

      await adminClient
        .from("conversations")
        .update({
          last_message_text: `Drop-off verified (${finalCode})`,
          last_message_at: nowIso,
          updated_at: nowIso,
          donor_unread_count: Number(conv.donor_unread_count ?? 0) + 1,
        })
        .eq("id", convId);

      await adminClient.from("notifications").insert({
        user_id: Number(conv.donor_id),
        center_id: Number(conv.center_id),
        conversation_id: convId,
        type: "donation_offer_status",
        title: `${conv.center?.name ?? "Donation Center"}: Drop-off verified!`,
        message: `Your drop-off (${finalCode}) was confirmed received. Thank you for giving! Tap to leave a review.`,
      });

      return jsonResponse({
        message: "Drop-off handover verified and marked as received.",
        data: formatMessage(updatedMsg),
      });
    }

    // ==================== BILLING, PAYMONGO & SPONSORS ====================
    if (method === "GET" && path === "/billing/plans") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const user = auth.user!;
      const plan = effectiveSubscriptionPlan(user);

      const { count: centerCount } = await adminClient
        .from("centers")
        .select("id", { count: "exact", head: true })
        .eq("owner_id", user.id)
        .is("deleted_at", null)
        .neq("registration_status", "rejected");

      const { data: txRows } = await adminClient
        .from("payment_transactions")
        .select("*")
        .eq("user_id", user.id)
        .order("created_at", { ascending: false })
        .limit(15);

      const paymongoConfigured = (Deno.env.get("PAYMONGO_SECRET_KEY") ?? "").trim().length > 0;
      return jsonResponse({
        plans: SUBSCRIPTION_PLANS,
        current_plan: plan,
        subscription_cycle: plan === "free" ? null : (user.subscription_cycle ?? "monthly"),
        subscription_expires_at: plan === "free" ? null : (user.subscription_expires_at ?? null),
        max_centers: maxCentersForPlan(plan),
        used_centers: centerCount ?? 0,
        is_ad_free: plan !== "free" || user.role === "admin",
        paymongo_configured: paymongoConfigured,
        transactions: txRows ?? [],
      });
    }

    if (method === "POST" && path === "/billing/checkout") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const user = auth.user!;
      const { fields } = await parseRequestBody(req);

      const kind = String(fields.kind ?? "subscription").trim().toLowerCase();
      const paymentMethod = String(fields.payment_method ?? "gcash").trim().toLowerCase();
      const allowedMethods = ["gcash", "paymaya", "grab_pay", "card"];
      const methodSafe = allowedMethods.includes(paymentMethod) ? paymentMethod : "gcash";

      let amountPhp = 0;
      let planCode: string | null = null;
      let billingCycle: string | null = null;
      let itemTitle = "";
      let itemDesc = "";

      if (kind === "tip") {
        const rawAmt = Math.round(Number(fields.amount_php ?? 0));
        if (!Number.isFinite(rawAmt) || rawAmt < 20 || rawAmt > 50000) {
          return validationErrorResponse({
            amount_php: ["Tip amount must be between ₱20 and ₱50,000."],
          });
        }
        amountPhp = rawAmt;
        itemTitle = "Support GivePoint Community Servers";
        itemDesc = `Voluntary ₱${amountPhp} contribution for GivePoint Davao City`;
      } else {
        const requestedPlan = String(fields.plan_code ?? "").trim().toLowerCase();
        const cycle = String(fields.billing_cycle ?? "monthly").trim().toLowerCase() === "annual"
          ? "annual"
          : "monthly";
        const planDef = SUBSCRIPTION_PLANS.find((p) => p.code === requestedPlan && p.code !== "free");
        if (!planDef) {
          return validationErrorResponse({
            plan_code: ["Please select Partner Plus or Organization Pro."],
          });
        }
        planCode = planDef.code;
        billingCycle = cycle;
        amountPhp = cycle === "annual" ? planDef.annual_price_php : planDef.monthly_price_php;
        itemTitle = `GivePoint ${planDef.name} (${cycle === "annual" ? "Annual" : "Monthly"})`;
        itemDesc = `${planDef.tagline} · Ad-free`;
      }

      const refCode = `GP-${Date.now().toString(36).toUpperCase()}-${Math.floor(1000 + Math.random() * 9000)}`;
      const paymongoKey = (Deno.env.get("PAYMONGO_SECRET_KEY") ?? "").trim();
      const returnUrl = String(fields.return_url ?? "givepoint://payment-return").trim() || "givepoint://payment-return";
      const safeSuccessUrl = returnUrl.startsWith("http")
        ? returnUrl
        : `${SUPABASE_URL}/functions/v1/api/billing/return?ref=${encodeURIComponent(refCode)}&status=success`;
      const safeCancelUrl = returnUrl.startsWith("http")
        ? returnUrl
        : `${SUPABASE_URL}/functions/v1/api/billing/return?ref=${encodeURIComponent(refCode)}&status=cancelled`;

      let provider = "paymongo_sandbox";
      let providerSessionId: string | null = null;
      let checkoutUrl: string | null = null;

      if (paymongoKey) {
        try {
          const authHeader = "Basic " + btoa(`${paymongoKey}:`);
          const pmRes = await fetch("https://api.paymongo.com/v1/checkout_sessions", {
            method: "POST",
            headers: {
              Authorization: authHeader,
              "Content-Type": "application/json",
              Accept: "application/json",
            },
            body: JSON.stringify({
              data: {
                attributes: {
                  billing: {
                    name: user.name,
                    email: user.email,
                  },
                  send_email_receipt: true,
                  show_description: true,
                  show_line_items: true,
                  description: itemDesc,
                  reference_number: refCode,
                  payment_method_types: [methodSafe, ...allowedMethods.filter((m) => m !== methodSafe)],
                  line_items: [
                    {
                      currency: "PHP",
                      amount: amountPhp * 100,
                      name: itemTitle,
                      quantity: 1,
                      description: itemDesc,
                    },
                  ],
                  success_url: safeSuccessUrl,
                  cancel_url: safeCancelUrl,
                },
              },
            }),
          });
          if (pmRes.ok) {
            const pmJson = await pmRes.json();
            provider = "paymongo";
            providerSessionId = pmJson?.data?.id ?? null;
            checkoutUrl = pmJson?.data?.attributes?.checkout_url ?? null;
          } else {
            console.error("PayMongo checkout error:", await pmRes.text());
          }
        } catch (pmErr) {
          console.error("PayMongo request failed:", pmErr);
        }
      }

      const { data: txRow, error: txErr } = await adminClient
        .from("payment_transactions")
        .insert({
          user_id: user.id,
          kind: kind === "tip" ? "tip" : "subscription",
          plan_code: planCode,
          billing_cycle: billingCycle,
          amount_php: amountPhp,
          payment_method: methodSafe,
          provider,
          provider_session_id: providerSessionId,
          checkout_url: checkoutUrl,
          status: "pending",
          reference_code: refCode,
        })
        .select("*")
        .single();

      if (txErr || !txRow) {
        return jsonResponse({ message: "Unable to create payment session." }, 500);
      }

      return jsonResponse(
        {
          mode: provider,
          checkout_url: checkoutUrl,
          transaction: txRow,
        },
        201,
      );
    }

    if (method === "GET" && path === "/billing/return") {
      const ref = url.searchParams.get("ref") ?? "";
      const st = url.searchParams.get("status") ?? "success";
      const appLink = `givepoint://payment-return?ref=${encodeURIComponent(ref)}&status=${encodeURIComponent(st)}`;
      const html = `<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Returning to GivePoint</title><meta http-equiv="refresh" content="0;url=${appLink}"></head><body style="font-family:sans-serif;text-align:center;padding:48px 20px;background:#0f2a1d;color:#fff;"><h2>Returning to GivePoint...</h2><p>Tap below if the app does not open automatically.</p><a href="${appLink}" style="display:inline-block;margin-top:16px;padding:14px 28px;background:#168a56;color:#fff;border-radius:12px;text-decoration:none;font-weight:bold;">Open GivePoint</a></body></html>`;
      return new Response(html, {
        status: 200,
        headers: { ...CORS_HEADERS, "Content-Type": "text/html; charset=utf-8" },
      });
    }

    const txVerifyMatch = path.match(/^\/billing\/transactions\/(\d+)\/(verify|confirm-sandbox)$/);
    if (method === "POST" && txVerifyMatch) {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const txId = Number(txVerifyMatch[1]);
      const action = txVerifyMatch[2];

      const { data: txRow } = await adminClient
        .from("payment_transactions")
        .select("*")
        .eq("id", txId)
        .eq("user_id", auth.user!.id)
        .maybeSingle();

      if (!txRow) {
        return jsonResponse({ message: "Payment transaction not found." }, 404);
      }

      if (txRow.status === "paid") {
        const { data: refreshedUser } = await adminClient
          .from("users")
          .select("*")
          .eq("id", auth.user!.id)
          .single();
        return jsonResponse({
          paid: true,
          transaction: txRow,
          user: refreshedUser ? formatUser(refreshedUser as AppUserRow) : formatUser(auth.user!),
        });
      }

      if (action === "confirm-sandbox") {
        if (txRow.provider !== "paymongo_sandbox") {
          return jsonResponse({ message: "Live PayMongo transactions must be verified via PayMongo." }, 422);
        }
        const paidTx = await activatePaymentTransaction(txRow);
        const { data: refreshedUser } = await adminClient
          .from("users")
          .select("*")
          .eq("id", auth.user!.id)
          .single();
        return jsonResponse({
          paid: true,
          transaction: paidTx,
          user: refreshedUser ? formatUser(refreshedUser as AppUserRow) : formatUser(auth.user!),
        });
      }

      // action === "verify" for real PayMongo checkout session
      const paymongoKey = (Deno.env.get("PAYMONGO_SECRET_KEY") ?? "").trim();
      if (!paymongoKey || !txRow.provider_session_id) {
        return jsonResponse({ paid: false, transaction: txRow });
      }

      const authHeader = "Basic " + btoa(`${paymongoKey}:`);
      const pmCheck = await fetch(
        `https://api.paymongo.com/v1/checkout_sessions/${txRow.provider_session_id}`,
        { headers: { Authorization: authHeader, Accept: "application/json" } },
      );
      if (pmCheck.ok) {
        const pmData = await pmCheck.json();
        const paymentStatus = pmData?.data?.attributes?.payment_intent?.attributes?.status ??
          (Array.isArray(pmData?.data?.attributes?.payments) && pmData.data.attributes.payments.length > 0
            ? "succeeded"
            : "pending");
        if (paymentStatus === "succeeded" || pmData?.data?.attributes?.status === "paid") {
          const paidTx = await activatePaymentTransaction(txRow);
          const { data: refreshedUser } = await adminClient
            .from("users")
            .select("*")
            .eq("id", auth.user!.id)
            .single();
          return jsonResponse({
            paid: true,
            transaction: paidTx,
            user: refreshedUser ? formatUser(refreshedUser as AppUserRow) : formatUser(auth.user!),
          });
        }
      }

      return jsonResponse({ paid: false, transaction: txRow });
    }

    if (method === "POST" && path === "/billing/webhook") {
      // PayMongo webhook handler for automatic checkout_session.payment.paid activation
      const { fields } = await parseRequestBody(req);
      // deno-lint-ignore no-explicit-any
      const evt = fields as any;
      const eventType = evt?.data?.attributes?.type ?? "";
      const sessionId = evt?.data?.attributes?.data?.id ?? "";
      if (eventType === "checkout_session.payment.paid" && sessionId) {
        const { data: txRow } = await adminClient
          .from("payment_transactions")
          .select("*")
          .eq("provider_session_id", sessionId)
          .maybeSingle();
        if (txRow) {
          await activatePaymentTransaction(txRow);
        }
      }
      return jsonResponse({ received: true });
    }

    if (method === "GET" && path === "/sponsors") {
      // Optionally authenticate to hide ads for Partner Plus / Organization Pro / Admin
      const authHeader = req.headers.get("authorization") ?? "";
      if (authHeader.startsWith("Bearer ")) {
        const auth = await authenticateRequest(req);
        if (!auth.errorResponse && auth.user) {
          const plan = effectiveSubscriptionPlan(auth.user);
          if (plan !== "free" || auth.user.role === "admin") {
            return jsonResponse({ data: [], ad_free: true });
          }
        }
      }

      const { data: ads } = await adminClient
        .from("sponsor_ads")
        .select("*")
        .eq("is_active", true)
        .order("id", { ascending: true });

      return jsonResponse({ data: ads ?? [], ad_free: false });
    }

    // ==================== CENTER REVIEWS & COMPLAINTS ====================
    const centerReviewsMatch = path.match(/^\/centers\/(\d+)\/reviews$/);
    if (centerReviewsMatch && (method === "GET" || method === "POST")) {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const centerId = Number(centerReviewsMatch[1]);
      const viewer = auth.user!;

      if (method === "GET") {
        const { data: rows } = await adminClient
          .from("center_reviews")
          .select("*, author:users(id, name, avatar_url)")
          .eq("center_id", centerId)
          .order("created_at", { ascending: false });

        // Public reviews visible to all; complaints visible to their author or admins
        // deno-lint-ignore no-explicit-any
        const visible = (rows ?? []).filter((r: any) =>
          r.kind === "review" ||
          viewer.role === "admin" ||
          Number(r.user_id) === Number(viewer.id)
        );
        // deno-lint-ignore no-explicit-any
        const publicReviews = visible.filter((r: any) => r.kind === "review" && r.rating != null);
        const avgRating = publicReviews.length > 0
          ? Math.round(
              // deno-lint-ignore no-explicit-any
              (publicReviews.reduce((acc: number, r: any) => acc + Number(r.rating), 0) /
                publicReviews.length) *
                10,
            ) / 10
          : 0;

        return jsonResponse({
          // deno-lint-ignore no-explicit-any
          data: visible.map((r: any) => ({
            id: Number(r.id),
            center_id: Number(r.center_id),
            user_id: Number(r.user_id),
            author_name: r.author?.name ?? "GivePoint Donor",
            author_avatar_url: r.author?.avatar_url ?? null,
            kind: r.kind,
            rating: r.rating != null ? Number(r.rating) : null,
            comment: r.comment,
            status: r.status,
            admin_note: r.admin_note ?? null,
            created_at: r.created_at,
          })),
          meta: {
            average_rating: avgRating,
            review_count: publicReviews.length,
          },
        });
      }

      // POST /centers/:id/reviews
      const { fields } = await parseRequestBody(req);
      const kind = String(fields.kind ?? "review").trim().toLowerCase() === "complaint"
        ? "complaint"
        : "review";
      const comment = String(fields.comment ?? "").trim();
      const ratingRaw = fields.rating != null ? Number(fields.rating) : null;

      const errors: Record<string, string[]> = {};
      if (comment.length < 4) {
        errors.comment = [
          kind === "complaint"
            ? "Please describe your complaint or concern (at least 4 characters)."
            : "Please write a short review (at least 4 characters).",
        ];
      }
      if (kind === "review" && (ratingRaw == null || ratingRaw < 1 || ratingRaw > 5)) {
        errors.rating = ["Please choose a rating from 1 to 5 stars."];
      }
      if (Object.keys(errors).length > 0) {
        return validationErrorResponse(errors);
      }

      const center = await fetchCenterById(centerId);
      if (!center) {
        return jsonResponse({ message: "Donation center not found." }, 404);
      }

      const { data: created, error: revErr } = await adminClient
        .from("center_reviews")
        .insert({
          center_id: centerId,
          user_id: viewer.id,
          kind,
          rating: kind === "review" ? Math.round(ratingRaw!) : null,
          comment: comment.slice(0, 800),
          status: "open",
        })
        .select("*, author:users(id, name, avatar_url)")
        .single();

      if (revErr || !created) {
        return jsonResponse({ message: "Unable to save feedback." }, 500);
      }

      if (kind === "complaint") {
        // Notify admins about the complaint
        const { data: admins } = await adminClient
          .from("users")
          .select("id")
          .eq("role", "admin");
        for (const adm of admins ?? []) {
          await adminClient.from("notifications").insert({
            user_id: adm.id,
            center_id: centerId,
            type: "center_complaint",
            title: `Complaint reported: ${center.name}`,
            message: `${viewer.name}: ${comment.slice(0, 160)}`,
          });
        }
      } else {
        await adminClient.from("notifications").insert({
          user_id: center.owner_id,
          center_id: centerId,
          type: "center_review",
          title: `New ${Math.round(ratingRaw!)}★ review on ${center.name}`,
          message: `${viewer.name}: ${comment.slice(0, 160)}`,
        });
      }

      return jsonResponse(
        {
          data: {
            id: Number(created.id),
            center_id: Number(created.center_id),
            user_id: Number(created.user_id),
            author_name: created.author?.name ?? viewer.name,
            author_avatar_url: created.author?.avatar_url ?? viewer.avatar_url ?? null,
            kind: created.kind,
            rating: created.rating != null ? Number(created.rating) : null,
            comment: created.comment,
            status: created.status,
            admin_note: created.admin_note ?? null,
            created_at: created.created_at,
          },
        },
        201,
      );
    }

    if (method === "GET" && path === "/admin/complaints") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;

      const { data: rows } = await adminClient
        .from("center_reviews")
        .select("*, author:users(id, name, email), center:centers(id, name, organization_name, barangay, city)")
        .eq("kind", "complaint")
        .order("created_at", { ascending: false });

      return jsonResponse({
        // deno-lint-ignore no-explicit-any
        data: (rows ?? []).map((r: any) => ({
          id: Number(r.id),
          center_id: Number(r.center_id),
          center_name: r.center?.name ?? "Donation Center",
          organization_name: r.center?.organization_name ?? "",
          author_name: r.author?.name ?? "Donor",
          author_email: r.author?.email ?? "",
          comment: r.comment,
          status: r.status,
          admin_note: r.admin_note ?? null,
          created_at: r.created_at,
        })),
      });
    }

    const resolveComplaintMatch = path.match(/^\/admin\/complaints\/(\d+)\/resolve$/);
    if (method === "POST" && resolveComplaintMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const complaintId = Number(resolveComplaintMatch[1]);
      const { fields } = await parseRequestBody(req);
      const adminNote = String(fields.admin_note ?? "").trim().slice(0, 400) || "Reviewed and resolved by admin.";

      const { data: updated, error: updErr } = await adminClient
        .from("center_reviews")
        .update({ status: "resolved", admin_note: adminNote })
        .eq("id", complaintId)
        .eq("kind", "complaint")
        .select("*")
        .single();

      if (updErr || !updated) {
        return jsonResponse({ message: "Complaint not found." }, 404);
      }
      return jsonResponse({ data: updated });
    }

    // ==================== DONOR IMPACT & BADGES ====================
    if (method === "GET" && path === "/me/impact") {
      const auth = await authenticateRequest(req);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;

      const { data: convs } = await adminClient
        .from("conversations")
        .select("id, center_id, center:centers(id, name, barangay, organization_name)")
        .eq("donor_id", viewer.id);

      const convMap = new Map<number, {
        center_id: number;
        center_name: string;
        barangay: string;
        organization_name: string;
      }>();
      for (const c of convs ?? []) {
        // deno-lint-ignore no-explicit-any
        const row = c as any;
        convMap.set(Number(row.id), {
          center_id: Number(row.center_id),
          center_name: row.center?.name ?? "Donation Center",
          barangay: row.center?.barangay ?? "Davao City",
          organization_name: row.center?.organization_name ?? "",
        });
      }

      const convIds = Array.from(convMap.keys());
      // deno-lint-ignore no-explicit-any
      let receivedOffers: any[] = [];
      if (convIds.length > 0) {
        const { data: msgs } = await adminClient
          .from("messages")
          .select("*")
          .in("conversation_id", convIds)
          .eq("message_type", "donation_offer")
          .eq("offer_status", "received")
          .order("created_at", { ascending: false });
        receivedOffers = msgs ?? [];
      }

      const completedDonations = receivedOffers.length;
      const totalItemsDonated = receivedOffers.reduce((acc, m) => {
        const items = Array.isArray(m.offered_items) ? m.offered_items : [];
        return acc + Math.max(1, items.length);
      }, 0);
      const uniqueCenters = new Set<number>();
      for (const m of receivedOffers) {
        const meta = convMap.get(Number(m.conversation_id));
        if (meta) uniqueCenters.add(meta.center_id);
      }

      const { count: savedCount } = await adminClient
        .from("saved_centers")
        .select("id", { count: "exact", head: true })
        .eq("user_id", viewer.id);

      const { count: reviewsCount } = await adminClient
        .from("center_reviews")
        .select("id", { count: "exact", head: true })
        .eq("user_id", viewer.id)
        .eq("kind", "review");

      const { data: tipRows } = await adminClient
        .from("payment_transactions")
        .select("amount_php")
        .eq("user_id", viewer.id)
        .eq("kind", "tip")
        .eq("status", "paid");
      const tipsTotalPhp = (tipRows ?? []).reduce(
        // deno-lint-ignore no-explicit-any
        (acc: number, r: any) => acc + Number(r.amount_php ?? 0),
        0,
      );

      const badges = [
        {
          code: "first_drop",
          title: "First Drop-Off",
          description: "Completed your first verified donation",
          unlocked: completedDonations >= 1,
        },
        {
          code: "davao_helper",
          title: "Davao Helper",
          description: "Completed 3+ verified donations",
          unlocked: completedDonations >= 3,
        },
        {
          code: "community_hero",
          title: "Community Hero",
          description: "Helped 3+ Davao centers or 5+ drop-offs",
          unlocked: completedDonations >= 5 || uniqueCenters.size >= 3,
        },
        {
          code: "trusted_reviewer",
          title: "Trusted Reviewer",
          description: "Shared helpful center feedback",
          unlocked: (reviewsCount ?? 0) >= 1,
        },
        {
          code: "givepoint_supporter",
          title: "GivePoint Supporter",
          description: "Contributed to keep GivePoint running",
          unlocked: tipsTotalPhp > 0,
        },
      ];

      const recentDonations = receivedOffers.slice(0, 6).map((m) => {
        const meta = convMap.get(Number(m.conversation_id));
        return {
          id: Number(m.id),
          center_id: meta?.center_id ?? 0,
          center_name: meta?.center_name ?? "Donation Center",
          barangay: meta?.barangay ?? "Davao City",
          items: Array.isArray(m.offered_items) ? m.offered_items : [],
          handover_code: m.handover_code ?? null,
          verified_at: m.handover_verified_at ?? m.created_at,
        };
      });

      return jsonResponse({
        data: {
          completed_donations: completedDonations,
          total_items_donated: totalItemsDonated,
          centers_helped: uniqueCenters.size,
          saved_centers_count: savedCount ?? 0,
          reviews_count: reviewsCount ?? 0,
          tips_total_php: tipsTotalPhp,
          badges,
          recent_donations: recentDonations,
        },
      });
    }

    // ==================== ORGANIZATION ANALYTICS ====================
    if (method === "GET" && path === "/org/analytics") {
      const auth = await authenticateRequest(req, ["organization"]);
      if (auth.errorResponse) return auth.errorResponse;
      const viewer = auth.user!;

      const { data: orgCenters } = await adminClient
        .from("centers")
        .select("id, name, registration_status, is_active, barangay")
        .eq("owner_id", viewer.id)
        .is("deleted_at", null);

      const centers = orgCenters ?? [];
      const centerIds = centers.map((c) => Number(c.id));
      const centerNameMap = new Map<number, string>();
      for (const c of centers) centerNameMap.set(Number(c.id), String(c.name));

      const { data: convs } = await adminClient
        .from("conversations")
        .select("id, center_id, donor:users!conversations_donor_id_fkey(id, name)")
        .eq("organization_id", viewer.id);

      const convList = convs ?? [];
      const convIds = convList.map((c) => Number(c.id));
      const convMeta = new Map<number, { centerName: string; donorName: string }>();
      for (const c of convList) {
        // deno-lint-ignore no-explicit-any
        const row = c as any;
        convMeta.set(Number(row.id), {
          centerName: centerNameMap.get(Number(row.center_id)) ?? "Donation Center",
          donorName: row.donor?.name ?? "Donor",
        });
      }

      // deno-lint-ignore no-explicit-any
      let offers: any[] = [];
      if (convIds.length > 0) {
        const { data: offerRows } = await adminClient
          .from("messages")
          .select("*")
          .in("conversation_id", convIds)
          .eq("message_type", "donation_offer")
          .order("created_at", { ascending: false });
        offers = offerRows ?? [];
      }

      let pendingOffers = 0;
      let confirmedOffers = 0;
      let receivedOffers = 0;
      let declinedOffers = 0;
      const categoryCounts = new Map<string, number>();

      for (const o of offers) {
        const st = String(o.offer_status ?? "pending").toLowerCase();
        if (st === "confirmed") confirmedOffers++;
        else if (st === "received") receivedOffers++;
        else if (st === "declined") declinedOffers++;
        else pendingOffers++;

        if (st === "confirmed" || st === "received") {
          const items = Array.isArray(o.offered_items) ? o.offered_items : [];
          for (const it of items) {
            const label = String(it).trim();
            if (label) categoryCounts.set(label, (categoryCounts.get(label) ?? 0) + 1);
          }
        }
      }

      const topCategories = Array.from(categoryCounts.entries())
        .map(([name, count]) => ({ name, count }))
        .sort((a, b) => b.count - a.count)
        .slice(0, 8);

      let reviewCount = 0;
      let averageRating = 0;
      if (centerIds.length > 0) {
        const { data: revRows } = await adminClient
          .from("center_reviews")
          .select("rating")
          .in("center_id", centerIds)
          .eq("kind", "review")
          .not("rating", "is", null);
        const rated = revRows ?? [];
        reviewCount = rated.length;
        if (reviewCount > 0) {
          const sum = rated.reduce(
            // deno-lint-ignore no-explicit-any
            (acc: number, r: any) => acc + Number(r.rating ?? 0),
            0,
          );
          averageRating = Math.round((sum / reviewCount) * 10) / 10;
        }
      }

      const recentCompleted = offers
        .filter((o) => o.offer_status === "received")
        .slice(0, 12)
        .map((o) => {
          const meta = convMeta.get(Number(o.conversation_id));
          return {
            id: Number(o.id),
            center_name: meta?.centerName ?? "Donation Center",
            donor_name: meta?.donorName ?? "Donor",
            items: Array.isArray(o.offered_items) ? o.offered_items : [],
            handover_code: o.handover_code ?? null,
            verified_at: o.handover_verified_at ?? o.created_at,
          };
        });

      const completionRate =
        offers.length > 0 ? Math.round((receivedOffers / offers.length) * 100) : 0;

      return jsonResponse({
        data: {
          total_centers: centers.length,
          approved_centers: centers.filter((c) => c.registration_status === "approved").length,
          active_centers: centers.filter(
            (c) => c.registration_status === "approved" && c.is_active,
          ).length,
          total_conversations: convList.length,
          total_offers: offers.length,
          pending_offers: pendingOffers,
          confirmed_offers: confirmedOffers,
          received_offers: receivedOffers,
          declined_offers: declinedOffers,
          completion_rate: completionRate,
          average_rating: averageRating,
          review_count: reviewCount,
          top_categories: topCategories,
          recent_completed: recentCompleted,
          is_paid_plan: effectiveSubscriptionPlan(viewer) !== "free",
        },
      });
    }

    // ==================== EMERGENCY RELIEF BANNER ====================
    if (method === "GET" && path === "/emergency-alert") {
      const { data: alert } = await adminClient
        .from("emergency_alerts")
        .select("*")
        .eq("is_active", true)
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle();

      return jsonResponse({ data: alert ?? null });
    }

    if (method === "POST" && path === "/admin/emergency-alert") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const { fields } = await parseRequestBody(req);
      const title = String(fields.title ?? "").trim().slice(0, 120);
      const message = String(fields.message ?? "").trim().slice(0, 320);
      const rawBarangay = String(fields.barangay ?? "").trim().slice(0, 80);
      const barangay =
        rawBarangay.length > 0 && rawBarangay.toLowerCase() !== "all davao city"
          ? rawBarangay
          : "Davao City";
      const centerIdRaw = fields.center_id != null && String(fields.center_id).trim() !== ""
        ? Number(fields.center_id)
        : null;

      const errors: Record<string, string[]> = {};
      if (title.length < 3) errors.title = ["Please enter an alert title."];
      if (message.length < 6) errors.message = ["Please enter the relief drive details."];
      if (Object.keys(errors).length > 0) return validationErrorResponse(errors);

      await adminClient
        .from("emergency_alerts")
        .update({ is_active: false })
        .eq("is_active", true);

      const { data: created, error: createErr } = await adminClient
        .from("emergency_alerts")
        .insert({
          title,
          message,
          barangay,
          center_id: Number.isInteger(centerIdRaw) && (centerIdRaw ?? 0) > 0 ? centerIdRaw : null,
          is_active: true,
          created_by: auth.user!.id,
        })
        .select("*")
        .single();

      if (createErr || !created) {
        return jsonResponse({ message: "Unable to publish emergency alert." }, 500);
      }
      return jsonResponse(
        { message: "Emergency relief banner published.", data: created },
        201,
      );
    }

    const clearAlertMatch = path.match(/^\/admin\/emergency-alert\/(\d+)\/clear$/);
    if (method === "POST" && clearAlertMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const alertId = Number(clearAlertMatch[1]);
      await adminClient
        .from("emergency_alerts")
        .update({ is_active: false })
        .eq("id", alertId);
      return jsonResponse({ message: "Emergency alert cleared." });
    }

    // ==================== ADMIN BUSINESS & SPONSOR MANAGER ====================
    if (method === "GET" && path === "/admin/business") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;

      const { data: txRows } = await adminClient
        .from("payment_transactions")
        .select("*, user:users(id, name, email)")
        .order("created_at", { ascending: false })
        .limit(40);

      let subRevenue = 0;
      let tipRevenue = 0;
      for (const tx of txRows ?? []) {
        // deno-lint-ignore no-explicit-any
        const t = tx as any;
        if (t.status === "paid") {
          const amt = Number(t.amount_php ?? 0);
          if (t.kind === "tip") tipRevenue += amt;
          else subRevenue += amt;
        }
      }

      const { data: userRows } = await adminClient
        .from("users")
        .select("subscription_plan, subscription_expires_at");
      let paidSubscribers = 0;
      for (const u of userRows ?? []) {
        // deno-lint-ignore no-explicit-any
        if (effectiveSubscriptionPlan(u as any) !== "free") paidSubscribers++;
      }

      const { data: sponsors } = await adminClient
        .from("sponsor_ads")
        .select("*")
        .order("id", { ascending: false });

      const { data: activeAlert } = await adminClient
        .from("emergency_alerts")
        .select("*")
        .eq("is_active", true)
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle();

      return jsonResponse({
        data: {
          subscription_revenue_php: subRevenue,
          tip_revenue_php: tipRevenue,
          total_revenue_php: subRevenue + tipRevenue,
          paid_subscribers_count: paidSubscribers,
          // deno-lint-ignore no-explicit-any
          recent_transactions: (txRows ?? []).map((t: any) => ({
            id: Number(t.id),
            kind: t.kind,
            plan_code: t.plan_code ?? null,
            billing_cycle: t.billing_cycle ?? null,
            amount_php: Number(t.amount_php ?? 0),
            payment_method: t.payment_method ?? "gcash",
            provider: t.provider ?? "paymongo_sandbox",
            status: t.status ?? "pending",
            reference_code: t.reference_code ?? "",
            user_name: t.user?.name ?? "GivePoint User",
            user_email: t.user?.email ?? "",
            created_at: t.created_at,
            paid_at: t.paid_at ?? null,
          })),
          sponsors: sponsors ?? [],
          active_emergency_alert: activeAlert ?? null,
        },
      });
    }

    if (method === "POST" && path === "/admin/sponsors") {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const { fields } = await parseRequestBody(req);
      const sponsorName = String(fields.sponsor_name ?? "").trim().slice(0, 80);
      const headline = String(fields.headline ?? "").trim().slice(0, 120);
      const description = String(fields.description ?? "").trim().slice(0, 240);
      const ctaLabel = String(fields.cta_label ?? "Learn more").trim().slice(0, 40) || "Learn more";
      const targetUrl = String(fields.target_url ?? "").trim().slice(0, 240);
      const badgeText = String(fields.badge_text ?? "Community Sponsor").trim().slice(0, 40) || "Community Sponsor";

      const errors: Record<string, string[]> = {};
      if (sponsorName.length < 2) errors.sponsor_name = ["Sponsor name is required."];
      if (headline.length < 4) errors.headline = ["Headline is required."];
      if (description.length < 6) errors.description = ["Description is required."];
      if (Object.keys(errors).length > 0) return validationErrorResponse(errors);

      const { data: created, error: createErr } = await adminClient
        .from("sponsor_ads")
        .insert({
          sponsor_name: sponsorName,
          headline,
          description,
          cta_label: ctaLabel,
          target_url: targetUrl,
          badge_text: badgeText,
          is_active: true,
        })
        .select("*")
        .single();

      if (createErr || !created) {
        return jsonResponse({ message: "Unable to create sponsor ad." }, 500);
      }
      return jsonResponse({ message: "Sponsor ad created.", data: created }, 201);
    }

    const toggleSponsorMatch = path.match(/^\/admin\/sponsors\/(\d+)\/toggle$/);
    if (method === "POST" && toggleSponsorMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(toggleSponsorMatch[1]);
      const { data: existing } = await adminClient
        .from("sponsor_ads")
        .select("*")
        .eq("id", id)
        .maybeSingle();
      if (!existing) {
        return jsonResponse({ message: "Sponsor ad not found." }, 404);
      }
      const { data: updated, error: updErr } = await adminClient
        .from("sponsor_ads")
        .update({ is_active: !existing.is_active })
        .eq("id", id)
        .select("*")
        .single();
      if (updErr || !updated) {
        return jsonResponse({ message: "Unable to update sponsor ad." }, 500);
      }
      return jsonResponse({ data: updated });
    }

    const deleteSponsorMatch = path.match(/^\/admin\/sponsors\/(\d+)$/);
    if (method === "DELETE" && deleteSponsorMatch) {
      const auth = await authenticateRequest(req, ["admin"]);
      if (auth.errorResponse) return auth.errorResponse;
      const id = Number(deleteSponsorMatch[1]);
      await adminClient.from("sponsor_ads").delete().eq("id", id);
      return jsonResponse({ message: "Sponsor ad removed." });
    }

    return jsonResponse({ message: `Not found: ${method} ${path}` }, 404);
  } catch (err) {
    console.error("GivePoint API Error:", err);
    return jsonResponse(
      { message: "Something went wrong. Please try again." },
      500,
    );
  }
});
