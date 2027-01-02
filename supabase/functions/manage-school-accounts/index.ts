import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return reply(405, { error: "Method not allowed." });

  const authorization = req.headers.get("Authorization");
  if (!authorization) return reply(401, { error: "Sign in is required." });

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) {
    return reply(500, { error: "Server account-management configuration is incomplete." });
  }

  const userClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return reply(401, { error: "Your sign-in session could not be verified." });

  const { data: actor, error: actorError } = await admin
    .from("profiles")
    .select("id, school_id, role, account_status")
    .eq("id", userData.user.id)
    .maybeSingle();

  if (actorError || !actor || actor.account_status !== "active" ||
      !["Management", "School Owner"].includes(actor.role) || !actor.school_id) {
    return reply(403, { error: "Only an active school manager or school owner can manage accounts." });
  }

  let body: { action?: string; email?: string; fullName?: string; role?: string; invitationId?: string };
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "A valid request body is required." });
  }

  if (body.action === "list") {
    const { data, error } = await admin
      .from("account_invitations")
      .select("id,email,full_name,role,status,auth_user_id,created_at")
      .eq("school_id", actor.school_id)
      .order("created_at", { ascending: false })
      .limit(100);
    if (error) return reply(500, { error: "Could not load school invitations." });
    return reply(200, { invitations: data ?? [] });
  }

  if (body.action === "create") {
    const email = (body.email ?? "").trim().toLowerCase();
    const fullName = (body.fullName ?? "").trim();
    const role = body.role ?? "";
    if (!/^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(email) || fullName.length < 2 || fullName.length > 120) {
      return reply(400, { error: "Enter a valid email address and full name." });
    }
    if (!["Parent", "Pupil", "Teacher", "Driver", "Accountant"].includes(role)) {
      return reply(400, { error: "That account role cannot be invited through school account management." });
    }

    const { data: existing } = await admin
      .from("account_invitations")
      .select("id")
      .eq("school_id", actor.school_id)
      .eq("email", email)
      .eq("status", "pending")
      .maybeSingle();
    if (existing) return reply(409, { error: "There is already a pending invitation for this email." });

    const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
      data: { full_name: fullName },
    });
    if (inviteError || !invited.user) {
      return reply(400, { error: inviteError?.message ?? "The invitation could not be sent." });
    }

    const { error: profileError } = await admin.from("profiles").insert({
      id: invited.user.id,
      school_id: actor.school_id,
      full_name: fullName,
      role,
      account_status: "pending",
    });
    if (profileError) {
      await admin.auth.admin.deleteUser(invited.user.id);
      return reply(500, { error: "The account profile could not be prepared. No account was activated." });
    }

    const { data: invitation, error: invitationError } = await admin
      .from("account_invitations")
      .insert({
        school_id: actor.school_id,
        email,
        full_name: fullName,
        role,
        auth_user_id: invited.user.id,
        created_by: actor.id,
      })
      .select("id,email,full_name,role,status,auth_user_id,created_at")
      .single();

    if (invitationError) {
      await admin.from("profiles").delete().eq("id", invited.user.id);
      await admin.auth.admin.deleteUser(invited.user.id);
      return reply(500, { error: "The invitation record could not be saved. The account setup was rolled back." });
    }
    return reply(200, { invitation, message: "Invitation email sent. The account remains pending until approved." });
  }

  if (body.action === "approve") {
    if (!body.invitationId) return reply(400, { error: "Invitation ID is required." });
    const { data: invitation, error: invitationError } = await admin
      .from("account_invitations")
      .select("id,auth_user_id")
      .eq("id", body.invitationId)
      .eq("school_id", actor.school_id)
      .eq("status", "pending")
      .maybeSingle();
    if (invitationError || !invitation?.auth_user_id) return reply(404, { error: "Pending invitation not found." });

    const { data: invitedUser, error: invitedUserError } = await admin.auth.admin.getUserById(invitation.auth_user_id);
    if (invitedUserError || !invitedUser.user?.email_confirmed_at) {
      return reply(409, { error: "The invited person must first accept the email invitation and confirm their email." });
    }

    const { error: profileError } = await admin.from("profiles")
      .update({ account_status: "active", updated_at: new Date().toISOString() })
      .eq("id", invitation.auth_user_id)
      .eq("school_id", actor.school_id);
    if (profileError) return reply(500, { error: "The account could not be activated." });

    const { error } = await admin.from("account_invitations")
      .update({ status: "accepted", updated_at: new Date().toISOString() })
      .eq("id", invitation.id);
    if (error) return reply(500, { error: "The account was activated, but its invitation status could not be updated." });
    return reply(200, { message: "Account approved and activated." });
  }

  if (body.action === "cancel") {
    if (!body.invitationId) return reply(400, { error: "Invitation ID is required." });
    const { data: invitation, error } = await admin.from("account_invitations")
      .update({ status: "cancelled", updated_at: new Date().toISOString() })
      .eq("id", body.invitationId)
      .eq("school_id", actor.school_id)
      .eq("status", "pending")
      .select("id")
      .maybeSingle();
    if (error || !invitation) return reply(404, { error: "Pending invitation not found." });
    return reply(200, { message: "Invitation cancelled. The pending account remains blocked." });
  }

  return reply(400, { error: "Unsupported account-management action." });
});
